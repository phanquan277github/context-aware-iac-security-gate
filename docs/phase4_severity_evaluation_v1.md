# Phase-4 Severity Baseline Evaluation Protocol v1

## Status

Frozen by D-023 before observing severity-baseline performance.

## Baseline

The evaluated method is the D-022:

`study-defined severity-only baseline`

The score for every finding is exactly:

`severity_numeric`

from:

`results/main_benchmark/severity_mapping_v1.csv`

No training or fitting is performed.

## Ground Truth Used for Evaluation

Evaluation uses frozen post-annotation ground truth only after the
baseline scores have been defined.

For NDCG:

`relevance_grade`

with the D-019 mapping:

- human rank 1 -> relevance 3
- human rank 2 -> relevance 2
- human rank 3 -> relevance 1
- human rank 4+ -> relevance 0

For Spearman correlation:

`human_rank`

is used as the canonical total ordering, with lower rank representing
higher remediation priority.

## Primary Metric

Primary metric:

`NDCG@3`

All 40 Phase-4 scenarios contain at least three findings and are
eligible.

NDCG@3 is primary because the research problem emphasizes top-priority
remediation and because all scenarios can be compared under the same
cutoff.

## Secondary Metrics

Secondary metrics:

- `NDCG@5`
- Spearman priority correlation

A scenario is eligible for NDCG@5 only when it contains at least five
findings.

No padding or synthetic findings are allowed.

The D-019 benchmark contains 20 NDCG@5-eligible scenarios.

## Severity Score Ties

Severity-only prediction naturally produces many equal scores.

These ties MUST remain genuine ties.

The evaluator SHALL NOT use any of the following to break a severity
tie:

- finding display order;
- finding ID;
- Checkov rule ID;
- resource name;
- deployment context;
- family ID;
- human rank;
- relevance grade;
- normalized training target;
- Random Forest prediction.

For NDCG, the frozen evaluator calculates the expected DCG over all
possible permutations within each equal-score tie group.

This makes the metric independent of arbitrary CSV row ordering.

## Spearman and Ties

Predicted severity scores use average ranks for equal values.

If all predicted scores inside a scenario are identical, standard
Spearman correlation is undefined.

Such a scenario SHALL be stored as NA for Spearman.

Undefined Spearman values SHALL NOT be silently converted to zero.

The number of defined and undefined scenarios must be reported.

Spearman macro-average is calculated over defined scenarios only and
its coverage must always be reported beside the value.

## Aggregation

Metrics are first calculated independently for each contextual
scenario.

Overall NDCG@3 is:

the unweighted arithmetic mean of the 40 scenario-level NDCG@3 values.

Overall NDCG@5 is:

the unweighted arithmetic mean over NDCG@5-eligible scenarios only.

Every eligible scenario therefore receives one equal weight.

D-021 outer-fold means may be reported as diagnostics, but overall
performance SHALL NOT be computed as the unweighted mean of fold
means, because the folds contain unequal numbers of scenarios.

## D-021 Fold Relationship

The severity baseline requires no training.

Nevertheless, every scenario remains associated with its frozen D-021
outer evaluation fold.

This preserves the same evaluation-partition structure used by later
methods.

Every scenario contributes exactly once to out-of-fold reporting.

## Statistical Comparison

D-023 does not execute or freeze a claim that one method is superior.

Paired statistical comparison is performed only after corresponding
scenario-level results exist for the methods being compared.

No metric or aggregation rule may be changed after seeing which rule
improves a method's reported performance.

## Frozen Implementation

Evaluator:

`scripts/evaluate_severity_baseline_v1.py`

Synthetic semantic tests:

`scripts/test_evaluate_severity_baseline_v1.py`

D-023 freezes the evaluation semantics and implementation before the
first real Phase-4 severity-baseline result is generated.

## D-023 Scope Boundary

D-023 does not:

- execute the real severity baseline;
- inspect baseline performance;
- modify the D-022 severity mapping;
- modify ground truth;
- modify derived targets;
- modify benchmark data;
- modify family/fold assignment;
- train or evaluate Random Forest.
