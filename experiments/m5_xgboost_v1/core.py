"""Versioned M5 extension. Reuse frozen pure metrics, never old evaluator entrypoints."""
from __future__ import annotations
import csv
import hashlib
import json
import math
import platform
import subprocess
import time
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
import sklearn
import xgboost as xgb
from sklearn.compose import ColumnTransformer
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder
from scripts import evaluate_random_forest_v1 as rf
from scripts import compare_phase4_methods_v1 as stats

ROOT = Path(__file__).resolve().parents[2]
EXPERIMENT = ROOT / 'experiments/m5_xgboost_v1'
OUTPUT_ROOT = ROOT / 'results/main_ml_extensions/m5_xgboost_v1'
METRICS = ('ndcg_at_3', 'ndcg_at_5', 'spearman_priority')
TECHNICAL = tuple(rf.CONTEXT_FIELDS[3:])
TOL = 1e-12


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def read_json(path):
    return json.loads(Path(path).read_text(encoding='utf-8'))


def read_csv(path):
    with Path(path).open(encoding='utf-8', newline='') as f:
        reader = csv.DictReader(f)
        if len(reader.fieldnames) != len(set(reader.fieldnames)):
            raise ValueError(f'Duplicate header: {path}')
        return list(reader)


def dump_json(path, value):
    with Path(path).open('x', encoding='utf-8') as f:
        json.dump(value, f, indent=2, ensure_ascii=False, allow_nan=False)
        f.write('\n')


def dump_csv(path, rows, columns=None):
    columns = columns or list(rows[0])
    if len(columns) != len(set(columns)):
        raise ValueError('Duplicate output header')
    with Path(path).open('x', encoding='utf-8', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=columns, lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)


def mean(values):
    values = [v for v in values if v is not None]
    return math.fsum(values) / len(values) if values else None


def optional(value):
    return None if value in ('', None) else float(value)


def versions():
    return dict(python=platform.python_version(), numpy=np.__version__, pandas=pd.__version__,
                scikit_learn=sklearn.__version__, xgboost=xgb.__version__, joblib=joblib.__version__)


def config():
    c = read_json(EXPERIMENT / 'experiment_config.json')
    if c['predictors'] != list(rf.PRIMARY_FIELDS) or c['category_domains'] != rf.CATEGORIES:
        raise ValueError('M3 predictor/domain mismatch')
    if c['target'] != 'priority_target_norm' or c['runtime_versions'] != versions():
        raise ValueError('Target or runtime mismatch')
    return c


def verify_sources(c):
    refs = c['frozen_sources_sha256']
    bad = [p for p, digest in refs.items() if not (ROOT / p).is_file() or sha(ROOT / p) != digest]
    if bad:
        raise ValueError(f'Frozen source mismatch: {bad}')
    return {'checked': len(refs), 'mismatch_count': 0}


def verify_protocol():
    lines = (EXPERIMENT / 'protocol.sha256').read_text().splitlines()
    for line in lines:
        digest, path = line.split('  ', 1)
        if sha(ROOT / path) != digest:
            raise ValueError(f'M5 implementation freeze mismatch: {path}')
    return {'checked': len(lines), 'mismatch_count': 0,
            'manifest_sha256': sha(EXPERIMENT / 'protocol.sha256')}


def unique(rows, keys):
    result = {}
    for r in rows:
        key = tuple(r[k] for k in keys)
        if any(v == '' for v in key) or key in result:
            raise ValueError(f'Missing/duplicate key {keys}: {key}')
        result[key] = r
    return result


def severity_mapping():
    rows = read_csv(ROOT / rf.SEVERITY_PATH)
    mapping = rf.unique_mapping(rows, 'check_id', 'severity_numeric')
    if len(mapping) != 10 or any(v not in rf.SEVERITY_DOMAIN for v in mapping.values()):
        raise ValueError('Invalid D-022 mapping')
    return mapping


def frame(rows, mapping):
    return rf.predictor_frame(rows, rf.PRIMARY_ID, mapping)


