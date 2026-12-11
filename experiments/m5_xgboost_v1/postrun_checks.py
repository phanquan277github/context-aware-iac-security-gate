"""Supplemental output/provenance QA; saved M5 models only, no training/prediction."""
import argparse
import ast
import collections
import json
import math
import subprocess
from pathlib import Path
import xgboost
from . import verify as v

ROOT=v.ROOT
BASE=ROOT/'results/main_ml_extensions/m5_xgboost_v1'


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--run',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True);args=parser.parse_args();run=args.run
    c=v.read_json(v.EXPERIMENT/'experiment_config.json')
    scenarios=v.read_csv(run/'m5_scenario_metrics.csv');smap={r['scenario_id']:r for r in scenarios}
    paired=v.read_csv(run/'m3_m5_paired_comparison.csv')
    primary={r['scenario_id']:r for r in paired if r['metric']=='ndcg_at_3'}
    benchmark=v.read_csv(ROOT/c['benchmark_path']);bm={r['scenario_id']:r for r in benchmark}
    for f in v.read_csv(run/'m5_fold_metrics.csv'):
        group=[r for r in scenarios if r['evaluation_fold']==f['evaluation_fold']]
        assert int(f['scenarios'])==len(group)
        assert int(f['findings'])==sum(int(r['scenario_size']) for r in group)
        assert int(f['families'])==len({r['family_id'] for r in group})
        for metric in v.METRICS:
            values=[v.opt(r[metric]) for r in group if v.opt(r[metric]) is not None]
            v.check_close(v.avg(values),v.opt(f[metric]),'fold '+metric)
    groups=v.read_csv(run/'scenario_group_diagnostics.csv')
    for g in groups:
        rows=[r for r in scenarios if bm[r['scenario_id']][g['group_field']]==g['group_value']]
        ns,nf,n=len(rows),len({r['family_id'] for r in rows}),sum(int(r['scenario_size']) for r in rows)
        assert (ns,nf,n)==(int(g['scenarios']),int(g['families']),int(g['findings']))
        sparse=ns<3 or nf<2;assert (g['sparse_group']=='True')==sparse
        for column,values in [('m5_ndcg3_macro',[float(r['ndcg_at_3']) for r in rows]),
            ('m3_ndcg3_macro',[float(primary[r['scenario_id']]['value_b']) for r in rows]),
            ('delta_macro',[float(primary[r['scenario_id']]['paired_difference']) for r in rows])]:
            v.check_close(None if sparse else v.avg(values),v.opt(g[column]),'scenario group '+column)
    summarypaths=[ROOT/'results/main_baselines/severity_baseline_v1_summary.json',ROOT/'results/main_baselines/contextual_baseline_v1_summary.json',ROOT/'results/main_ml/random_forest_v1_summary.json']
    m1,m2,rf=[v.read_json(p) for p in summarypaths]
    sources={'M1':m1['metrics'],'M2':m2['variants']['primary'],
      'M3':rf['configurations']['rf_severity_context_v1'],'M4':rf['configurations']['rf_context_only_v1'],
      'M5':v.read_json(run/'m5_summary.json')['metrics']}
    for r in v.read_csv(run/'comparison_matrix.csv'):
        b=sources[r['method']][r['metric']]
        v.check_close(b.get('macro_mean',b.get('macro_mean_defined_only')),float(r['macro_mean']),'matrix')
        assert int(r['eligible_scenarios'])==b.get('eligible_scenarios',b.get('defined_scenarios'))
    expected_names=[f'categorical__{field}_{value}' for field,values in c['category_domains'].items() for value in values]+['severity__severity_numeric']
    importance=v.read_csv(run/'training_feature_importance.csv')
    models=[]
    for fold in range(1,6):
        model=xgboost.Booster(params={'nthread':1});model.load_model(run/f'fold_{fold}_booster.ubj')
        assert model.num_boosted_rounds()==300 and model.num_features()==47
        gain=model.get_score(importance_type='total_gain');weight=model.get_score(importance_type='weight')
        rows=[r for r in importance if int(r['evaluation_fold'])==fold]
        assert [r['encoded_feature'] for r in rows]==expected_names
        for i,r in enumerate(rows):
            v.check_close(float(r['total_gain']),gain.get(f'f{i}',0),'saved booster gain')
            v.check_close(float(r['split_count']),weight.get(f'f{i}',0),'saved booster split')
        models.append(dict(fold=fold,boosting_rounds=model.num_boosted_rounds(),encoded_features=model.num_features()))
    cases=v.read_csv(run/'fixed_extreme_scenarios.csv');ds=sorted(float(r['paired_difference']) for r in primary.values())
    for r in cases:
        d=float(primary[r['scenario_id']]['paired_difference']);tags=[]
        if d<=ds[4]:tags.append('bottom5_M5_minus_M3_including_boundary_ties')
        if d>=ds[-5]:tags.append('top5_M5_minus_M3_including_boundary_ties')
        assert r['selection_tags']==';'.join(tags)
    tree=ast.parse((v.EXPERIMENT/'core.py').read_text())
    fits=[n for n in ast.walk(tree) if isinstance(n,ast.Call) and isinstance(n.func,ast.Attribute) and n.func.attr=='fit']
    assert len(fits)==1 and ast.unparse(fits[0].func)=='pipeline.fit'
    rf_calls=sorted({n.func.attr for n in ast.walk(tree) if isinstance(n,ast.Call) and isinstance(n.func,ast.Attribute) and isinstance(n.func.value,ast.Name) and n.func.value.id=='rf'})
    assert set(rf_calls)<= {'predictor_frame','scenario_metrics','summarize_scenarios','unique_mapping','validate_family_partition'}
    command=['.venv/bin/python','-B','scripts/evaluate_xgboost_v1.py']
    refused=subprocess.run(command,cwd=ROOT,capture_output=True,text=True)
    assert refused.returncode==2
    after={p:v.digest(ROOT/p) for p in c['frozen_sources_sha256']}
    assert after==c['frozen_sources_sha256']
    result=dict(status='PASS',mismatch_count=0,scenario_groups_checked=len(groups),matrix_cells_checked=15,
      saved_M5_boosters=models,actual_D038_model_loads=0,actual_D038_predictions=0,
      real_fit_call_sites=1,real_fits_per_run=5,rf_helper_calls=rf_calls,guard_exit_code=refused.returncode,
      frozen_sources_unchanged=len(after),case_selection=dict(top5_boundary=ds[-5],bottom5_boundary=ds[4],
      top_members=sum('top5_' in r['selection_tags'] for r in cases),bottom_members=sum('bottom5_' in r['selection_tags'] for r in cases),
      union=len(cases)),notes=['Saved outer-fold XGB models inspected without predict/fit.',
      'Frozen source helpers imported without evaluator entrypoint execution.'])
    with args.output.open('x') as f:json.dump(result,f,indent=2)
    print(json.dumps(result,indent=2))
if __name__=='__main__':main()
