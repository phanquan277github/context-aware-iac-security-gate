"""Tái lập D-038 từ archive đã xác minh và vector hosted lưu bởi GitHub Pages."""
from pathlib import Path
from collections import Counter
from itertools import combinations
import copy, csv, hashlib, json, os, subprocess as sp, sys
from urllib.request import Request,urlopen

research=Path(__file__).resolve().parents[3]
runtime=Path(sys.argv[1])/"runtime"
out=Path(sys.argv[2])
sys.path.insert(0,str(runtime))
from scripts.prototype_v1 import trust, ci_runtime_contract
from scripts.prototype_v1.normalization_identity import artifact_id
from scripts.prototype_v1.ranking_gate_schema import _verified_severity, rank_supported
from scripts.run_prototype_gate_v1 import _score

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def git(*args):
    return sp.check_output(["git","--no-optional-locks",*args])

pages="https://phanquan277github.github.io/context-aware-iac-security-gate-ci/"
def fetch(run):
    url=pages+f"reports/{run}/attempt-1/record.json"
    with urlopen(Request(url,headers={"Cache-Control":"no-cache"}),timeout=25) as f: raw=f.read()
    return json.loads(raw),sha(raw),url

model,meta,policy=trust.load_accepted_model()
severity=_verified_severity(policy)
keys=("environment","asset_criticality","data_sensitivity")
profiles={id:dict(zip(keys,token.split("|"))) for token,id in sorted(policy["business_context"]["context_profile_derivation"].items(),key=lambda i:i[1])}
assert list(profiles)==[f"CTX{i:02d}" for i in range(1,9)]
technical=[k for k in meta["predictors"] if k not in keys+("severity_numeric",)]
assert len(technical)==9
ranking_fields=("priority_score","priority_rank_expected","priority_tie_group_size")

def rowset(doc):
    scored=doc["ranked_supported_findings"]
    idx={x["finding_id"]:x for x in scored}
    assert len(idx)==len(scored)
    assert all(severity[x["check_id"]]==x["severity_numeric"] for x in scored)
    assert all(set(x["context_features"])==set(technical)|set(keys) for x in scored)
    unsupported=doc["unsupported_findings"]
    all_ids=[x["finding_id"] for x in scored+unsupported]
    assert len(set(all_ids))==len(all_ids)==doc["counts"]["failed_findings_total"]
    assert len(scored)==doc["counts"]["supported_findings"]
    return idx,{x["finding_id"]:(x["check_id"],x["unsupported_reason"]) for x in unsupported}

def technical_sig(idx):
    return {i:(x["check_id"],x["severity_numeric"],{k:x["context_features"][k] for k in technical}) for i,x in idx.items()}

def classify(x,y):
    return (x>y)-(x<y)