def make_pipeline(c):
    pre = ColumnTransformer([
        ('categorical', OneHotEncoder(categories=[c['category_domains'][k] for k in rf.CONTEXT_FIELDS],
           drop=None, handle_unknown='error', sparse_output=False, dtype=float), list(rf.CONTEXT_FIELDS)),
        ('severity', 'passthrough', ['severity_numeric'])
    ], remainder='drop')
    return Pipeline([('preprocessing', pre), ('model', xgb.XGBRegressor(**c['xgboost_parameters']))])


def validate_partition(train, test):
    rf.validate_family_partition(train, test)
    for field in ('scenario_id', 'artifact_id', 'source_scenario_id', 'source_path'):
        if {r[field] for r in train} & {r[field] for r in test}:
            raise ValueError(f'Source/scenario leakage: {field}')


def validate_oof(rows, benchmark):
    lookup = unique(rows, ('finding_id',))
    expected = unique(benchmark, ('finding_id',))
    if lookup.keys() != expected.keys() or len(rows) != len(benchmark):
        raise ValueError('Missing/extra OOF finding')
    for key, r in lookup.items():
        if any(str(r[k]) != expected[key][k] for k in ('scenario_id', 'family_id', 'human_rank', 'relevance_grade', 'priority_target_norm')):
            raise ValueError('OOF identity/target mismatch')
        if not math.isfinite(float(r['m5_score'])):
            raise ValueError('Nonfinite OOF score')


def load_population(c):
    rows = read_csv(ROOT / c['benchmark_path'])
    ids = unique(rows, ('finding_id',))
    scenarios = defaultdict(list)
    for r in rows:
        scenarios[r['scenario_id']].append(r)
    if len(rows) != 300 or len(scenarios) != 40 or len({r['family_id'] for r in rows}) != 10:
        raise ValueError('Wrong benchmark population')
    targets = unique(read_csv(ROOT / c['target_path']), ('scenario_id', 'finding_id'))
    annotation = unique(read_csv(ROOT / 'results/main_annotation/annotation_v1.csv'), ('scenario_id', 'finding_id'))
    if set(targets) != set(annotation) or set(targets) != {(r['scenario_id'], r['finding_id']) for r in rows}:
        raise ValueError('Target/annotation population mismatch')
    features = unique(read_csv(ROOT / 'results/main_context_features/features_v1.csv'), ('finding_id',))
    contexts = unique(read_csv(ROOT / 'dataset/main/context/phase4_scenario_context_v1.csv'), ('scenario_id',))
    folds = read_csv(ROOT / rf.FOLD_PATH)
    fold_map = rf.unique_mapping(folds, 'family_id', 'evaluation_fold')
    if len(fold_map) != 10 or set(fold_map.values()) != {'1', '2', '3', '4', '5'}:
        raise ValueError('Wrong fold manifest')
    mapping = severity_mapping()
    if set(mapping) != {r['check_id'] for r in rows}:
        raise ValueError('Severity coverage mismatch')
    frame(rows, mapping)
    for r in rows:
        t = targets[(r['scenario_id'], r['finding_id'])]
        for field in ('human_rank', 'scenario_size', 'relevance_grade', c['target']):
            if r[field] != t[field]:
                raise ValueError(f'Target mismatch: {field}')
        if r['human_rank'] != annotation[(r['scenario_id'], r['finding_id'])]['human_rank']:
            raise ValueError('Annotation rank mismatch')
        y = float(r[c['target']])
        if not math.isfinite(y) or not 0 <= y <= 1:
            raise ValueError('Invalid frozen target')
        f = features[(r['finding_id'],)]
        if f['scenario_id'] != r['source_scenario_id']:
            raise ValueError('Feature source namespace mismatch')
        for field in TECHNICAL + ('check_id', 'resource', 'source_path'):
            if r[field] != f[field]:
                raise ValueError(f'Frozen feature mismatch: {field}')
        ctx = contexts[(r['scenario_id'],)]
        for field in ('family_id', 'artifact_id', 'context_profile_id', *rf.CONTEXT_FIELDS[:3]):
            if r[field] != ctx[field]:
                raise ValueError(f'Context mismatch: {field}')
    for sid, group in scenarios.items():
        if sorted(int(r['human_rank']) for r in group) != list(range(1, len(group) + 1)):
            raise ValueError('Rank permutation mismatch')
        if any(int(r['scenario_size']) != len(group) for r in group):
            raise ValueError('Scenario size mismatch')
        for field in ('family_id', 'artifact_id', 'source_scenario_id', 'context_profile_id', *rf.CONTEXT_FIELDS[:3]):
            if len({r[field] for r in group}) != 1:
                raise ValueError('Scenario identity not constant')
    for f in folds:
        part = [r for r in rows if r['family_id'] == f['family_id']]
        if len(part) != int(f['finding_count']) or len({r['scenario_id'] for r in part}) != int(f['scenario_count']):
            raise ValueError('Manifest family counts mismatch')
    m3 = unique(read_csv(ROOT / 'results/main_ml/random_forest_v1_oof_scores.csv'), ('finding_id',))
    if m3.keys() != ids.keys():
        raise ValueError('M3/M5 finding population mismatch')
    for key, r in ids.items():
        s = m3[key]
        for field in ('scenario_id', 'family_id', 'human_rank', 'relevance_grade', c['target']):
            if r[field] != s[field]:
                raise ValueError(f'M3 identity mismatch: {field}')
        if s['evaluation_fold'] != fold_map[r['family_id']] or s['primary_configuration_id'] != rf.PRIMARY_ID:
            raise ValueError('M3 method/fold mismatch')
    return rows, fold_map, mapping


