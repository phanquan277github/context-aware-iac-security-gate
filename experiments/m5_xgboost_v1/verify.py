"""Independent read-only numerical verifier. No fit or frozen metric/statistic helper calls."""
from __future__ import annotations
import argparse
import csv
import hashlib
import itertools
import json
import math
from collections import Counter, defaultdict
from pathlib import Path
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
EXPERIMENT=ROOT/'experiments/m5_xgboost_v1'
METRICS=('ndcg_at_3','ndcg_at_5','spearman_priority')
TOL=1e-12


def read_csv(p):
    with Path(p).open(newline='',encoding='utf-8') as f:
        r=csv.DictReader(f)
        assert len(r.fieldnames)==len(set(r.fieldnames)),f'Duplicate header {p}'
        return list(r)


def read_json(p):return json.loads(Path(p).read_text())
def digest(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def avg(v):return math.fsum(v)/len(v) if len(v) else None
def opt(v):return None if v in ('',None) else float(v)


def check_close(a,b,label):
    if a is None or b is None:
        assert a is None and b is None,(label,a,b)
    else:
        assert math.isfinite(float(a)) and math.isfinite(float(b)),label
        assert abs(float(a)-float(b))<=TOL,(label,a,b)


def rank_average(values):
    return [1+sum(other<v for other in values)+(sum(other==v for other in values)-1)/2 for v in values]


def independent_ndcg(grades,scores,k):
    if len(scores)<k:return None
    gains=[2**g-1 for g in grades]
    ideal=sum(g/math.log2(i+2) for i,g in enumerate(sorted(gains,reverse=True)[:k]))
    expected=0.
    for value in sorted(set(scores),reverse=True):
        indexes=[i for i,s in enumerate(scores) if s==value]
        higher=sum(s>value for s in scores)
        group_mean=sum(gains[i] for i in indexes)/len(indexes)
        expected+=sum(group_mean/math.log2(pos+2) for pos in range(higher,min(higher+len(indexes),k)))
    return expected/ideal if ideal else None


def independent_rho(ranks,scores):
    if len(set(scores))==1:return None
    x=np.asarray(rank_average(scores));y=-np.asarray(ranks,dtype=float)
    x=x-x.mean();y=y-y.mean()
    return float(np.dot(x,y)/math.sqrt(np.dot(x,x)*np.dot(y,y)))


def independent_statistics(rows):
    clusters=defaultdict(list)
    for r in rows:
        clusters[r['family_id']].append(float(r['paired_difference']))
    values=[clusters[f] for f in sorted(clusters)]
    totals=np.array([math.fsum(g) for g in values]);counts=np.array([len(g) for g in values])
    n=sum(counts);observed=math.fsum(totals)/n;k=len(values)
    signs=np.asarray(list(itertools.product((-1,1),repeat=k)))
    # Explicit per-family signs, independent matrix enumeration.
    permuted=signs@totals/n
    raw=float(np.count_nonzero(np.abs(permuted)>=abs(observed)-TOL)/len(signs))
    indexes=np.random.default_rng(20261007).integers(0,k,size=(10000,k))
    samples=np.sum(totals[indexes],axis=1)/np.sum(counts[indexes],axis=1)
    ci=np.quantile(samples,[.025,.975],method='linear')
    diffs=[float(r['paired_difference']) for r in rows]
    w=sum(d>TOL for d in diffs);l=sum(d<-TOL for d in diffs)
    return dict(delta_macro=avg(diffs),median_delta=float(np.median(diffs)),raw_p=raw,
        bootstrap_95_ci=list(ci),permutation_assignments=2**k,wins=w,losses=l,ties=len(diffs)-w-l,
        scenarios=len(diffs),families=k,win_rate_all=w/len(diffs),win_rate_decisive=w/(w+l) if w+l else None)


def verify(run):
    run=Path(run).resolve()
    config=read_json(EXPERIMENT/'experiment_config.json')
    checked_sources=0
    for path,sha in config['frozen_sources_sha256'].items():
        assert digest(ROOT/path)==sha,f'Frozen change: {path}'
        checked_sources+=1
    for line in (EXPERIMENT/'protocol.sha256').read_text().splitlines():
        sha,path=line.split('  ',1);assert digest(ROOT/path)==sha,f'Protocol change: {path}'
    checksums=0
    recorded=set()
    for line in (run/'artifacts.sha256').read_text().splitlines():
        sha,path=line.split('  ',1);assert digest(run/path)==sha,f'Result change {path}'
        recorded.add(path);checksums+=1
    actual={p.relative_to(run).as_posix() for p in run.rglob('*') if p.is_file() and p.name!='artifacts.sha256'}
    assert actual==recorded,'Unmanifested/missing artifacts'
    benchmark=read_csv(ROOT/config['benchmark_path']);bm={r['finding_id']:r for r in benchmark}
    oof=read_csv(run/'m5_oof_scores.csv');oo={r['finding_id']:r for r in oof}
    assert len(oof)==len(oo)==len(bm)==300 and set(oo)==set(bm)
    folds=read_csv(ROOT/'results/main_benchmark/family_fold_manifest_v1.csv')
    fmap={r['family_id']:r['evaluation_fold'] for r in folds}
    sources=defaultdict(list)
    score_groups=defaultdict(list)
    m3={r['finding_id']:r for r in read_csv(ROOT/'results/main_ml/random_forest_v1_oof_scores.csv')}
    for r in oof:
        original=bm[r['finding_id']]
        for k in ('scenario_id','family_id','human_rank','relevance_grade','priority_target_norm'):
            assert r[k]==original[k]==m3[r['finding_id']][k],(k,r['finding_id'])
        assert r['evaluation_fold']==fmap[r['family_id']]==m3[r['finding_id']]['evaluation_fold']
        assert r['configuration_id']==config['configuration_id']
        assert math.isfinite(float(r['m5_score']))
        score_groups[r['scenario_id']].append(r)
    provenance=read_json(run/'fold_provenance.json')
    assert len(provenance)==5
    coverage=[]
    for f in provenance:
        train=[r for r in benchmark if int(fmap[r['family_id']])!=f['evaluation_fold']]
        test=[r for r in benchmark if int(fmap[r['family_id']])==f['evaluation_fold']]
        assert f['train_finding_ids']==[r['finding_id'] for r in train]
        assert f['test_finding_ids']==[r['finding_id'] for r in test]
        assert f['train_rows']==len(train) and f['test_rows']==len(test)
        for field in ('family_id','scenario_id','artifact_id','source_scenario_id','source_path'):
            assert set(r[field] for r in train).isdisjoint(r[field] for r in test),field
        assert f['predictors']==config['predictors']
        assert len(f['encoded_features'])==len(set(f['encoded_features']))==47
        for key,value in config['xgboost_parameters'].items():assert f['xgb_parameters'][key]==value,key
        coverage.extend(f['test_finding_ids'])
    assert len(coverage)==len(set(coverage))==300
    metrics={r['scenario_id']:r for r in read_csv(run/'m5_scenario_metrics.csv')}
    assert len(metrics)==40 and metrics.keys()==score_groups.keys()
    oldmetrics={r['scenario_id']:r for r in read_csv(ROOT/'results/main_ml/random_forest_v1_scenario_metrics.csv')
                if r['configuration_id']=='rf_severity_context_v1'}
    metric_checks=0
    for sid,rows in score_groups.items():
        grades=[int(r['relevance_grade']) for r in rows];ranks=[int(r['human_rank']) for r in rows]
        for scorefield,target in [('m5_score',metrics[sid]),('primary_score',oldmetrics[sid])]:
            scores=[float(r[scorefield]) if scorefield=='m5_score' else float(m3[r['finding_id']][scorefield]) for r in rows]
            expected=[independent_ndcg(grades,scores,3),independent_ndcg(grades,scores,5),independent_rho(ranks,scores)]
            for field,value in zip(METRICS,expected):
                check_close(value,opt(target[field]),sid+' '+field);metric_checks+=1
    findings=read_csv(run/'finding_diagnostics.csv');assert len(findings)==300
    for f in findings:
        row=oo[f['finding_id']];sid=f['scenario_id']
        for field in ('scenario_id','family_id','check_id','human_rank','context_profile_id'):
            assert f[field]==bm[f['finding_id']][field]
        for method,scorefield in [('m3','primary_score'),('m5','m5_score')]:
            scores=[float(m3[r['finding_id']][scorefield]) if method=='m3' else float(r[scorefield]) for r in score_groups[sid]]
            value=float(m3[f['finding_id']][scorefield]) if method=='m3' else float(row[scorefield])
            expected=1+sum(s>value for s in scores)+(sum(s==value for s in scores)-1)/2
            check_close(expected,float(f[method+'_expected_rank']),'expected rank')
            check_close(expected-int(f['human_rank']),float(f[method+'_rank_displacement']),'rank displacement')
    paired=read_csv(run/'m3_m5_paired_comparison.csv');assert len(paired)==120
    result=read_json(run/'statistical_summary.json');assert result['holm_family_size']==3
    independent={}
    for metric in METRICS:
        allrows=[r for r in paired if r['metric']==metric]
        assert len(allrows)==40 and len({r['scenario_id'] for r in allrows})==40
        for r in allrows:
            sid=r['scenario_id'];a=opt(metrics[sid][metric]);b=opt(oldmetrics[sid][metric])
            eligible=a is not None and b is not None
            assert r['eligibility']==('eligible' if eligible else 'excluded')
            if eligible:
                check_close(a,opt(r['value_a']),'paired A');check_close(b,opt(r['value_b']),'paired B')
                check_close(a-b,opt(r['paired_difference']),'paired delta')
        eligible=[r for r in allrows if r['eligibility']=='eligible']
        expected=independent_statistics(eligible);independent[metric]=expected
        saved=result['analyses'][metric]
        for key,value in expected.items():
            if key=='bootstrap_95_ci':
                for a,b in zip(value,saved[key]):check_close(a,b,'bootstrap '+metric)
            else:check_close(value,saved[key],metric+' '+key)
    running=0.;ordered=sorted(METRICS,key=lambda m:(independent[m]['raw_p'],m))
    for i,m in enumerate(ordered):
        running=max(running,min(1.,(3-i)*independent[m]['raw_p']))
        check_close(running,result['analyses'][m]['holm_p'],'Holm '+m)
    families=read_csv(run/'m3_m5_family_metrics.csv');assert len(families)==30
    for f in families:
        rows=[r for r in paired if r['metric']==f['metric'] and r['family_id']==f['family_id'] and r['eligibility']=='eligible']
        assert len(rows)==int(f['scenarios'])
        for col,source in [('m3_macro','value_b'),('m5_macro','value_a'),('delta_macro','paired_difference')]:
            check_close(avg([float(r[source]) for r in rows]),opt(f[col]),'family '+col)
        for col,typ in [('wins','win'),('ties','tie'),('losses','loss')]:assert int(f[col])==sum(r['win_tie_loss']==typ for r in rows)
    for group in read_csv(run/'finding_group_diagnostics.csv'):
        rows=[r for r in findings if r[group['group_field']]==group['group_value']]
        n,ns,nf=len(rows),len({r['scenario_id'] for r in rows}),len({r['family_id'] for r in rows})
        assert (int(group['findings']),int(group['scenarios']),int(group['families']))==(n,ns,nf)
        sparse=n<5 or ns<3 or nf<2
        assert (group['sparse_group']=='True')==sparse
        for field,source in [('m3_mean_rank_displacement','m3_rank_displacement'),('m5_mean_rank_displacement','m5_rank_displacement'),('mean_absolute_displacement_change','absolute_displacement_change')]:
            check_close(None if sparse else avg([float(r[source]) for r in rows]),opt(group[field]),'finding group '+field)
    importance=read_csv(run/'training_feature_importance.csv');assert len(importance)==235
    assert {r['logical_feature'] for r in importance}==set(config['predictors'])
    for f in range(1,6):
        group=[r for r in importance if int(r['evaluation_fold'])==f]
        assert len(group)==47 and {r['encoded_feature'] for r in group}==set(provenance[f-1]['encoded_features'])
        assert all(float(r['total_gain'])>=0 and float(r['split_count'])>=0 for r in group)
    extremes=read_csv(run/'fixed_extreme_scenarios.csv')
    primary=[r for r in paired if r['metric']=='ndcg_at_3']
    sorted_d=sorted(float(r['paired_difference']) for r in primary)
    expected_ids={r['scenario_id'] for r in primary if float(r['paired_difference'])<=sorted_d[4] or float(r['paired_difference'])>=sorted_d[-5]}
    assert {r['scenario_id'] for r in extremes}==expected_ids
    summary=read_json(run/'m5_summary.json')
    for metric in METRICS:
        values=[opt(r[metric]) for r in metrics.values() if opt(r[metric]) is not None]
        block=summary['metrics'][metric]
        count=block.get('eligible_scenarios',block.get('defined_scenarios'))
        assert count==len(values)
        check_close(avg(values),block.get('macro_mean',block.get('macro_mean_defined_only')),'summary '+metric)
    return dict(status='PASS',run=str(run),frozen_sources_verified=checked_sources,
        result_hashes_verified=checksums,oof_findings=300,scenarios=40,families=10,folds=5,
        duplicate_predictions=0,missing_predictions=0,nonfinite_scores=0,family_leakage=0,
        independent_metric_cells=metric_checks,expected_rank_cells=600,
        independent_statistical_comparisons=3,holm_family_size=3,mismatch_count=0,
        researcher_acceptance='pending', tolerance=TOL)


def compare_runs(a,b):
    a,b=Path(a),Path(b)
    scores_a={r['finding_id']:r for r in read_csv(a/'m5_oof_scores.csv')}
    scores_b={r['finding_id']:r for r in read_csv(b/'m5_oof_scores.csv')}
    assert scores_a.keys()==scores_b.keys()
    maxscore=max(abs(float(r['m5_score'])-float(scores_b[f]['m5_score'])) for f,r in scores_a.items())
    assert maxscore<=TOL
    for f,r in scores_a.items():
        assert {k:v for k,v in r.items() if k!='m5_score'}=={k:v for k,v in scores_b[f].items() if k!='m5_score'}
    sa={r['scenario_id']:r for r in read_csv(a/'m5_scenario_metrics.csv')}
    sb={r['scenario_id']:r for r in read_csv(b/'m5_scenario_metrics.csv')}
    maxmetric=0.
    for sid,r in sa.items():
        for metric in METRICS:
            va,vb=opt(r[metric]),opt(sb[sid][metric]);check_close(va,vb,'reproduction '+metric)
            if va is not None:maxmetric=max(maxmetric,abs(va-vb))
    fa,fb=read_json(a/'fold_provenance.json'),read_json(b/'fold_provenance.json')
    for x,y in zip(fa,fb):
        assert {k:v for k,v in x.items() if k!='fit_seconds'}=={k:v for k,v in y.items() if k!='fit_seconds'}
    assert read_json(a/'statistical_summary.json')==read_json(b/'statistical_summary.json')
    assert read_csv(a/'training_feature_importance.csv')==read_csv(b/'training_feature_importance.csv')
    return dict(status='PASS',runs=[str(a),str(b)],max_absolute_score_difference=maxscore,
        max_absolute_metric_difference=maxmetric,statistical_summary_identical=True,
        importance_identical=True,fold_partition_identical=True,tolerance=TOL)


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--run',required=True,type=Path)
    p.add_argument('--compare',type=Path);p.add_argument('--output',type=Path);args=p.parse_args()
    result=verify(args.run)
    if args.compare:result['controlled_reproduction']=compare_runs(args.run,args.compare)
    text=json.dumps(result,indent=2,ensure_ascii=False,allow_nan=False)+'\n'
    if args.output:
        with args.output.open('x',encoding='utf-8') as f:f.write(text)
    print(text)
if __name__=='__main__':main()
