# D-028 Random Forest Experimental Protocol v1

Status: **frozen before real RF execution**. Freeze ID:
`phase4-random-forest-protocol-v1`. This document and
`results/main_benchmark/random_forest_protocol_v1.json` govern the
executable protocol. No real RF training, OOF prediction, or RF metric
has been produced by D-028.

## Scientific roles and inputs

The **primary** configuration is `rf_severity_context_v1`: the twelve
D-020 fields below plus D-022 `severity_numeric`. It asks whether a
nonlinear learned model using frozen intrinsic study-defined severity
and objective/contextual facts can prioritize findings. This choice
was made for matched-input methodology, without reference to observed
baseline performance.

The **secondary controlled ablation** is `rf_context_only_v1`:
the identical twelve fields without any severity-derived predictor.
It cannot replace the primary based on observed performance.
`resource_role` is included nominally in both; its impurity
importance is not causal security importance. `check_id` is never a
predictor and no check-ID ablation belongs to v1.

The exact ordered categorical predictor list is:

1. `environment`
2. `asset_criticality`
3. `data_sensitivity`
4. `internet_exposure`
5. `reachability`
6. `privilege_impact`
7. `resource_role`
8. `public_access`
9. `wildcard_action`
10. `wildcard_resource`
11. `encryption_missing`
12. `logging_missing`

The primary predictor list appends `severity_numeric` as field 13.
Its allowed numeric values are 1=LOW, 2=MEDIUM, 3=HIGH,
4=CRITICAL. It is looked up exclusively through frozen D-022
`severity_mapping_v1.csv`, with `check_id` acting only as a lookup
key before construction of X. `severity_class`, `policy_basis`,
`scanner_severity_raw`, identifiers, display order, source metadata,
human labels, derived targets, baseline outputs, and ML outputs are
excluded from X.

## Frozen preprocessing

All twelve D-020 fields are categorical state variables in RF v1,
including `privilege_impact`. They are one-hot encoded with
`OneHotEncoder(categories=<explicit arrays below>, drop=None,
handle_unknown="error", sparse_output=False, dtype=float)`.
The ordered arrays are:

| Field | Ordered categories |
|---|---|
| `environment` | `dev, prod` |
| `asset_criticality` | `low, high` |
| `data_sensitivity` | `low, high` |
| `internet_exposure` | `yes, no, unknown, not_applicable` |
| `reachability` | `internal, internet, unknown, not_applicable` |
| `privilege_impact` | `0, 1, 2, 3, unknown, not_applicable` |
| `resource_role` | `identity, primary_data, logging, network, compute, other` |
| `public_access` | `yes, no, unknown, not_applicable` |
| `wildcard_action` | `yes, no, unknown, not_applicable` |
| `wildcard_resource` | `yes, no, unknown, not_applicable` |
| `encryption_missing` | `yes, no, unknown, not_applicable` |
| `logging_missing` | `yes, no, unknown, not_applicable` |

These arrays derive from frozen `context_schema.yaml`; they do not
depend on observed category frequency in any fold. Literal
`unknown`, literal `not_applicable`, and `no` remain distinct.
Blank or out-of-domain inputs fail. The `ColumnTransformer` encodes
the twelve categorical fields in the listed order, passes through
numeric severity only for primary, and sets `remainder="drop"`.
It is fitted separately on each outer-train partition inside a
`Pipeline`; no target/frequency encoding or normalization is used.
Preprocessing version: `rf-onehot-fixed-domain-v1`.

## Target, folds, model

The only regression label is frozen D-019 `priority_target_norm`,
equal to `(N-human_rank)/(N-1)` when N>1 (defensive N=1: 1.0).
`human_rank` is the authoritative annotation and is not a predictor;
`relevance_grade` is evaluation utility, not a regression label.

Use exactly the D-021 `family_fold_manifest_v1.csv` assignment:
five GroupKFold outer partitions with `family_id` as the leakage
boundary. No split is recomputed. For each fold, fit preprocessing
and RandomForestRegressor on all findings from non-test families;
predict each test finding exactly once. Outer-test labels may be read
only after prediction for evaluation/provenance. The two configurations
use identical folds, hyperparameters, and seed, but independent
pipelines. No nested tuning or parameter search is allowed.

Frozen constructor arguments:

```python
RandomForestRegressor(
    n_estimators=300,
    criterion="squared_error",
    max_depth=6,
    min_samples_split=10,
    min_samples_leaf=5,
    max_features=1.0,
    bootstrap=True,
    random_state=20261006,
    n_jobs=1,
)
```

All unstated constructor defaults are recorded as the exact
`effective_random_forest_parameters` dictionary in the versioned
JSON and checked against the frozen scikit-learn runtime. They are
not additional tuned parameters.

## OOF scores and metrics

`RandomForestRegressor.predict()` yields raw continuous
`predicted_priority_score`: larger means higher predicted
remediation priority. No clipping, rounding, scenario normalization,
test-label rescaling, or artificial integer rank precedes metrics.
Equal raw scores remain tied; identifiers/order/noise cannot break
metric ties.

The future OOF score CSV has exactly one row per frozen finding.
It records scenario/finding/family/fold identity, frozen human rank,
relevance and target as **evaluation/provenance fields after score
generation**, both separate raw score columns, fixed configuration
IDs, fold/benchmark/feature/target/severity/evaluator/protocol hashes,
preprocessing version and seed. It does not store a fake predicted
rank. The evaluator must validate 300 unique findings, 40 scenarios,
10 families, five folds and exactly 300 OOF scores per configuration.

The accepted D-023/D-026 metric semantics apply separately to primary
and ablation: NDCG@3 is primary; NDCG@5 and Spearman priority
correlation are secondary. NDCG gain is `2^relevance_grade-1`,
discount is `1/log2(position+1)`, and tied predicted-score groups
use expected DCG even across the cutoff. NDCG@3 requires scenario
size >=3; NDCG@5 requires >=5. Spearman compares score with
`-human_rank`, averages tie ranks and is NA for a constant
predictor. First compute each scenario metric, then take the
unweighted macro mean over eligible/defined scenarios. Fold means
are diagnostics only, not the overall estimator. No configuration
selection occurs after metric calculation.

## Execution and provenance boundary

`scripts/evaluate_random_forest_v1.py` requires explicit
`--run-real`. Without the flag it exits nonzero before loading
benchmark rows or creating output. Before real training, it verifies
the frozen protocol/checksum, evaluator hash, source hashes and
runtime versions, then refuses execution if **any** of four target
outputs exists. It repeats the output-existence check immediately
before writing and opens output files exclusively; there is no
`--force`.

Future real outputs, reserved for a separately authorized task:

- `results/main_ml/random_forest_v1_oof_scores.csv`
- `results/main_ml/random_forest_v1_scenario_metrics.csv`
- `results/main_ml/random_forest_v1_summary.json`
- `results/main_ml/random_forest_v1.sha256`

The summary records runtime/package versions, population, exact
parameters, primary/ablation identity, provenance, scenario-macro
results and fold diagnostics. D-028B synthetic tests use toy data
only. Real RF execution and baseline reruns are outside D-028B.
No feature-importance, SHAP, or permutation-importance experiment
is part of this primary protocol.
