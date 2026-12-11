"""Run frozen synthetic engineering cases. Never fit or invoke scientific evaluators."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

BASE = Path(__file__).resolve().parent
REPO = BASE.parents[1]
sys.path.insert(0, str(REPO))
from scripts.prototype_v1.trust import ANCHORS, _verify_bundle
from scripts.train_deployment_model_v1 import runtime_versions
from scripts.prototype_v1.normalization_identity import source_manifest
from verify_matrix import verify_case, verify_run
from test_report import generate_reports


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def dump(path, value):
    with path.open('x') as stream:
        json.dump(value, stream, indent=2, ensure_ascii=False)


def write_checksums(output):
    target = output / 'SHA256SUMS'
    files = [p for p in sorted(output.rglob('*')) if p.is_file() and p != target]
    lines = [f'{digest(p)}  {p.relative_to(output).as_posix()}' for p in files]
    with target.open('x') as stream:
        stream.write('\n'.join(lines) + '\n')


def preflight(output):
    metadata, policy = _verify_bundle(REPO, ANCHORS)
    assert runtime_versions() == metadata['runtime_versions'], 'Runtime mismatch'
    references = dict(policy['frozen_source_sha256'])
    implementation = json.loads((REPO / 'results/prototype/gate_v1/security_gate_v1_acceptance.json').read_text())
    references.update(implementation['accepted_implementation_artifacts_sha256'])
    references.update({str(p): h for p, h in ANCHORS.items()})
    for relative, expected in references.items():
        assert digest(REPO / relative) == expected, relative
    for directory in ('scripts', 'docs', 'demo'):
        for path in (REPO / directory).rglob('*'):
            if path.is_file() and '__pycache__' not in path.parts:
                references.setdefault(str(path.relative_to(REPO)), digest(path))
    mirror = Path('/home/phanquan277/.local/share/context-aware-iac-security-gate/d040_provider_mirror_v1')
    config = mirror / 'terraform-cli.tfrc'
    archive = mirror / 'registry.terraform.io/hashicorp/aws/terraform-provider-aws_5.100.0_linux_amd64.zip'
    assert digest(config) == '60835d60c43aa88eae2bf83db18aaddb3acd51194986557d23a2829859f10fc3'
    assert digest(archive) == '1589a2266af699cbd5d80737a0fe02e54ec9cf2ca54e7e00ac51c7359056f274'
    environment = {
        'HOME': os.environ['HOME'], 'PATH': '/usr/bin:/bin',
        'PYTHONDONTWRITEBYTECODE': '1', 'TF_CLI_CONFIG_FILE': str(config),
        'TF_IN_AUTOMATION': '1', 'CHECKPOINT_DISABLE': '1',
        'AWS_CONFIG_FILE': '/dev/null', 'AWS_SHARED_CREDENTIALS_FILE': '/dev/null',
        'AWS_EC2_METADATA_DISABLED': 'true',
    }
    checks = []
    for command in ([str(REPO / '.venv/bin/python'), '--version'],
                    ['/usr/bin/terraform', 'version', '-json'],
                    [str(REPO / '.venv/bin/checkov'), '--version'],
                    ['/usr/bin/unshare', '-Urn', '--', 'true']):
        result = subprocess.run(command, env=environment, capture_output=True, text=True, timeout=40)
        checks.append(dict(command=command, returncode=result.returncode, stdout=result.stdout, stderr=result.stderr))
        assert result.returncode == 0, checks[-1]
    assert json.loads(checks[1]['stdout'])['terraform_version'] == '1.16.2'
    assert checks[2]['stdout'].strip() == '3.3.17'
    status = subprocess.check_output(['git', 'status', '--short'], cwd=REPO, text=True)
    result = dict(status='PASS', runtime=runtime_versions(), commands=checks,
                  protected_sha256=references, git_status=status,
                  environment=environment, fixture_manifest_sha256=digest(BASE / 'fixture_manifest.json'),
                  matrix_sha256=digest(BASE / 'test_matrix.json'))
    dump(output / 'preflight.json', result)
    return result, policy


def execute_case(case, output, environment):
    folder = output / 'cases' / case['id']
    folder.mkdir(parents=True)
    fixture = REPO / 'demo/terraform_v1' if case['fixture'] == '@d040' else BASE / 'fixtures' / case['fixture']
    before = source_manifest(fixture) if case['expected_gate'] != 'ERROR' else {
        str(p.relative_to(fixture)): digest(p) for p in fixture.rglob('*.tf')}
    destination = folder / 'result.json'
    sentinel = None
    if case.get('output_mode') == 'missing_parent':
        destination = folder / 'absent-parent/result.json'
    if case.get('output_mode') == 'existing':
        sentinel = b'PRESERVE EXISTING USER FILE\n'
        destination.write_bytes(sentinel)
    context = dict(case['context'])
    if case.get('invalid_context'):
        context['environment'] = 'staging'
    command = ['/usr/bin/unshare', '-Urn', '--', str(REPO / '.venv/bin/python'), '-B',
               str(BASE / 'observe_cli.py'), '--evidence-dir', str(folder), '--',
               '--terraform', str(fixture), '--environment', context['environment'],
               '--asset-criticality', context['asset_criticality'],
               '--data-sensitivity', context['data_sensitivity'], '--output', str(destination)]
    record = dict(case_id=case['id'], command=command, cwd=str(REPO), context=context,
                  fixture=str(fixture), fixture_source_sha256=before,
                  output_path=str(destination), started_at_utc=datetime.now(timezone.utc).isoformat())
    try:
        with (folder / 'stdout.log').open('x') as stdout, (folder / 'stderr.log').open('x') as stderr:
            result = subprocess.run(command, env=environment, cwd=REPO, stdout=stdout, stderr=stderr, timeout=750)
        record['returncode'] = result.returncode
    except subprocess.TimeoutExpired:
        record['returncode'] = None
        record['harness_error'] = 'Harness timeout; preserve all evidence'
    record['ended_at_utc'] = datetime.now(timezone.utc).isoformat()
    after = {str(p.relative_to(fixture)): digest(p) for p in fixture.rglob('*.tf')}
    record['fixture_source_unchanged'] = before == after
    record['existing_file_preserved'] = sentinel is None or destination.read_bytes() == sentinel
    dump(folder / 'execution.json', record)
    return record


def main():
    parser = argparse.ArgumentParser(description='Extended P8 engineering matrix; no scientific evaluation')
    parser.add_argument('--group', action='append', type=int, choices=range(1, 10))
    parser.add_argument('--case', action='append')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    output = args.output.absolute() if args.output else Path(tempfile.mkdtemp(prefix='phase8-extended-'))
    if args.output:
        if output.exists() or output.is_symlink():
            parser.error('Evidence directory already exists; choose a fresh destination')
        output.mkdir(parents=True)
    matrix = json.loads((BASE / 'test_matrix.json').read_text())
    manifest = json.loads((BASE / 'fixture_manifest.json').read_text())
    for name, value in manifest['fixtures'].items():
        for relative, expected in value['files'].items():
            assert digest(BASE / 'fixtures' / name / relative) == expected
    dump(output / 'matrix_snapshot.json', matrix)
    dump(output / 'fixture_manifest_snapshot.json', manifest)
    try:
        baseline, policy = preflight(output)
    except Exception as error:
        dump(output / 'preflight_failure.json', dict(error=str(error), status='BLOCKED'))
        print(f'BLOCKED preflight: {error}; {output}', flush=True)
        return 2
    results = []
    for case in matrix['cases']:
        selected = (not args.group or bool(set(args.group) & set(case['groups']))) and (not args.case or case['id'] in args.case)
        if not selected:
            results.append(dict(case_id=case['id'], status='NOT_RUN', reason='Not selected by group/case filter'))
            continue
        print('RUN', case['id'], flush=True)
        record = execute_case(case, output, baseline['environment'])
        qa = verify_case(case, output / 'cases' / case['id'], record, policy)
        dump(output / 'cases' / case['id'] / 'qa.json', qa)
        results.append(qa)
        print(qa['status'], case['id'], '; '.join(qa['problems']), flush=True)
        changed = [p for p, h in baseline['protected_sha256'].items() if digest(REPO / p) != h]
        if changed:
            dump(output / 'integrity_failure.json', dict(changed=changed))
            print('STOP: frozen source changed', changed, flush=True)
            break
    dump(output / 'case_results.json', results)
    aggregate = verify_run(matrix, results, output, policy)
    dump(output / 'aggregate_qa.json', aggregate)
    generate_reports(matrix, results, output, aggregate, baseline)
    changed = [p for p, h in baseline['protected_sha256'].items() if digest(REPO / p) != h]
    dump(output / 'postflight.json', dict(protected_unchanged=not changed, changed=changed,
        protected_count=len(baseline['protected_sha256']), git_status=subprocess.check_output(['git', 'status', '--short'], text=True),
        git_diff_check=subprocess.run(['git', 'diff', '--check'], capture_output=True, text=True).returncode))
    write_checksums(output)
    print('EVIDENCE', output, aggregate['status_counts'], 'coverage', aggregate['covered_rules'], flush=True)
    return 0 if aggregate['all_required_criteria_pass'] and not changed else 1


if __name__ == '__main__':
    raise SystemExit(main())
