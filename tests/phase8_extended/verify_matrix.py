"""Read-only QA of saved matrix artifacts; no predictions or scientific metrics."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

BASE = Path(__file__).resolve().parent
REPO = BASE.parents[1]
sys.path.insert(0, str(REPO))
from scripts.run_prototype_gate_v1 import verify_output_package
from scripts.prototype_v1.ranking_gate_schema import validate_output


def scanner_collections(folder):
    path = folder / 'checkov.stdout.json'
    collections = {name: [] for name in ('passed_checks', 'failed_checks', 'skipped_checks')}
    if not path.exists():
        return collections
    raw = json.loads(path.read_text())
    for document in raw if isinstance(raw, list) else [raw]:
        for name in collections:
            collections[name].extend(document.get('results', {}).get(name, []))
    return collections


def operational_projection(document):
    return {key: document[key] for key in (
        'artifact_id', 'context_id', 'run_id', 'business_context', 'model_provenance',
        'gate_status', 'exit_code', 'counts', 'ranked_supported_findings', 'unsupported_findings')}


def verify_case(case, folder, record, policy):
    problems = []
    def require(condition, message):
        if not condition:
            problems.append(message)
    require(record['fixture_source_unchanged'], 'Fixture source changed')
    require(record['existing_file_preserved'], 'Existing output overwritten')
    require(record['returncode'] == {'PASS': 0, 'REVIEW': 10, 'ERROR': 20}[case['expected_gate']], 'Unexpected process return code')
    output = Path(record['output_path'])
    document = None
    schema_qa = 'NOT_APPLICABLE'
    try:
        if case.get('no_output_error'):
            require(case['no_output_error'] in (folder / 'stderr.log').read_text(), 'Expected stderr error missing')
            require(not list(folder.glob('tool-*.json')), 'Output rejection invoked expensive tool stages')
            if case.get('output_mode') == 'missing_parent':
                require(not output.exists(), 'Unexpected JSON at missing-parent output')
        else:
            verify_output_package(output)
            document = json.loads(output.read_text())
            validate_output(document, policy)
            schema_qa = 'PASS'
            require(document['gate_status'] == case['expected_gate'], 'Unexpected gate state')
            require(document['exit_code'] == record['returncode'], 'Process/JSON exit mismatch')
            if case['expected_gate'] == 'ERROR':
                require(any(x['code'] == case['expected_error'] for x in document['errors']), 'Expected error code missing')
                if case.get('invalid_context'):
                    require(not list(folder.glob('tool-*.json')), 'Invalid CLI invoked tools')
            else:
                require(not document['errors'], 'Fatal errors in completed result')
                require(document['model_provenance']['trust_status'] == 'verified', 'Model trust not verified')
                supported = document['ranked_supported_findings']
                unscored = document['unsupported_findings']
                scores = [x['priority_score'] for x in supported]
                require(document['counts']['failed_findings_total'] == len(supported) + len(unscored), 'Count conservation failure')
                for item in supported:
                    value = item['priority_score']
                    require(type(value) in (int, float) and math.isfinite(value), 'Invalid/nonfinite score')
                    expected = 1 + sum(x > value for x in scores) + (sum(x == value for x in scores) - 1) / 2
                    require(item['priority_rank_expected'] == expected, 'Expected rank mismatch')
                    require(item['priority_tie_group_size'] == sum(x == value for x in scores), 'Tie size mismatch')
                    for key, value in case['context'].items():
                        require(item['context_features'][key] == value, 'Business context mismatch')
                for item in unscored:
                    require(item['priority_score'] is None and item['priority_rank_expected'] is None, 'Fabricated unscored prediction')
                if case.get('require_genuine_tie'):
                    require(any(x['priority_tie_group_size'] > 1 for x in supported), 'No genuine tie observed')
                collections = scanner_collections(folder)
                require(len(collections['failed_checks']) == document['counts']['failed_findings_total'], 'Raw scanner failed rows lost')
                raw_identity = {(x['check_id'], x['resource'], *x['file_line_range'][:2]) for x in collections['failed_checks']}
                saved_identity = {(x['check_id'], x['resource'], x['line_start'], x['line_end']) for x in supported + unscored}
                require(raw_identity == saved_identity, 'Raw/saved finding identity mismatch')
                for expectation in case['expected_checks']:
                    matches = [x for x in supported + unscored if x['check_id'] == expectation['rule'] and x['resource'] == expectation['resource']]
                    require(len(matches) == 1, 'Expected finding missing/nonunique: ' + expectation['rule'] + '/' + expectation['resource'])
                    if len(matches) != 1:
                        continue
                    item = matches[0]
                    if expectation['disposition'] == 'scored':
                        require(item.get('unsupported_for_ml') is False, 'Expected scorable finding is unscorable: ' + expectation['rule'])
                        for feature, expected_value in expectation['features'].items():
                            require(item.get('context_features', {}).get(feature) == expected_value,
                                    f"Feature mismatch {expectation['rule']}.{feature}: expected {expected_value}, actual {item.get('context_features', {}).get(feature)}")
                    else:
                        require(item.get('unsupported_reason') == 'UNSCORABLE_FEATURE_EXTRACTION', 'Expected unscorable classification missing')
                for expectation in case['expected_not_failed']:
                    key = expectation['rule'], expectation['resource']
                    require(any((x['check_id'], x['resource']) == key for x in collections['passed_checks']), 'Negative control has no raw PASSED evidence: ' + str(key))
                    require(not any((x['check_id'], x['resource']) == key for x in collections['failed_checks']), 'Negative control unexpectedly FAILED: ' + str(key))
                require(document['counts']['unscorable_findings'] >= case.get('minimum_unscorable', 0), 'Expected unscorable finding not observed')
                if case.get('reference'):
                    reference = json.loads((REPO / f"results/prototype/gate_v1/demo_v1/context_{case['reference']}.json").read_text())
                    require(operational_projection(document) == operational_projection(reference), 'D-040 operational regression mismatch')
    except Exception as error:
        schema_qa = 'FAIL'
        problems.append(f'QA exception {type(error).__name__}: {error}')
    return dict(case_id=case['id'], status='FAIL' if problems else 'PASS', problems=problems,
                groups=case['groups'], expected_gate=case['expected_gate'], actual_gate=document['gate_status'] if document else None,
                process_returncode=record['returncode'], schema_checksum_qa=schema_qa,
                evidence=str(folder), output_path=str(output), expected_error=case.get('expected_error'),
                counts=document['counts'] if document else None)


def verify_run(matrix, results, output, policy):
    statuses = {state: sum(x['status'] == state for x in results) for state in ('PASS', 'FAIL', 'BLOCKED', 'NOT_RUN')}
    covered, detected = set(), set()
    context_documents = []
    stability = []
    problems = []
    for result in results:
        if result['status'] == 'NOT_RUN':
            continue
        folder = output / 'cases' / result['case_id']
        raw = scanner_collections(folder)
        detected.update(x['check_id'] for x in raw['failed_checks'] if x['check_id'] in policy['supported_rules'])
        path = folder / 'result.json'
        if not path.exists() or result.get('actual_gate') not in ('PASS', 'REVIEW'):
            continue
        d = json.loads(path.read_text())
        if result['status'] == 'PASS':
            covered.update(x['check_id'] for x in d['ranked_supported_findings'])
        if result['case_id'].startswith('CTX-'):
            context_documents.append(d)
        case = next(x for x in matrix['cases'] if x['id'] == result['case_id'])
        if case.get('repeat_of'):
            reference = output / 'cases' / case['repeat_of'] / 'result.json'
            if not reference.exists():
                stability.append(dict(case_id=case['id'], status='NOT_RUN', reason='Reference not selected'))
            else:
                equal = operational_projection(d) == operational_projection(json.loads(reference.read_text()))
                stability.append(dict(case_id=case['id'], status='PASS' if equal else 'FAIL'))
                if not equal:
                    problems.append('Operational stability mismatch: ' + case['id'])
    context_ok = len(context_documents) == 8
    if context_ok:
        reference = context_documents[0]
        keys = ('environment', 'asset_criticality', 'data_sensitivity')
        context_ok = len({tuple(d['business_context'][k] for k in keys) for d in context_documents}) == 8
        context_ok &= len({d['artifact_id'] for d in context_documents}) == 1
        context_ok &= len({d['context_id'] for d in context_documents}) == 8 and len({d['run_id'] for d in context_documents}) == 8
        technical = lambda d: {x['finding_id']: {k: v for k, v in x['context_features'].items() if k not in keys} for x in d['ranked_supported_findings']}
        membership = lambda d: {x['finding_id'] for x in d['ranked_supported_findings'] + d['unsupported_findings']}
        context_ok &= all(technical(d) == technical(reference) and membership(d) == membership(reference) for d in context_documents)
    if len(context_documents) == 8 and not context_ok:
        problems.append('Context identity/technical-feature invariance failure')
    executed = [r for r in results if r['status'] != 'NOT_RUN']
    gate_states = sorted({r['actual_gate'] for r in executed if r['status'] == 'PASS' and r['actual_gate']})
    unscorable_ok = any(r['status'] == 'PASS' and r.get('counts') and r['counts']['unscorable_findings'] > 0 for r in results)
    regression_ok = all(any(r['case_id'] == key and r['status'] == 'PASS' for r in results) for key in ('REG-A', 'REG-B'))
    all_ok = (len(results) == len(matrix['cases']) and statuses['PASS'] == len(matrix['cases']) and
              len(covered) == 10 and context_ok and len(stability) == 2 and all(x['status'] == 'PASS' for x in stability)
              and gate_states == ['ERROR', 'PASS', 'REVIEW'] and unscorable_ok and regression_ok and not problems)
    return dict(status_counts=statuses, covered_rules=sorted(covered), detected_rules=sorted(detected),
                context_profiles_verified=len(context_documents), context_invariance_pass=bool(context_ok),
                stability=stability, gate_states=gate_states, unscorable_observed=unscorable_ok,
                regression_pass=regression_ok, problems=problems, all_required_criteria_pass=bool(all_ok))


def main():
    parser = argparse.ArgumentParser(description='Read-only verification of saved Extended P8 outputs')
    parser.add_argument('evidence', type=Path)
    args = parser.parse_args()
    policy = json.loads((REPO / 'results/main_benchmark/phase8_prototype_policy_v1.json').read_text())
    matrix = json.loads((args.evidence / 'matrix_snapshot.json').read_text())
    results = []
    for case in matrix['cases']:
        folder = args.evidence / 'cases' / case['id']
        if not (folder / 'execution.json').exists():
            results.append(dict(case_id=case['id'], status='NOT_RUN'))
            continue
        qa = verify_case(case, folder, json.loads((folder / 'execution.json').read_text()), policy)
        results.append(qa)
    aggregate = verify_run(matrix, results, args.evidence, policy)
    bad = []
    for line in (args.evidence / 'SHA256SUMS').read_text().splitlines():
        expected, relative = line.split('  ', 1)
        if hashlib.sha256((args.evidence / relative).read_bytes()).hexdigest() != expected:
            bad.append(relative)
    print(json.dumps(dict(aggregate=aggregate, checksum_mismatches=bad), indent=2))
    return 0 if aggregate['all_required_criteria_pass'] and not bad else 1


if __name__ == '__main__':
    raise SystemExit(main())