def preflight():
    c = config()
    frozen = verify_sources(c)
    protocol = verify_protocol()
    rows, fold_map, mapping = load_population(c)
    return c, rows, fold_map, mapping, dict(frozen_sources=frozen, protocol=protocol,
        population=dict(findings=len(rows), scenarios=len({r['scenario_id'] for r in rows}),
                        families=len(set(fold_map))), runtime_versions=versions())


def scenario_results(oof, fold_map, c):
    groups = defaultdict(list)
    for r in oof:
        groups[r['scenario_id']].append(r)
    result = []
    for sid, rows in sorted(groups.items()):
        result.append(dict(configuration_id=c['configuration_id'], scenario_id=sid,
            family_id=rows[0]['family_id'], evaluation_fold=int(fold_map[rows[0]['family_id']]),
            **rf.scenario_metrics([int(r['relevance_grade']) for r in rows],
                  [int(r['human_rank']) for r in rows], [float(r['m5_score']) for r in rows])))
    return result


def saved_m3_metrics():
    rows = [r for r in read_csv(ROOT / 'results/main_ml/random_forest_v1_scenario_metrics.csv')
            if r['configuration_id'] == rf.PRIMARY_ID]
    for r in rows:
        for m in METRICS:
            r[m] = optional(r[m])
    return unique(rows, ('scenario_id',))


