# M5 experimental extension — frozen before first real M5 OOF

Authority: user research addendum; D-028 predictor/target/fold/metrics and D-031 family dependence mechanics reused unchanged. `experiment_config.json` is authoritative for this new extension. Existing D-033 comparison families are not edited.

## Fixed design

XGBRegressor uses squared-error regression, 300 boosting rounds, max_depth3, learning_rate0.05, min_child_weight5, no row/column sampling, L2=1/L1=0, CPU hist/max_bin256, seed20261006, one worker, fixed base_score0.5, native categorical disabled because frozen OHE is used. These are simple preselected shrinkage/regularization choices, not tuned. RF retains its own frozen depth6/leaf5/split10 configuration. Comparison is between two fixed pipelines, not an assertion of equal capacity or optimal tuning.

Use all300 frozen benchmark rows and same5 held-out-family folds. Fit OHE only on outer-train rows with fixed domains, numeric severity passthrough; no imputation/scaling/feature selection, IDs/check_id/labels excluded from X. y is frozen priority_target_norm; no eval_set/early stopping/CV search. Holdout labels read for evaluation/provenance only after prediction. No full-data fit or in-sample scientific result.

NDCG@3 primary: scenario size>=3, expected40scenarios/10families; NDCG@5 secondary: size>=5, expected20/7. Spearman compares raw score to -human_rank; constant score undefined, never0. Preserve score ties/expected DCG and raw scores. Equal scenario weights, not mean of fold means.

## New paired statistics

Only M5−accepted M3. Three metrics are one NEW Holm family of3 at alpha0.05; secondary remain exploratory. Enumerate all 2^K cluster signs; one sign per family, two-sided absolute statistic and 1e-12 comparison tolerance. Statistic is unweighted mean over paired eligible scenarios. Bootstrap10000, seed20261007 reset per metric, full-family draws with duplication, linear2.5/97.5quantiles; intervals descriptive only. Family-level exchangeability/sign-symmetry is assumed, not randomized treatment. No per-family/rule significance testing or additional M5-vs-M1 inference.

Paired eligibility is intersection of defined metrics; expected NDCG populations must match. If M5 constant score makes Spearman missing, report the paired intersection and do not compare different-population means as if identical. No effect or p-value drives config/test choice. Earlier M1–M4 results already visible; not fully preregistered original study. The new family does not supply joint error control across the whole historical thesis sequence.

## Diagnostics fixed before outcomes

All ten families; all context/check_id/severity groups, with denominators and sparse suppression (scenario>=3/families>=2; finding>=5/scenarios>=3/families>=2). Finding residual uses tie-aware expected rank minus human_rank, not cross-model raw score calibration. Fixed five largest improvements/degradations in primary paired deltas, retain all exact boundary ties. Training-only total_gain/weight for all47 encoded fields in all5 fits, aggregate to13logical predictors. No causal feature importance, SHAP, PDP or model optimization.

## Execution and reproducibility

Default script refuses without --run-real or explicit --preflight. Existing output directory blocks before fit. Freeze source/config/scripts/tests hashes before first real run. Two real runs in separate directories use identical config/order/seed. Store train/test IDs, model native files/configs, preprocessing names, scores, scenario/fold/family results, statistics, git/runtime/provenance. Verify saved artifacts independently and compare both runs at1e-12. Partial results preserved; no silent overwrite/cleanup/retry. A new implementation defect may be corrected only in new task-created scripts, with failures retained and no post-result tuning.
