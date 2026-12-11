# D-034 — Phase-7 Error and Robustness Analysis Protocol v1

Status: **ACCEPTED/FROZEN AT PROTOCOL LEVEL; REAL PHASE-7 ANALYSIS NOT RUN**.
Protocol ID: `phase7-error-analysis-v1`. The frozen source inventory,
method identities, schemas, and SHA-256 provenance are in
`results/main_benchmark/phase7_error_analysis_protocol_v1.json`.
The real evaluator is `scripts/analyze_phase7_errors_v1.py`; D-035 alone
may authorize its `--run-real` mode.

## Role and fixed identities

All outputs are **descriptive, diagnostic, or robustness only**. Phase 6
and D-033 remain authoritative. No new confirmatory hypothesis, p-value,
inferential CI, method selection, model refit, weight search, label edit,
or rerun is authorized. Accepted D-032 inference may be referenced as
frozen provenance, not recalculated or extended.

| Method | Frozen identity | Role |
| --- | --- | --- |
| M1 `severity_only` | D-024 study-defined severity-only | comparator |
| M2 `contextual_rule` | D-027 `variant=primary` | deterministic comparator |
| M3 `rf_primary` | D-030 `rf_severity_context_v1` | primary RF |
| M4 `rf_context_only` | D-030 `rf_context_only_v1` | controlled ablation |

D-027 `sensitivity_a`/`sensitivity_b` remain secondary robustness
diagnostics. M4 and sensitivity variants never replace M3/M2.

The **scenario** is the primary diagnostic unit, **family** is the
dependence/heterogeneity unit, and **finding** is trace/error-localization
only. The 300 findings are not 300 independent experimental units.
Technical channels, `check_id`, `resource_role`, and business context
are post-hoc descriptive groups, not new experimental treatments.

## Scores, ties, and ranking diagnostics

Use frozen raw method scores, higher meaning higher predicted priority.
Do not round, rescale, or break ties with IDs, display order, physical
row order, check, scenario, or family. For finding `i`, let `G_i` count
strictly higher scores and `M_i` count equal scores including itself:

```text
expected_predicted_rank_i = 1 + G_i + (M_i - 1)/2
rank_displacement_i = expected_predicted_rank_i - human_rank_i
```

Positive displacement means under-prioritized relative to human rank;
negative means over-prioritized. For `k=1,3`, expected top-k inclusion
is `0` if `G_i>=k`, `1` if `G_i+M_i<=k`, otherwise
`(k-G_i)/M_i`. A group crossing the cutoff remains an expected
fraction, not a new hard top-k ranking. Scenario top-1 recovery is the
rank-1 finding's expected inclusion at k=1. Scenario top-3 coverage is
the mean k=3 expected inclusion for human ranks 1–3; it is NA for N<3.

For each within-scenario pair, orient A as the better human rank.
Predicted score A>B is `CONCORDANT`; A<B is `INVERSION`; equality is
`PREDICTED_TIE`. Count all N(N−1)/2 pairs and divide each count by that
denominator for its rate. A predicted tie is neither half-concordant
nor half-inverted. There is no pairwise significance test.

## Scenario, family, and grouped outputs

One scenario row records ID, family, fold, size, context profile and
business values. For each M1–M4 it records frozen NDCG@3/NDCG@5/
Spearman (including NA), pair counts/rates, top-1 expected recovery,
and top-3 expected coverage. D-032 accepted NDCG@3 paired differences
for CORE-01/02/03 and ABLATION-01/02 are copied by scenario identity,
not recalculated as new inference. It also records M1/M2 order-change
class, M3/M4 relation changes, case tags, and D-018 weak-cutoff flag.
Exact allowlist columns are `SCENARIO_COLUMNS` in the frozen evaluator.

Scenario-size strata are fixed without outcome inspection:
`small=3..4`, `medium=5..9`, `large>=10`. For every group report
scenario, family and finding counts, method mean/median NDCG@3 and
descriptive CORE-01/02/03 mean differences only when non-sparse.