def comparisons(scenarios, c):
    m3 = saved_m3_metrics()
    paired, summaries, families = [], {}, []
    for metric in METRICS:
        part = []
        for r in scenarios:
            old = m3[(r['scenario_id'],)]
            for field in ('family_id', 'evaluation_fold', 'scenario_size'):
                if str(r[field]) != str(old[field]):
                    raise ValueError('Paired identity mismatch')
            a, b = r[metric], old[metric]
            eligible = a is not None and b is not None
            d = a - b if eligible else None
            part.append(dict(experiment_id=c['experiment_id'], method_a='M5', method_b='M3', metric=metric,
                scenario_id=r['scenario_id'], family_id=r['family_id'], evaluation_fold=r['evaluation_fold'],
                scenario_size=r['scenario_size'], value_a=a, value_b=b, paired_difference=d,
                eligibility='eligible' if eligible else 'excluded',
                exclusion_reason='' if eligible else ('scenario_size_below_5' if metric == 'ndcg_at_5' else 'undefined_spearman'),
                win_tie_loss=stats.win_tie_loss(d) if eligible else ''))
        paired.extend(part)
        eligible = [r for r in part if r['eligibility'] == 'eligible']
        diffs = [r['paired_difference'] for r in eligible]
        k = len({r['family_id'] for r in eligible})
        if metric in METRICS[:2] and (len(eligible), k) != ((40, 10) if metric == METRICS[0] else (20, 7)):
            raise ValueError('NDCG eligibility population mismatch')
        p, assignments = stats.exact_family_permutation(part)
        ci = stats.cluster_bootstrap(part, seed=20261007, replicates=10000)
        counts = Counter(r['win_tie_loss'] for r in eligible)
        summaries[metric] = dict(role='primary' if metric == METRICS[0] else 'secondary_exploratory',
            scenarios=len(eligible), families=k, excluded_scenarios=len(part)-len(eligible),
            m5_paired_mean=mean([r['value_a'] for r in eligible]), m3_paired_mean=mean([r['value_b'] for r in eligible]),
            delta_macro=mean(diffs), median_delta=float(np.median(diffs)),
            wins=counts['win'], ties=counts['tie'], losses=counts['loss'],
            win_rate_all=counts['win']/len(diffs),
            win_rate_decisive=counts['win']/(counts['win']+counts['loss']) if counts['win']+counts['loss'] else None,
            raw_p=p, permutation_assignments=assignments, bootstrap_95_ci=list(ci))
        for family in sorted({r['family_id'] for r in part}):
            g = [r for r in eligible if r['family_id'] == family]
            w = Counter(r['win_tie_loss'] for r in g)
            families.append(dict(metric=metric, family_id=family, scenarios=len(g),
                m3_macro=mean([r['value_b'] for r in g]), m5_macro=mean([r['value_a'] for r in g]),
                delta_macro=mean([r['paired_difference'] for r in g]), wins=w['win'], ties=w['tie'], losses=w['loss']))
    holm = stats.holm_adjust({m: s['raw_p'] for m, s in summaries.items()})
    for m, value in holm.items():
        summaries[m]['holm_p'] = value
        summaries[m]['reject_at_alpha_0_05'] = value < 0.05
    return paired, dict(experiment_id=c['experiment_id'], comparison='M5 - accepted M3',
        source='new extension; frozen D-033 unchanged', holm_family=list(METRICS), holm_family_size=3,
        permutation_unit='source family', statistic='scenario macro A-B', bootstrap=dict(seed=20261007,
        replicates=10000, unit='family with full duplication', method='linear', role='descriptive only'),
        assumptions=['family sign symmetry/exchangeability', 'families treated as independent clusters'], analyses=summaries), families


def comparison_matrix(scenarios):
    a = read_json(ROOT / 'results/main_baselines/severity_baseline_v1_summary.json')['metrics']
    b = read_json(ROOT / 'results/main_baselines/contextual_baseline_v1_summary.json')['variants']['primary']
    rf_summary = read_json(ROOT / 'results/main_ml/random_forest_v1_summary.json')['configurations']
    methods = [('M1', 'severity_only', a), ('M2', 'contextual_rule / primary', b),
               ('M3', rf.PRIMARY_ID, rf_summary[rf.PRIMARY_ID]),
               ('M4', rf.ABLATION_ID, rf_summary[rf.ABLATION_ID]),
               ('M5', 'xgb_severity_context_v1', rf.summarize_scenarios(scenarios))]
    results = []
    for method, identity, data in methods:
        for metric in METRICS:
            block = data[metric]
            count = block.get('eligible_scenarios', block.get('defined_scenarios'))
            value = block.get('macro_mean', block.get('macro_mean_defined_only'))
            if method == 'M1':
                source = ROOT / 'results/main_baselines/severity_baseline_v1_scenario_metrics.csv'
                metricrows = read_csv(source)
            elif method == 'M2':
                metricrows = [r for r in read_csv(ROOT / 'results/main_baselines/contextual_baseline_v1_scenario_metrics.csv') if r['variant'] == 'primary']
            elif method in ('M3', 'M4'):
                metricrows = [r for r in read_csv(ROOT / 'results/main_ml/random_forest_v1_scenario_metrics.csv') if r['configuration_id'] == identity]
            else:
                metricrows = scenarios
            fam = len({r['family_id'] for r in metricrows if optional(r[metric]) is not None})
            results.append(dict(method=method, configuration_id=identity, metric=metric, macro_mean=value,
                                eligible_scenarios=count, eligible_families=fam,
                                provenance='new M5 OOF' if method == 'M5' else 'accepted frozen summary; not rerun'))
    return results


def expected_ranks(scores):
    return [1 + sum(s > value for s in scores) + (scores.count(value)-1)/2 for value in scores]


