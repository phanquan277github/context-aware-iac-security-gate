# Phase-4 Formal Cross-Method Comparison Protocol v1 — D-031

Status: **Accepted/frozen at protocol level**. Protocol ID:
`phase4-cross-method-comparison-v1`. Real analysis has not run in D-031B.

## Provenance and scope

Aggregate D-024, D-027, and D-029 results were visible before these
statistical-test mechanics were frozen. This is **pre-specified experimental
components with post-result family-aware formal paired analysis**, not a
fully preregistered pre-result confirmatory statistical plan. Before RF
execution, the research questions, human ground truth, relevance mapping,
NDCG@3 primary metric, family folds, baseline definitions, primary RF
identity, RF hyperparameters, and OOF procedure had already been frozen.

All metric values for this protocol come from accepted machine-readable
scenario-metric CSVs. No baseline/model rerun or metric recomputation is
allowed for formal calculations; independent metric recomputation may only
serve QA. D-030 noted a final-decimal textual Spearman discrepancy, which
is another reason to use the frozen CSV values.

The fixed methods are:

| Method ID | Source selector | Role |
|---|---|---|
| `severity_only` | D-024 severity scenario CSV | study-defined severity-only |
| `contextual_rule` | D-027 contextual scenario CSV, `variant=primary` | frozen deterministic contextual rule |
| `rf_primary` | D-030 RF scenario CSV, `configuration_id=rf_severity_context_v1` | frozen primary RF |
| `rf_context_only` | D-030 RF scenario CSV, `configuration_id=rf_context_only_v1` | secondary controlled ablation |

D-027 `sensitivity_a` and `sensitivity_b` never enter a comparison.

## Comparison families

The **core NDCG@3 inferential family** contains exactly three tests:

| ID | Method A | Method B | Research role |
|---|---|---|---|
| `CORE-01` | `contextual_rule` | `severity_only` | RQ2 context value |
| `CORE-02` | `rf_primary` | `contextual_rule` | RQ3 learned vs fixed context |
| `CORE-03` | `rf_primary` | `severity_only` | end-to-end learned severity+context vs severity |

They form one declared family. None is chosen as a sole winner after seeing
results. Raw two-sided family-cluster permutation p-values receive Holm
step-down adjustment across exactly these three tests, with reference
`alpha=0.05`. Report both raw and adjusted p-values. Even an adjusted
value below 0.05 means only *family-aware statistical evidence under the
frozen analysis assumptions*, not universal superiority.

The **secondary exploratory family** contains exactly 12 tests: NDCG@5
and Spearman for each `CORE-01`, `CORE-02`, and `CORE-03` method pair, plus
NDCG@3, NDCG@5, and Spearman for each of:

- `ABLATION-01`: `rf_context_only` versus `severity_only`;
- `ABLATION-02`: `rf_primary` versus `rf_context_only`.

Their raw two-sided p-values receive a separate Holm adjustment across
exactly these 12 tests. All remain exploratory and cannot replace the
core results or the frozen primary RF identity. No other pair/metric may
enter either family without a new research decision.

## Paired effect, permutation, and descriptive diagnostics

For each scenario with both method metrics defined,
`d_i = value_A - value_B`. Positive means A performs better. The effect
and permutation statistic is the **unweighted scenario-macro mean**
`Delta_macro = sum(d_i)/N`. Family sizes are not equalized; family is the
dependence/exchangeability cluster, not the aggregation weight. Report
the median paired scenario difference, eligible scenario and represented
family counts, family mean/median differences, and scenario win/tie/loss.

For every one of the `2^K` family-level sign assignments, apply the same
sign to all eligible scenario differences in a family, then compute the
scenario-macro mean. Never flip individual scenarios independently.
The two-sided raw p-value is the count satisfying
`abs(permuted_statistic) >= abs(observed_statistic) - 1e-12`, divided by
`2^K`. Enumerate all assignments, including the identity; no Monte
Carlo permutation. The `1e-12` comparison tolerance is fixed and does
not round or threshold the statistic. This enumeration is exact
**conditional on family-level label exchangeability/sign symmetry**;
these methods were not randomized treatments, so it is not a
design-based exact randomization test. No one-sided test is authorized.