Each family row records frozen fold, scenario/finding counts,
mean/median scenario NDCG@3 for all four methods, accepted D-032
NDCG@3 family paired summaries/W-T-L for the five fixed comparisons,
and min/max scenario NDCG@3 for each method as spread descriptors.
No family-specific p-value; family means never replace frozen
scenario-macro aggregation. Exact columns are `FAMILY_COLUMNS`.

Mandatory business slices are `environment={dev,prod}`,
`asset_criticality={low,high}`, `data_sensitivity={low,high}`, and
the eight frozen `context_profile_id` profiles. No additional
multidimensional cross-products. Every slice reports counts and a
sparse flag. Numeric scenario performance summaries require
`scenario_count>=3 AND family_count>=2`. Otherwise retain the group
and counts, leave performance summary fields absent/NA.

Finding-level technical, rule and resource groups require
`finding_count>=5 AND scenario_count>=3 AND family_count>=2`
before grouped rank-displacement summaries. Otherwise retain counts,
set `sparse_group=true`, and do not infer a trend. `check_id` has
mandatory label **POST-HOC RULE DIAGNOSTIC; NOT UNSEEN-RULE
GENERALIZATION**. `resource_role` is nominal, not ordinal or causal.
Channels may overlap and are not independent causes.

## D-025 reconstruction and ordering changes

Join D-022 `severity_numeric` by frozen `check_id` solely for D-025
reconstruction. Use D-025 input domains and formula exactly:

```text
S = severity_numeric/4
direct_public = 1 if internet_exposure=yes OR public_access=yes else 0
internet_path = 1 if reachability=internet AND direct_public=0 else 0
privilege_level = privilege_impact/3 for 0..3, otherwise 0
iam_strength = max(privilege_level, wildcard_action_yes, wildcard_resource_yes)
encryption_gap = encryption_missing_yes
logging_gap = logging_missing_yes
T = max(direct_public, 0.5*internet_path, iam_strength, encryption_gap, logging_gap)
E = (environment=prod); A = (asset_criticality=high); D = (data_sensitivity=high)
M_exposure = direct_public*(E+A+D)/3
M_reachability = 0.5*internet_path*(E+A+D)/3
M_privilege = iam_strength*(E+A)/2
M_encryption = encryption_gap*D
M_logging = logging_gap*(E+A)/2
M = max(M_exposure,M_reachability,M_privilege,M_encryption,M_logging)
contextual_score = 0.45*S + 0.30*T + 0.25*M
```

`unknown`, `not_applicable`, and `no` remain distinct source states.
Only established positive predicates contribute positive evidence;
no safety bonus or uncertainty penalty. Unexpected domains fail.
The reconstructed primary score MUST match frozen D-027 primary
within absolute `1e-12` for **all 300 findings**, with zero mismatches,
before any real diagnostic output is written. Record **all** tied
positive maximum contributors for T and M; never force one channel.
No weight search or alternate formula.

For M1 versus M2, compare all pairwise score relations. Unchanged
relations give `ORDER_IDENTICAL`; changed relations with fewer
strict inversions under M2 give `ORDER_CHANGED_HELPFUL`; more give
`ORDER_CHANGED_HARMFUL`; equal strict inversion count gives
`ORDER_CHANGED_MIXED_OR_EQUAL`. Count inversions added/removed.
These labels are factual descriptors, not causal judgments.

For M3 versus M4, preserve both frozen OOF scores; at finding level
record `score_primary-score_context_only`, expected ranks and
displacements. At scenario level count changed pair relations and
ties created/removed; `ordering_identical` means every pair relation
is identical even if score magnitudes differ. Report frozen M3−M4
NDCG@3 difference, never promote the ablation.

## Descriptive sensitivity and case review