def diagnostics(benchmark, oof, scenarios, paired):
    old = unique(read_csv(ROOT / 'results/main_ml/random_forest_v1_oof_scores.csv'), ('finding_id',))
    new = unique(oof, ('finding_id',))
    by_scenario = defaultdict(list)
    for r in benchmark:
        by_scenario[r['scenario_id']].append(r)
    findings = []
    mapping = severity_mapping()
    for sid, group in sorted(by_scenario.items()):
        s3 = [float(old[(r['finding_id'],)]['primary_score']) for r in group]
        s5 = [float(new[(r['finding_id'],)]['m5_score']) for r in group]
        r3, r5 = expected_ranks(s3), expected_ranks(s5)
        for i, r in enumerate(group):
            findings.append({k:r[k] for k in ('finding_id', 'scenario_id', 'family_id', 'check_id', 'resource_role',
                 'context_profile_id', *rf.CONTEXT_FIELDS[:3], 'human_rank', *TECHNICAL)})
            findings[-1].update(severity_numeric=int(mapping[r['check_id']]), m3_score=s3[i], m5_score=s5[i],
                m3_expected_rank=r3[i], m5_expected_rank=r5[i], m3_rank_displacement=r3[i]-int(r['human_rank']),
                m5_rank_displacement=r5[i]-int(r['human_rank']),
                absolute_displacement_change=abs(r5[i]-int(r['human_rank']))-abs(r3[i]-int(r['human_rank'])))
    # Every observed category is retained, sparse groups have counts but no numeric error summary.
    finding_groups = []
    for field in ('check_id', 'resource_role', 'context_profile_id', *rf.CONTEXT_FIELDS[:3], 'severity_numeric', *TECHNICAL[:-6],
                  'public_access', 'wildcard_action', 'wildcard_resource', 'encryption_missing', 'logging_missing'):
        if field in {g['group_field'] for g in finding_groups}:
            continue
        for value in sorted({str(r[field]) for r in findings}):
            group = [r for r in findings if str(r[field]) == value]
            n, ns, nf = len(group), len({r['scenario_id'] for r in group}), len({r['family_id'] for r in group})
            sparse = n < 5 or ns < 3 or nf < 2
            finding_groups.append(dict(group_field=field, group_value=value, findings=n, scenarios=ns, families=nf,
                sparse_group=sparse, m3_mean_rank_displacement=None if sparse else mean([r['m3_rank_displacement'] for r in group]),
                m5_mean_rank_displacement=None if sparse else mean([r['m5_rank_displacement'] for r in group]),
                mean_absolute_displacement_change=None if sparse else mean([r['absolute_displacement_change'] for r in group])))
    lookup = {r['scenario_id']:r for r in benchmark}
    scenario_groups = []
    for field in ('context_profile_id', *rf.CONTEXT_FIELDS[:3]):
        for value in sorted({r[field] for r in benchmark}):
            group = [r for r in scenarios if lookup[r['scenario_id']][field] == value]
            nf = len({r['family_id'] for r in group})
            sparse = len(group)<3 or nf<2
            paired3 = [p for p in paired if p['metric']=='ndcg_at_3' and lookup[p['scenario_id']][field]==value]
            scenario_groups.append(dict(group_field=field, group_value=value, scenarios=len(group), families=nf,
                findings=sum(r['scenario_size'] for r in group), sparse_group=sparse,
                m5_ndcg3_macro=None if sparse else mean([r['ndcg_at_3'] for r in group]),
                m3_ndcg3_macro=None if sparse else mean([p['value_b'] for p in paired3]),
                delta_macro=None if sparse else mean([p['paired_difference'] for p in paired3])))
    eligible = [r for r in paired if r['metric']=='ndcg_at_3' and r['eligibility']=='eligible']
    diffs = sorted(r['paired_difference'] for r in eligible)
    low, high = diffs[4], diffs[-5]
    cases = []
    for r in eligible:
        tags = []
        if r['paired_difference'] <= low: tags.append('bottom5_M5_minus_M3_including_boundary_ties')
        if r['paired_difference'] >= high: tags.append('top5_M5_minus_M3_including_boundary_ties')
        if tags: cases.append(dict(scenario_id=r['scenario_id'], family_id=r['family_id'],
            m3_ndcg3=r['value_b'], m5_ndcg3=r['value_a'], delta=r['paired_difference'], selection_tags=';'.join(tags)))
    return findings, finding_groups, scenario_groups, cases


