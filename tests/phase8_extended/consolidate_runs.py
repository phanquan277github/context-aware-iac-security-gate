"""Assemble latest verified test-design revisions; retain original failures, no execution."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

from run_matrix import REPO, BASE, digest, dump, write_checksums
from verify_matrix import verify_case, verify_run
from test_report import generate_reports


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--initial', required=True, type=Path)
    parser.add_argument('--corrections', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args=parser.parse_args()
    output=args.output.absolute()
    if output.exists():
        parser.error('Refuse existing evidence directory')
    initial=args.initial.resolve(); correction=args.corrections.resolve()
    matrix=json.loads((initial/'matrix_snapshot.json').read_text())
    assert matrix==json.loads((correction/'matrix_snapshot.json').read_text()), 'Do not consolidate changed expectations'
    initial_results=json.loads((initial/'case_results.json').read_text())
    corrected_results=json.loads((correction/'case_results.json').read_text())
    originals={x['case_id']:x for x in initial_results}
    replacements={x['case_id']:x for x in corrected_results if x['status']!='NOT_RUN'}
    assert all(originals[k]['status']=='FAIL' and x['status']=='PASS' for k,x in replacements.items())
    baseline=json.loads((initial/'preflight.json').read_text())
    assert all(digest(REPO/p)==h for p,h in baseline['protected_sha256'].items())
    output.mkdir(parents=True)
    for name, value in [('matrix_snapshot.json',matrix),('preflight.json',baseline),('fixture_manifest_snapshot.json',json.loads((BASE/'fixture_manifest.json').read_text()))]:
        dump(output/name,value)
    policy=json.loads((REPO/'results/main_benchmark/phase8_prototype_policy_v1.json').read_text())
    results=[];provenance=[]
    for case in matrix['cases']:
        source=correction if case['id'] in replacements else initial
        source_folder=source/'cases'/case['id'];target=output/'cases'/case['id']
        shutil.copytree(source_folder,target)
        # Recompute QA read-only against saved output, never predict or rewrite it.
        result=verify_case(case,target,json.loads((target/'execution.json').read_text()),policy)
        results.append(result)
        provenance.append({'case_id':case['id'],'origin':str(source_folder),'latest_status':result['status'],
                           'initial_status':originals[case['id']]['status'],
                           'copied_file_sha256':{str(p.relative_to(source_folder)):digest(p) for p in source_folder.rglob('*') if p.is_file()}})
    dump(output/'case_results.json',results)
    aggregate=verify_run(matrix,results,output,policy)
    dump(output/'aggregate_qa.json',aggregate)
    history={'assembly_only':True,'new_cli_execution_count':0,'logical_cases':len(matrix['cases']),
        'actual_cli_execution_count':sum((root/'cases'/c['id']/'execution.json').exists() for root in [initial,correction] for c in matrix['cases']),
        'initial_run':str(initial),'correction_run':str(correction),
        'initial_status_counts':json.loads((initial/'aggregate_qa.json').read_text())['status_counts'],
        'correction_status_counts':json.loads((correction/'aggregate_qa.json').read_text())['status_counts'],
        'latest_status_counts':aggregate['status_counts'],'expectations_unchanged':True,
        'new_test_asset_corrections':json.loads((BASE/'TEST_DESIGN_REVISIONS.json').read_text()),'case_provenance':provenance}
    dump(output/'revision_provenance.json',history)
    generate_reports(matrix,results,output,aggregate,baseline)
    report=output/'reports/PHASE8_EXTENDED_TEST_REPORT.md'
    text=report.read_text()
    text=text.replace('Cases trong matrix:', 'Latest verified revisions — không xóa failed executions. Cases trong matrix:')
    text+='\n## Execution history bắt buộc\n\n33 logical cases; **35 CLI executions**: run01 = 31 PASS + 2 fixture-design FAIL; run02 = 2 corrected-case PASS + 31 NOT_RUN do filter. Latest verified revisions = 33 PASS/0 FAIL/0 BLOCKED/0 NOT_RUN. Không gọi 35/35 executions PASS. New fixtures có 19 logical roots; hai root có revision2, tổng 21 source versions. Aggregate assembly không chạy CLI. Original failures và source v1 nằm trong run01/revision_history. Matrix expectations không đổi.\n'
    text+='\n## Giới hạn coverage\n\n10/10 rule có ít nhất một failed finding được trích feature và score end-to-end trong case QA PASS. Không đồng nghĩa mọi resource type/source form hoặc mọi positive/negative feature state được phủ. CSV tách raw PASSED observations, explicit negative-control assertions, explicit feature/reference checks và observed domains. IAM data-source reference v1 không tạo failed policy rule như dự kiến; khả năng ấy không được tuyên bố covered. JSON heredoc revision2 có legitimate unknown. Zero-resource PASS chỉ kiểm pipeline/gate, không proof of secure AWS.\n'
    report.write_text(text)
    defects=output/'reports/PHASE8_DEFECT_REPORT.md'
    defects.write_text('''# Defect/test-design correction report

Không phát hiện defect production trong assertions đã chạy; không sửa production runtime. Ba vấn đề bên dưới thuộc assets mới, đã giữ evidence và correction history.

| ID | Severity / scope | Reproduction | Expected | Actual | Root cause / correction |
|---|---|---|---|---|---|
| TD-01 | MAJOR / fixture design | run01 IAM-REFERENCE execution.json exact argv | CKV_AWS_355/aws_iam_policy.p, privilege unknown | Chỉ bốn unsupported data-source findings; policy-resource target không detected | Không được giả định Checkov resolve policy reference. Giữ raw evidence; revision2 dùng valid JSON heredoc để kiểm cùng expected unknown contract. Không thay expected fields. |
| TD-02 | MAJOR / fixture design | run01 IAM-RESTRICTED execution.json | REVIEW và hai IAM target rules PASSED | Genuine PASS/0, zero findings; IAM controls PASSED | Expected REVIEW cần finding khác. Giữ restricted IAM policy, thêm independent S3 review marker; assertions/gate không đổi. V1 PASS output vẫn được bảo toàn như bằng chứng scanner behavior, case v1 vẫn FAIL theo expected ban đầu. |
| TH-01 | MAJOR / new aggregate QA | verify_run trên run01 sau khi ERR-COLLISION đã PASS | Không parse sentinel file đã có sẵn như output | JSONDecodeError khi aggregate; mọi 33 case đã thực thi và case QA đã lưu | verify_run đọc path tồn tại dù actual_gate=None. Sửa chỉ new harness để bỏ non-result output; bổ sung unit regression. Không rerun 33 cases để sửa reporting. |

## Reproduction commands (không overwrite)

Exact commands/environment/start-end/returncode ở original run01/cases/<ID>/execution.json. Muốn replay source v1 dùng bản giữ trong run01/revision_history/fixtures_v1/, fresh evidence directory và observer wrapper; không dùng current revision2 rồi gọi đó là v1 reproduction. TH-01 source v1 ở run01/revision_history/harness_v1/. Full file hashes ở revision provenance/checksum manifests.

## Operational limitations (không gán sai thành bug)

Indexed modules và aws_iam_user_policy không có role taxonomy được giữ UNSCORABLE_FEATURE_EXTRACTION/null score như contract; các failed rules ngoài10 IDs vẫn visible. Rule PASSED không có vector của failed finding. Provider missing version negative chỉ chạy trong network namespace, không thay mirror. Checkov optional guideline DNS warning có thể nằm ở stage stderr. Không kết luận unseen-source accuracy/statistical superiority.
''')
    changed=[p for p,h in baseline['protected_sha256'].items() if digest(REPO/p)!=h]
    dump(output/'postflight.json',dict(protected_unchanged=not changed,changed=changed,
        protected_count=len(baseline['protected_sha256']),no_new_cli_runs=True,
        git_diff_check=subprocess.run(['git','diff','--check'],capture_output=True).returncode))
    write_checksums(output)
    print(json.dumps({'output':str(output),'aggregate':aggregate,'actual_executions':history['actual_cli_execution_count']},indent=2))
    return 0 if aggregate['all_required_criteria_pass'] and not changed else 1


if __name__=='__main__':raise SystemExit(main())