def evaluate(base, references, locations):
    index,unranked=rowset(base)
    sig=technical_sig(index)
    findings={}
    vectors={}
    for id,row in index.items():
        findings[id]=dict(check_id=row["check_id"],severity=row["severity_numeric"],technical_features=sig[id][2],
                          location=locations.get(id) or {k:row.get(k) for k in ("resource_type","resource","source_path","line_start","line_end")},
                          profiles={})
    for prof,context in profiles.items():
        all_rows=[dict(row,context_features=dict(row["context_features"],**context)) for row in index.values()]
        _score(model,all_rows,meta["predictors"],meta["category_domains"])
        ordered=rank_supported(all_rows)
        idx={row["finding_id"]:row for row in ordered}
        vectors[prof]=idx
        assert technical_sig(idx)==sig
        for id,row in idx.items():
            findings[id]["profiles"][prof]={k:row[k] for k in ranking_fields}
    for label,prof,doc in references:
        observed,uns=rowset(doc)
        assert unranked==uns and technical_sig(observed)==sig,label
        assert all(all(x["context_features"][k]==v for k,v in profiles[prof].items()) for x in observed.values()),label
        for id,row in observed.items():
            for k in ranking_fields:
                assert row[k]==vectors[prof][id][k],(label,id,k,row[k],vectors[prof][id][k])
    top={}
    for k in (1,3):
        top[k]={}
        for prof,idx in vectors.items():
            scores=[r["priority_score"] for r in idx.values()]
            top[k][prof]=sorted(i for i,x in idx.items() if sum(y>x["priority_score"] for y in scores)<k)
    pairs=[]
    for a,b in combinations(profiles,2):
        x,y=vectors[a],vectors[b]
        reversal,tie_formed,tie_broken=[],[],[]
        for i,j in combinations(sorted(index),2):
            order_a,order_b=(classify(idx[i]["priority_score"],idx[j]["priority_score"]) for idx in (x,y))
            if order_a and order_b and order_a==-order_b: reversal.append([i,j])
            if order_a and not order_b: tie_formed.append([i,j])
            if not order_a and order_b: tie_broken.append([i,j])
        pairs.append(dict(a=a,b=b,score_changed=[i for i in x if x[i]["priority_score"]!=y[i]["priority_score"]],
                          rank_changed=[i for i in x if x[i]["priority_rank_expected"]!=y[i]["priority_rank_expected"]],
                          reversed_pairs=reversal,tie_formed=tie_formed,tie_broken=tie_broken,
                          top1_changed=top[1][a]!=top[1][b],top3_changed=top[3][a]!=top[3][b]))
    assert len(pairs)==28
    summary={k:sum(bool(row[k]) for row in pairs) for k in ("score_changed","rank_changed","reversed_pairs","tie_formed","tie_broken","top1_changed","top3_changed")}
    for k in ("score_changed","rank_changed"):
        summary["findings_"+k]=len({id for pair in pairs for id in pair[k]})
    for k in ("reversed_pairs","tie_formed","tie_broken"):
        summary["unique_"+k]=len({tuple(ij) for p in pairs for ij in p[k]})
        summary["events_"+k]=sum(len(p[k]) for p in pairs)
    return dict(counts=base["counts"],findings=findings,summary=summary,context_comparisons=pairs,top_membership=top)

p8=research/"results/prototype/phase8_extended_v1"
p8_counts={}
for sub in ("run_20261114_01","run_20261114_02","verified_20261114_v1"):
    directory=p8/sub
    checksum=sp.run(["sha256sum","--check","--strict","SHA256SUMS"],cwd=directory,check=True,capture_output=True,text=True)
    cases=json.loads((directory/"case_results.json").read_bytes())
    p8_counts[sub]=dict(status=dict(Counter(x["status"] for x in cases)),verified_sha256=sum(l.endswith(": OK") for l in checksum.stdout.splitlines()),
                        failed_cases={x["case_id"]:x["problems"] for x in cases if x["status"]=="FAIL"})
    assert dict(Counter(x["status"] for x in cases))=={k:v for k,v in json.loads((directory/"aggregate_qa.json").read_bytes())["status_counts"].items() if v}
    if sub=="verified_20261114_v1":
        docs={}
        for n in range(1,9):
            p=directory/f"cases/CTX-{n:02d}/result.json"
            docs[f"CTX{n:02d}"]=json.loads(p.read_bytes())
            assert sha(p.read_bytes())==p.with_suffix(".json.sha256").read_text().split()[0]
        first=docs["CTX01"]
        prior_refs=[]
        for ctx,doc in docs.items():
            assert doc["input"]["artifact_sha256"]==first["input"]["artifact_sha256"]
            assert doc["model_provenance"]["deployment_model_sha256"]==meta["model_sha256"] and doc["model_provenance"]["trust_status"]=="verified"
            assert doc["business_context"]["context_profile_id"]==ctx
            assert doc["gate_status"]=="REVIEW" and doc["exit_code"]==10
            prior_refs.append((f"P8/{ctx}",ctx,doc))
        p8_out=evaluate(first,prior_refs,{})
        with (directory/"reports/PHASE8_CONTEXT_SENSITIVITY_REPORT.csv").open() as f:
            rows={(x["context_profile_id"],x["finding_id"]):x for x in csv.DictReader(f)}
        assert len(rows)==80
        for id,data in p8_out["findings"].items():
            for ctx,v in data["profiles"].items():
                r=rows[ctx,id]
                assert (float(r["priority_score"]),float(r["expected_rank"]))==(v["priority_score"],v["priority_rank_expected"])
        p8_out.update(artifact_sha256=first["input"]["artifact_sha256"],source=first["input"]["terraform_root"],tool_versions=first["tool_versions"])