def importance_rows(pipeline, fold):
    names = list(pipeline.named_steps['preprocessing'].get_feature_names_out())
    if len(names) != 47 or len(set(names)) != 47:
        raise ValueError('Unexpected encoded predictor schema')
    gain = pipeline.named_steps['model'].get_booster().get_score(importance_type='total_gain')
    weight = pipeline.named_steps['model'].get_booster().get_score(importance_type='weight')
    result = []
    logical = [k for k in rf.CONTEXT_FIELDS for _ in rf.CATEGORIES[k]] + ['severity_numeric']
    for i, (name, field) in enumerate(zip(names, logical)):
        result.append(dict(evaluation_fold=fold, encoded_feature=name, logical_feature=field,
                           total_gain=float(gain.get(f'f{i}', 0)), split_count=float(weight.get(f'f{i}', 0))))
    return result


def assert_new_output(output):
    output = Path(output).resolve()
    if not output.is_relative_to(OUTPUT_ROOT.resolve()) or output == OUTPUT_ROOT.resolve():
        raise ValueError('Output must be a fresh child of results/main_ml_extensions/m5_xgboost_v1')
    if output.exists():
        raise FileExistsError(f'Existing output directory; no overwrite: {output}')
    return output


def checksum_directory(output, filename='artifacts.sha256'):
    entries = []
    for path in sorted(Path(output).rglob('*')):
        if path.is_file() and path.name != filename:
            entries.append(f'{sha(path)}  {path.relative_to(output).as_posix()}\n')
    with (Path(output)/filename).open('x', encoding='utf-8') as f:
        f.writelines(entries)


