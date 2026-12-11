# Phase-4 Validation Split V1

Status: FROZEN BY D-021

## Source benchmark

`results/main_benchmark/benchmark_v1.csv`

SHA-256:

`17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`

Population:

- 300 findings
- 40 contextual scenarios
- 10 independent families

## Primary evaluation strategy

The primary evaluation strategy is 5-fold GroupKFold using:

`family_id`

as the grouping key.

No finding-level random split is permitted.

No permanent holdout is created because the benchmark contains
only 10 independent families. A fixed 20% holdout would contain
approximately two families and would make the final result highly
dependent on a very small test set.

## Fold semantics

For each outer evaluation fold:

- all findings and scenarios from a family remain together;
- test families are absent from training;
- Random Forest may train only on non-test families;
- the severity baseline and deterministic contextual baseline are
  evaluated on the same test scenarios;
- the outer test fold must not be used to choose features,
  hyperparameters, baseline weights or methodology.

Across the complete five-fold run, every family appears in a test
partition exactly once.

The resulting predictions therefore form complete out-of-fold
coverage for the frozen benchmark.

## Assignment policy

Fold assignment is generated without using:

- human_rank
- relevance_grade
- priority_target_norm
- baseline scores
- model predictions
- final evaluation metrics

GroupKFold is executed without shuffling.

Random seed is therefore not applicable to this frozen split.

## Frozen manifest

`results/main_benchmark/family_fold_manifest_v1.csv`

SHA-256:

`b426135b519add4ec80b339cab77ce191c5506d39e7932b043b9dddaf1b9788a`

Split freeze ID:

`phase4-family-groupkfold-v1`

## Future model tuning

D-021 does not authorize hyperparameter tuning.

Any later tuning must either:

1. use a model configuration frozen before outer-fold evaluation; or
2. occur only inside the training families of each outer fold using
   another leakage-safe grouped procedure.

The outer evaluation families must never influence model or
methodology selection.

## Experiment status

No severity baseline, contextual baseline or Machine Learning model
was executed while defining this split.