datasets={"Gemini":[48712432244,48712059125],"Claude":[48722388439,48721699697,48712429617,48599195306,48590501621,48579474926],
          "DeepSeek":[48734849986,48742078927]}
outcomes={}
for name,runs in datasets.items():
    refs=[]
    provenance=[]
    locations={}
    for run in runs:
        record,raw_digest,url=fetch(run)
        e,g=record["execution"],record["result"]
        assert e["github_run_id"]==run and e["github_run_attempt"]==1
        assert e["gate_status"]=="REVIEW" and e["scan_complete"] is True and e["gate_exit_code"]==10 and e["counts"]==g["counts"]
        assert e["model_trust_status"]=="verified" and e["model_sha256"]==meta["model_sha256"]
        assert e["runtime_archive_sha256"]==os.environ["SENSITIVITY_ARCHIVE_SHA"]
        assert e["manifest_sha256"]==os.environ["CI_GATE_MANIFEST_SHA256"]
        assert e["trusted_runtime_commit_sha"]=="bfb442e830511c657520d1477931593564459e29"
        assert record["export_digest"]==e["gate_result_sha256"] and set(g["execution_status"].values())=={"success"}
        prof=e["context_profile_id"]
        assert e["business_context"]==profiles[prof]
        commit=e["scanned_commit_sha"]
        with __import__("tempfile").TemporaryDirectory(prefix="ctx-source-") as td:
            tmp=Path(td)
            tree=git("ls-tree",commit+":terraform").decode()
            for line in tree.splitlines():
                src,path=line.split("\t")
                mode,kind,sha1=src.split()
                assert mode in {"100644","100755"} and kind=="blob" and Path(path).name==path and path.endswith(".tf")
                (tmp/path).write_bytes(git("cat-file","blob",sha1))
            digest,names=artifact_id(tmp)
            assert digest==e["terraform_artifact_sha256"]
        refs.append((f"{run}/1",prof,g))
        provenance.append(dict(run=run,attempt=1,profile=prof,commit=commit,artifact_sha256=digest,
                               published_record_sha256=raw_digest,url=url,terraform_files=names))
        if record.get("source_locations") and not locations:
            locations=record["source_locations"]
        assert digest==provenance[0]["artifact_sha256"]
    outcomes[name]=dict(evaluate(refs[0][2],refs,locations),hosted_reference=provenance)
result=dict(scope="Supplementary operational sensitivity analysis",profiles=profiles,runtime_versions=ci_runtime_contract.runtime_versions(),model_sha256=meta["model_sha256"],
            archive_sha256=os.environ["SENSITIVITY_ARCHIVE_SHA"],manifest_sha256=os.environ["CI_GATE_MANIFEST_SHA256"],
            p8_runs=p8_counts,p8_reattested=p8_out,workloads=outcomes)
with out.open("x", encoding="utf-8") as f:
    f.write(json.dumps(result, ensure_ascii=False, indent=2)+"\n")
for name,one in dict(outcomes,P8=p8_out).items():
    print(name,one["counts"],one["summary"])
    for i,item in one["findings"].items():
        print(i[:12],item["check_id"],item["location"]," ".join(f"{v['priority_score']!r}/{v['priority_rank_expected']:g}" for v in item["profiles"].values()))
    for p in one["context_comparisons"]:
        if p["reversed_pairs"]:
            print("REVERSAL",p["a"],p["b"],[[x[:12] for x in pair] for pair in p["reversed_pairs"]])
    print("TOP", {k:{p:[x[:12] for x in ids] for p,ids in v.items()} for k,v in one["top_membership"].items()})
print("P8:",p8_counts)
print("Result path and SHA-256:",out,sha(out.read_bytes()))
