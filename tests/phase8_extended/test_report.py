"""Generate factual engineering reports from saved evidence only."""
import csv
from decimal import Decimal
import json
from pathlib import Path
from verify_matrix import scanner_collections


def csv_file(path, rows, fields):
    with path.open('x', newline='') as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


def generate_reports(matrix, results, output, aggregate, baseline):
    reports = output / 'reports'
    reports.mkdir()
    by_id = {x['case_id']: x for x in results}
    detailed, coverage = [], []
    for rule in matrix['all_supported_rules']:
        detection_cases, scored_cases, passed_cases, unknown_cases, na_cases, unscorable_cases = set(), set(), set(), set(), set(), set()
        resources, fixtures, asserted_controls, asserted_features = set(), set(), set(), set()
        feature_states = {}
        for case in matrix['cases']:
            result = by_id.get(case['id'], {'status': 'NOT_RUN'})
            folder = output / 'cases' / case['id']
            raw = scanner_collections(folder)
            path = folder / 'result.json'
            document = json.loads(path.read_text()) if path.exists() and result.get('actual_gate') not in (None, 'ERROR') else None
            for disposition in ('failed_checks', 'passed_checks'):
                for finding in raw[disposition]:
                    if finding['check_id'] != rule:
                        continue
                    resources.add(finding['resource']); fixtures.add(case['fixture'])
                    if disposition == 'passed_checks' and result['status'] == 'PASS' and any(x['rule'] == rule and x['resource'] == finding['resource'] for x in case['expected_not_failed']):
                        asserted_controls.add(case['id'])
                    (detection_cases if disposition == 'failed_checks' else passed_cases).add(case['id'])
                    item = next((x for x in (document['ranked_supported_findings'] + document['unsupported_findings']) if x['check_id'] == rule and x['resource'] == finding['resource']), None) if document else None
                    scored = item is not None and item.get('unsupported_for_ml') is False
                    if scored and result['status'] == 'PASS':
                        scored_cases.add(case['id'])
                        for key, value in item['context_features'].items():
                            if key not in ('environment', 'asset_criticality', 'data_sensitivity'):
                                feature_states.setdefault(key, set()).add(value)
                        if case.get('reference') or any(x['rule'] == rule and x['resource'] == finding['resource'] and x['features'] for x in case['expected_checks']):
                            asserted_features.add(case['id'])
                        if 'unknown' in item['context_features'].values():
                            unknown_cases.add(case['id'])
                        if 'not_applicable' in item['context_features'].values():
                            na_cases.add(case['id'])
                    if item and item.get('unsupported_reason') == 'UNSCORABLE_FEATURE_EXTRACTION':
                        unscorable_cases.add(case['id'])
                    detailed.append(dict(rule_id=rule, case_id=case['id'], fixture=case['fixture'], resource=finding['resource'],
                        scanner_disposition=disposition, feature_extracted=scored, scored=scored,
                        evidence_verified=result['status'] == 'PASS', result=result['status'], evidence=str(folder)))
        coverage.append(dict(rule_id=rule, terraform_resources=';'.join(sorted(resources)), fixtures=';'.join(sorted(fixtures)),
            detected_failed_cases=len(detection_cases), passed_control_cases=len(passed_cases), feature_scored_qa_pass_cases=len(scored_cases),
            unknown_cases=len(unknown_cases), not_applicable_cases=len(na_cases), unscorable_cases=len(unscorable_cases),
            cases_with_scanner_observation=len(detection_cases | passed_cases), asserted_negative_control_cases=len(asserted_controls),
            explicit_feature_or_reference_cases=len(asserted_features),
            feature_values_observed=json.dumps({k: sorted(v) for k, v in feature_states.items()}, sort_keys=True),
            status='COVERED_END_TO_END' if scored_cases else 'NOT_COVERED',
            evidence_cases=';'.join(sorted(scored_cases)),
            limitation='Passed rule has no failed-finding feature/score; no claim of exhaustive resource/pattern coverage'))
    csv_file(reports / 'PHASE8_RULE_COVERAGE_REPORT.csv', coverage, list(coverage[0]))
    csv_file(reports / 'rule_evidence_rows.csv', detailed, ['rule_id', 'case_id', 'fixture', 'resource', 'scanner_disposition', 'feature_extracted', 'scored', 'evidence_verified', 'result', 'evidence'])
    sensitivity = []
    base = None
    for case in matrix['cases']:
        if not case['id'].startswith('CTX-'):
            continue
        folder = output / 'cases' / case['id'];path = folder / 'result.json'
        if not path.exists() or by_id.get(case['id'], {}).get('actual_gate') != 'REVIEW':
            continue
        document = json.loads(path.read_text())
        if base is None:
            base = {x['finding_id']: x for x in document['ranked_supported_findings']}
        for item in document['ranked_supported_findings']:
            ref = base.get(item['finding_id'])
            sensitivity.append(dict(case_id=case['id'], context_profile_id=document['business_context']['context_profile_id'],
                environment=case['context']['environment'], asset_criticality=case['context']['asset_criticality'], data_sensitivity=case['context']['data_sensitivity'],
                finding_id=item['finding_id'], check_id=item['check_id'], resource=item['resource'], priority_score=item['priority_score'], expected_rank=item['priority_rank_expected'],
                score_delta_from_CTX01=str(Decimal(str(item['priority_score'])) - Decimal(str(ref['priority_score']))) if ref else '',
                rank_changed_from_CTX01=item['priority_rank_expected'] != ref['priority_rank_expected'] if ref else '',
                gate_status=document['gate_status'], artifact_id=document['artifact_id'], context_id=document['context_id'], run_id=document['run_id']))
    fields=list(sensitivity[0]) if sensitivity else ['case_id','context_profile_id','finding_id','priority_score','expected_rank']
    csv_file(reports / 'PHASE8_CONTEXT_SENSITIVITY_REPORT.csv', sensitivity, fields)
    csv_file(reports / 'case_results.csv', [{k: (json.dumps(v, ensure_ascii=False) if isinstance(v, (list, dict)) else v) for k,v in x.items()} for x in results],
             ['case_id','status','problems','groups','expected_gate','actual_gate','process_returncode','schema_checksum_qa','evidence','output_path','expected_error','counts','reason'])
    summary = '# Extended P8 — báo cáo engineering thực tế\n\n'
    summary += '**Hoàn thành toàn bộ criteria: '+('PASS' if aggregate['all_required_criteria_pass'] else 'CHƯA ĐẠT')+'**. Không thay expectations sau kết quả.\n\n'
    summary += f"Cases trong matrix: {len(matrix['cases'])}; executions có record: {sum((output/'cases'/x['id']/'execution.json').exists() for x in matrix['cases'])}. Statuses: `{aggregate['status_counts']}`. New synthetic fixtures theo manifest: {len(json.loads((output/'fixture_manifest_snapshot.json').read_text())['fixtures'])}; D-040 reference giữ nguyên.\n\n"
    summary += f"Rule coverage end-to-end: {len(aggregate['covered_rules'])}/10; raw detection: {len(aggregate['detected_rules'])}/10. Context profiles quan sát: {aggregate['context_profiles_verified']}/8; identity/technical invariance: {aggregate['context_invariance_pass']}. Gate states: {aggregate['gate_states']}. Unscorable observed: {aggregate['unscorable_observed']}.\n\n"
    summary += '| Case | Groups | Expected gate | Actual gate | Process exit | Test status | Problems |\n|---|---|---|---|---:|---|---|\n'
    for x in results:
        summary += f"| {x['case_id']} | {x.get('groups', '')} | {x.get('expected_gate', '')} | {x.get('actual_gate', '')} | {x.get('process_returncode', '')} | {x['status']} | {'; '.join(x.get('problems', []))} |\n"
    summary += '\n## Coverage theo nhóm\n\n| Group | Cases selected | PASS | FAIL |\n|---|---:|---:|---:|\n'
    for group, name in matrix['groups'].items():
        members=[x for x in results if int(group) in x.get('groups', [])]
        summary+=f"| {group}: {name} | {len(members)} | {sum(x['status']=='PASS' for x in members)} | {sum(x['status']=='FAIL' for x in members)} |\n"
    summary += '\n## Context sensitivity\n\nCSV có mọi scored finding/profile, raw score, expected rank, delta so CTX01, artifact/context/run IDs. Delta chỉ là thay đổi output vận hành; không effect size khoa học. Tám profiles là cùng một source, không tám nguồn độc lập. Không yêu cầu monotonic increase hoặc ranking thay đổi.\n\n'
    if sensitivity:
        summary += '| Profile | Scored rows | Findings đổi rank so CTX01 | Gate |\n|---|---:|---:|---|\n'
        for profile in sorted({x['context_profile_id'] for x in sensitivity}):
            rows=[x for x in sensitivity if x['context_profile_id']==profile]
            summary+=f"| {profile} | {len(rows)} | {sum(x['rank_changed_from_CTX01'] for x in rows)} | {rows[0]['gate_status']} |\n"
    summary += '\n## Robustness / boundaries\n\nExpected ERROR đúng mã/exit và schema là test PASS. Invalid output bị từ chối trước tool stages không bắt buộc tạo JSON; sentinel phải giữ nguyên. Unsupported/unscorable không được biến thành score. Passed-rule controls chỉ chứng minh scanner behavior, không tạo fabricated failed-finding features. Genuine ties kiểm trực tiếp saved scores. Stability so operational projection, bỏ timestamp và temporary tool paths; không yêu cầu byte-identical JSON.\n\nRaw Checkov stdout của lượt matrix được observer lưu nguyên văn, kèm stage result/command/stdout/stderr. Observer chỉ trả nguyên result object từ accepted wrapper; không patch model, scanner predicates hoặc features. Đây là instrumented accepted CLI integration, không phải sửa production.\n\n'
    summary += '## Scientific interpretation\n\nChỉ chứng minh functional/integration behavior, output sensitivity và tái lập trong các case đã chạy. Không có independent human ground truth, metric ranking accuracy, p-value, CI, statistical superiority hoặc production generalization. D-030/D-033/D-036 và primary RF identity giữ nguyên. Future work có thể là independent GenAI corpus, expert annotation, source families và nghiên cứu ablation được phê duyệt riêng; không thực hiện ở đây.\n'
    (reports/'PHASE8_EXTENDED_TEST_REPORT.md').write_text(summary)
    defects = '# Defect và test-design findings\n\nKhông tự sửa frozen production runtime. Missing scanner detection có thể là test-design/scope limitation; không tự gán là model bug.\n\n'
    failures = [x for x in results if x['status']=='FAIL']
    if not failures:
        defects += 'Không ghi nhận defect trong các assertions/cases đã chạy. Đây không phải chứng minh không có bug ngoài coverage.\n'
    for x in failures:
        record=json.loads((output/'cases'/x['case_id']/'execution.json').read_text())
        defects+=f"## {x['case_id']} — REVIEW REQUIRED\n\n- Expected gate: {x.get('expected_gate')}; actual: {x.get('actual_gate')}; exit: {x.get('process_returncode')}.\n- Assertions không đạt: {'; '.join(x['problems'])}.\n- Evidence: `{x['evidence']}` (result.json, raw Checkov, tool logs, qa.json).\n- Exact reproduction argv: `{json.dumps(record['command'])}`; dùng fresh output/evidence dir để không overwrite.\n- Triage: đối chiếu raw scanner outcome với fixture, rồi adapter/core contract; không đổi expected sau kết quả. Severity chưa adjudicate; cần đọc actual error trước khi gọi là production defect.\n- Proposed correction: nếu fixture sai, tạo revision manifest mới và giữ failed evidence; nếu runtime sai, lập authorized corrective checkpoint, không patch tại đây.\n\n"
    (reports/'PHASE8_DEFECT_REPORT.md').write_text(defects)
    runbook = '''# Runbook Extended P8 trước hội đồng

Không training, không plan/apply. Không sửa fixture dựa trên scores. Thư mục evidence phải mới; CLI no-overwrite. Dùng accepted packed mirror, namespace và clean env do runner thực hiện.

```bash
cd ~/projects/context-aware-iac-security-gate
export PYTHONDONTWRITEBYTECODE=1
.venv/bin/python -B tests/phase8_extended/run_matrix.py --group 1
.venv/bin/python -B tests/phase8_extended/run_matrix.py --case NET-ROUTE --case IAM-STAR --case S3-PUBLIC --case LAMBDA
.venv/bin/python -B tests/phase8_extended/run_matrix.py --group 6
.venv/bin/python -B tests/phase8_extended/run_matrix.py --group 7 --group 8
```

Runner in exact evidence directory. Copy đường dẫn được in vào biến `EVIDENCE_DIR`, rồi chạy read-only QA: `.venv/bin/python -B tests/phase8_extended/verify_matrix.py "$EVIDENCE_DIR"`. Một subset có NOT_RUN cho case khác nên aggregate không báo full-matrix PASS; đọc từng case.

Để chạy toàn bộ dùng `.venv/bin/python -B tests/phase8_extended/run_matrix.py`. Có thể thêm `--output /tmp/<tên-directory-mới>`; parent được tạo nhưng destination tồn tại bị chặn. Không dùng tên evidence đã có.

Trình bày các case **đã PASS trong bảng báo cáo**: network/IAM/S3/compute để minh họa multiple types; group6 so cùng nguồn dưới tám contexts; group7 giữ unscorable/unsupported; group8 cho thấy expected ERROR là test PASS và PASS không chứng minh AWS an toàn. Không chọn case chỉ vì RF score thuận lợi. Nếu case FAIL, nói rõ và dùng saved evidence thay vì sửa production tại buổi demo.
'''
    (reports/'PHASE8_EXTENDED_DEMO_RUNBOOK.md').write_text(runbook)
    (reports/'PHASE8_EXTENDED_TEST_MATRIX.md').write_text((Path(__file__).parent/'PHASE8_EXTENDED_TEST_MATRIX.md').read_text())