D-018 freeze metadata defines 13 reviewed rank-3/rank-4 boundary
scenarios: four semantic distinctions and **nine** weak/forced
tie-breaks. The main set is all 40 scenarios. A separate descriptive
cutoff sensitivity excludes only those nine IDs, yielding 31
scenarios. Show 40 first, 31 second; for each show four method
scenario-macro NDCG@3 values and five descriptive A−B macro
differences. No new permutation, bootstrap, Holm or change to D-033.

D-027 contextual `sensitivity_a` and `sensitivity_b` may be
reported as secondary diagnostics: per-scenario NDCG@3 difference
from primary, ordering-changed/unchanged counts, and tie prevalence.
No variant is selected from outcomes.

Manual case selection is fixed before Terraform/rationale inspection:

- `CASE-A`: all scenarios with M3 NDCG@3 at or below its fifth-smallest value.
- `CASE-B`: all scenarios with accepted CORE-03 NDCG@3 A−B at or below its fifth-smallest value.
- `CASE-C`: all scenarios with accepted CORE-03 NDCG@3 A−B at or above its fifth-largest value.

Include **all exact boundary ties**. Preserve all membership tags.
Deduplicate only physical scenario rows; sort `scenario_id` for
presentation after membership selection. The D-034A 12-scenario
union is a diagnostic expectation, not a hard-coded output count.
Do not replace cases after reading evidence. Automated case rows may
include frozen annotation rationale, packet source reference, features,
four scores, expected ranks/top-3 inclusion, channels and taxonomy;
they contain no manually authored causal conclusion and never edit
ground truth.

The automatic **multi-label structural taxonomy** is:
`exposure_reachability` when direct public or internet path is 1;
`iam_privilege` when IAM strength is positive;
`protection_control` when encryption or logging gap is 1;
`business_context_interaction` only in M2-vs-M1 examination when
`M>0` and a pair relation involving that finding changes;
`tie_feature_resolution` when any method ties findings with distinct
human ranks, or identical complete frozen predictor signature
(D-022 numeric severity plus 12 RF contextual/business fields,
excluding IDs/check ID) has different human positions within a
scenario. If none applies use `unclassified`. Multiple labels
coexist; none asserts a unique root cause.

## Reproducibility, fail-closed guard, and exclusions

The evaluator's only real path requires explicit `--run-real`. It
first rejects any existing future output, verifies protocol/checksum
and every frozen source hash, validates all 300/40/10 joins and score
identities, computes outputs in memory, checks reconstruction, then
checks outputs/hashes again before writing with exclusive creation.
It never imports or invokes Phase-6 evaluators and never fits a model.
The six D-035 output paths are `OUTPUTS` in the evaluator and are
listed exactly in the protocol JSON. D-034B creates none of them.

Phase-7 v1 excludes RF refits; impurity/permutation importance, SHAP,
partial dependence, ICE, surrogate/feature-selection models; and
MAE/MSE/RMSE/R². It implements no t/Wilcoxon/Mann-Whitney test,
permutation hypothesis test, bootstrap CI, Holm/FDR, new p-value or
inferential interval. The study target is relative within-scenario
prioritization. Descriptive slices cannot establish causal effects
or unseen-rule generalization and cannot redesign frozen Phase 6.

## D-034D corrective pre-execution schema amendment

The D-034C independent audit found `resource_role` twice in the frozen
finding CSV header: once explicitly and once through `TECHNICAL_FIELDS`.
No real Phase-7 analysis had run. D-034D removed the redundant explicit
header entry before D-035; `resource_role` remains in `TECHNICAL_FIELDS`
and appears exactly once in the corrected finding schema. All four CSV
output schemas now require unique column names. Analytical definitions,
source inputs, method identities, output paths, and real-run guards are
unchanged. The corrected protocol JSON and checksum are authoritative;
the original D-034B hashes remain historical and superseded. D-034C
must be repeated against these corrected hashes before D-035 may run.