Win/tie/loss is descriptive only: `d_i > 1e-12` is win for A,
`d_i < -1e-12` is loss, otherwise tie. Report win proportion both
including ties (`wins/N`) and excluding ties
(`wins/(wins+losses)`, undefined if the denominator is zero). These
thresholds do not alter metric values, effects, permutation statistics,
or bootstrap values. No family-specific significance tests are run.

The descriptive 95% percentile interval uses a family-cluster bootstrap:
NumPy `default_rng(20261007)`, exactly 10,000 replicates, sampling K
represented families with replacement. Each draw includes **all**
eligible scenario differences for each sampled family, repeated when a
family is selected more than once. Compute the scenario-macro mean on
that multiset. Use NumPy's linear 2.5th and 97.5th quantiles. Reinitialize
the fixed RNG for each comparison in frozen comparison order. This
interval is descriptive uncertainty only, never a substitute for the
permutation test. Only 10 source families exist, limiting bootstrap
coverage reliability.

Holm adjustment is applied independently within each frozen family:
sort raw p-values ascending (comparison ID breaks exact ties), multiply
by remaining family size, take cumulative maxima, cap at 1. The alpha
reference is 0.05. There is no p-value-driven choice of test or family.

## Eligibility and missingness

Use pairwise-defined scenarios only. NDCG@3 requires at least three
findings and is expected to yield 40 scenarios / 10 families for all
core tests. NDCG@5 requires at least five findings and is expected to
yield 20 paired scenarios / 7 families. Spearman involving
`severity_only` is expected to yield 24 / 7 because a constant
severity predictor makes Spearman undefined; `rf_primary` versus
`contextual_rule` and `rf_primary` versus `rf_context_only` yield 40 / 10.
The evaluator must verify actual frozen-source alignment and these
coverages. Undefined values remain blank/NA, never zero or imputed.
NDCG@5's seven-family inference has limited resolution and remains
secondary/exploratory. All methods use their saved accepted tie-aware
NDCG values; this protocol does not redefine metrics.

## Interpretation limits and safeguards

- `CORE-01` addresses deterministic context versus severity, not ML.
- `CORE-02` addresses learned versus fixed contextual prioritization,
  without isolating every input-representation difference.
- `CORE-03` addresses the complete learned severity+context system
  versus severity, not context as a sole causal factor.
- `ABLATION-01` characterizes learned context without an explicit
  severity channel; `ABLATION-02` characterizes severity's incremental
  contribution within the frozen RF architecture.

No comparison proves universal real-world superiority, unseen-rule
generalization, causal business-risk prediction, or native Checkov
severity superiority. Controlled business context, AI-assisted
researcher-adjudicated ground truth, the D-018 rank-3/rank-4 relevance
cutoff, unequal family sizes, and post-result statistical-plan timing
remain limitations.

The core and secondary memberships, two-sided family swap, scenario
macro effect, pairwise missingness, tolerance, bootstrap parameters,
and interpretation language are immutable after real analysis. No
result-based scenario exclusion, baseline/model rerun, metric change,
post-hoc test addition/removal, RF ablation promotion, or contextual
sensitivity promotion is permitted.

## Execution and outputs

`scripts/compare_phase4_methods_v1.py` must be invoked with explicit
`--run-real` in a separate future task. Without that flag it exits
nonzero before reading real metrics. It checks frozen source hashes,
method selectors, scenario/family/fold/size alignment, finite defined
metrics, exact coverage, and absence of all four output files before
writing exclusively. It never imports/trains a model or calls a
baseline/RF evaluator. The four reserved outputs are:

- `results/main_analysis/cross_method_comparison_v1_paired.csv`:
  protocol/comparison/role/method/metric identity, scenario/family/fold/
  size, both source values, difference, eligibility, exclusion reason,
  and win/tie/loss;
- `results/main_analysis/cross_method_comparison_v1_family.csv`:
  protocol/comparison/role/metric/family, eligible count, mean/median
  difference, wins/ties/losses;
- `results/main_analysis/cross_method_comparison_v1_summary.json`:
  frozen hashes and identities, coverage, effect, raw and Holm p-values,
  exact assignment count, bootstrap CI/parameters, assumptions,
  limitations, runtime and provenance;
- `results/main_analysis/cross_method_comparison_v1.sha256`:
  checksum record for the three preceding files.

No D-031B task may create these real result outputs.