def execute(output):
    output = assert_new_output(output)
    c, benchmark, fold_map, mapping, qa = preflight()
    output.parent.mkdir(parents=True, exist_ok=True)
    output.mkdir()  # exclusive directory; partial state is preserved on failure
    started = datetime.now(timezone.utc).isoformat()
    timer = time.perf_counter()
    oof, folds, importance = [], [], []
    source_keys = ('scenario_id', 'finding_id', 'family_id', 'human_rank', 'relevance_grade', 'priority_target_norm')
    try:
        for fold in range(1, 6):
            train = [r for r in benchmark if int(fold_map[r['family_id']]) != fold]
            test = [r for r in benchmark if int(fold_map[r['family_id']]) == fold]
            validate_partition(train, test)
            x_train, x_test = frame(train, mapping), frame(test, mapping)
            y_train = np.asarray([float(r[c['target']]) for r in train])
            pipeline = make_pipeline(c)
            fit_start = time.perf_counter()
            pipeline.fit(x_train, y_train)  # exactly one M5 fit per pre-existing outer fold
            scores = pipeline.predict(x_test)
            fit_seconds = time.perf_counter() - fit_start
            if scores.shape != (len(test),) or not np.isfinite(scores).all():
                raise ValueError('Invalid M5 predictions')
            for r, score in zip(test, scores):
                oof.append({**{k:r[k] for k in source_keys}, 'evaluation_fold':fold,
                    'm5_score':float(score), 'configuration_id':c['configuration_id']})
            booster = pipeline.named_steps['model'].get_booster()
            with (output/f'fold_{fold}_booster.ubj').open('xb') as f:
                f.write(booster.save_raw(raw_format='ubj'))
            dump_json(output/f'fold_{fold}_booster_config.json', json.loads(booster.save_config()))
            names = list(pipeline.named_steps['preprocessing'].get_feature_names_out())
            folds.append(dict(evaluation_fold=fold, train_rows=len(train), test_rows=len(test),
                train_families=sorted({r['family_id'] for r in train}), test_families=sorted({r['family_id'] for r in test}),
                train_scenarios=sorted({r['scenario_id'] for r in train}), test_scenarios=sorted({r['scenario_id'] for r in test}),
                train_finding_ids=[r['finding_id'] for r in train], test_finding_ids=[r['finding_id'] for r in test],
                train_artifacts=sorted({r['artifact_id'] for r in train}), test_artifacts=sorted({r['artifact_id'] for r in test}),
                predictors=list(x_train.columns), encoded_features=names, fit_seconds=fit_seconds,
                xgb_parameters={k:pipeline.named_steps['model'].get_params()[k] for k in c['xgboost_parameters']}, family_overlap=0, source_overlap=0))
            importance.extend(importance_rows(pipeline, fold))
        order = {r['finding_id']:i for i,r in enumerate(benchmark)}
        oof.sort(key=lambda r:order[r['finding_id']])
        validate_oof(oof, benchmark)
        scenarios = scenario_results(oof, fold_map, c)
        paired, statistical, families = comparisons(scenarios, c)
        findings, finding_groups, scenario_groups, cases = diagnostics(benchmark, oof, scenarios, paired)
        fold_metrics = []
        for fold in range(1,6):
            group = [r for r in scenarios if r['evaluation_fold']==fold]
            fold_metrics.append(dict(evaluation_fold=fold, scenarios=len(group), families=len({r['family_id'] for r in group}),
                findings=sum(r['scenario_size'] for r in group), **{m:mean([r[m] for r in group]) for m in METRICS}))
        dump_csv(output/'m5_oof_scores.csv', oof)
        dump_csv(output/'m5_scenario_metrics.csv', scenarios)
        dump_csv(output/'m5_fold_metrics.csv', fold_metrics)
        dump_csv(output/'m3_m5_family_metrics.csv', families)
        dump_csv(output/'m3_m5_paired_comparison.csv', paired)
        dump_csv(output/'comparison_matrix.csv', comparison_matrix(scenarios))
        dump_csv(output/'finding_diagnostics.csv', findings)
        dump_csv(output/'finding_group_diagnostics.csv', finding_groups)
        dump_csv(output/'scenario_group_diagnostics.csv', scenario_groups)
        dump_csv(output/'fixed_extreme_scenarios.csv', cases)
        dump_csv(output/'training_feature_importance.csv', importance)
        dump_json(output/'statistical_summary.json', statistical)
        dump_json(output/'fold_provenance.json', folds)
        dump_json(output/'experiment_config_snapshot.json', c)
        qa.update(oof_coverage=300, missing_predictions=0, duplicate_predictions=0, nonfinite_predictions=0,
            family_leakage=0, source_overlap=0, logical_predictors=13, encoded_predictors=47,
            identical_m3_population=True, frozen_sources_after=verify_sources(c))
        dump_json(output/'leakage_integrity_qa.json', qa)
        dump_json(output/'m5_summary.json', dict(experiment_id=c['experiment_id'], method_id='M5',
            configuration_id=c['configuration_id'], population=qa['population'], metrics=rf.summarize_scenarios(scenarios),
            score_min=min(r['m5_score'] for r in oof), score_max=max(r['m5_score'] for r in oof),
            raw_score_policy='unclipped, unrounded model.predict output; higher = higher priority',
            status='executed_pending_independent_QA_and_researcher_review',
            scientific_authority_boundary='D-030/D-033/D-036 and D-038 deployment unchanged'))
        git = subprocess.run(['git','status','--short'], cwd=ROOT, text=True, capture_output=True, check=True).stdout
        revision = subprocess.run(['git','rev-parse','HEAD'], cwd=ROOT, text=True, capture_output=True, check=True).stdout.strip()
        dump_json(output/'execution_metadata.json', dict(started_at_utc=started,
            ended_at_utc=datetime.now(timezone.utc).isoformat(), elapsed_seconds=time.perf_counter()-timer,
            fits=5, full_data_fits=0, rf_fits=0, seed=20261006, runtime_versions=versions(),
            config_sha256=sha(EXPERIMENT/'experiment_config.json'), protocol_manifest_sha256=sha(EXPERIMENT/'protocol.sha256'),
            git_revision=revision, git_status_short=git, git_status_sha256=hashlib.sha256(git.encode()).hexdigest(),
            training_order='unchanged benchmark CSV order; ascending evaluation folds',
            model_files_role='outer-fold XGB diagnostic models; no deployment package change'))
        checksum_directory(output)
        return dict(output=str(output), status='execution_completed_pending_independent_QA',
                    elapsed_seconds=time.perf_counter()-timer, metrics=rf.summarize_scenarios(scenarios))
    except Exception as exc:
        dump_json(output/'FAILED_RUN.json', dict(error=repr(exc), completed_folds=len(folds), started_at_utc=started,
             message='Partial artifacts retained; no automatic retry/overwrite or hyperparameter change'))
        raise
