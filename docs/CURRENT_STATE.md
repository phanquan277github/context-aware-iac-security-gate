# Current Project State

Cập nhật: 2026-10-09

Đây là checkpoint implementation hiện tại. Methodology có thẩm quyền nằm trong `docs/THESIS_CONTEXT.md`; các quyết định đã chấp thuận nằm trong `docs/DECISIONS.md`.

## Giai đoạn nghiên cứu hiện tại

Phase 3 — Context & Feature Engineering và Phase 4 — Ground Truth & Benchmark Construction đã hoàn thành. Phase 5 — Baseline Experiments, Phase 6 — Random Forest ML, và Phase 7 — Evaluation & Research Analysis đã hoàn thành và chấp nhận qua D-036. `FEATURE_SPEC_VERSION = v1.0` cùng các nguồn nghiên cứu frozen vẫn khóa. Project Execution Phase hiện tại là PHASE 8 — PROTOTYPE + THESIS + DEFENSE. Deployment model D-038 đã train một lần và accepted/frozen. Prototype Security Gate CLI D-039 đã implemented và accepted/frozen sau D-039C-R3 PASS WITH WARNINGS; chín artifact engineering được khóa. D-040 official demo chưa chạy và chưa có actual D-038 operational prediction. D-040A demo fixture đã được chấp nhận/khóa ở D-040B-F sau independent provider-readiness review; official output parent vẫn vắng mặt. Checkpoint kế tiếp là D-040C AUTHORIZATION REVIEW; demo execution cần quyết định riêng.

## Main feature dataset đã chấp nhận

- Artifact canonical: `results/main_context_features/features_v1.csv`.
- SHA-256: `67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164`.
- SHA-256 của source/input đã lọc: `a2b2ad2dd00d38fc7250523df53f26a76037191a58ea7560195d536242eaa60b`.
- 369 unique findings, 10 research-scope rules, 81 candidates, 9 resource types, 9 contextual features.
- 3.321 feature cells: 1.031 applicable, 2.290 `not_applicable`, 216 `unknown`.
- Semantic-evidence acceptance độc lập: 369 `AUTOMATED_VERIFIED`, 662 `MANUAL_VERIFIED`, 0 `INSUFFICIENT_EVIDENCE`, 0 `SEMANTIC_CONFLICT`, 0 `EXTRACTION_FAILURE`.
- General validator và Evidence v1 validator trên artifact đã persist đều PASS với 0 lỗi, 0 cảnh báo; schema validator PASS; full regression suite 180/180 PASS.
- Validation record: `results/main_context_features/feature_validation_report.md`.

Feature semantics và applicability tiếp tục do D-007–D-012 cùng schema, feature definitions, Evidence v1 `d009-v1`, IAM Action taxonomy `d008-v1` và resource-role taxonomy `d010-v1` quy định. Evidence từ Terraform tĩnh/scanner được duyệt không khẳng định trạng thái runtime đã triển khai.

## Pilot checkpoint đã chấp nhận

Saved pilot 20 findings vẫn là Evidence v1 `d009-v1` tại `results/context_feature_pilot/finding_context_features_pilot.csv`, SHA-256 `7c88f02ad28648e8ff434ebc5cfe59f35be67781cbca8d53225076e332278cc8`. Closeout này không sửa pilot.

## Ranh giới giai đoạn tiếp theo

Phase 4 đã freeze ground truth, benchmark, family folds và study-defined severity mapping; Phase 5 đã chấp nhận hai deterministic baselines D-024/D-027. D-030 đã chấp nhận RF OOF; D-033 vẫn là thẩm quyền suy luận thống kê. D-034D re-freeze Phase-7 protocol, D-034C-R1 PASS, D-035 chạy đúng một lần, và D-036 chấp nhận kết quả mô tả sau researcher review. Không có phương pháp nào được phép chạy lại hoặc chỉnh theo kết quả. Historical raw Checkov JSON archive và independent upstream license verification vẫn là các giới hạn provenance được ghi trong `docs/dataset_source_provenance.md`.

---

## Phase-4 Benchmark Construction Checkpoint — D-013–D-016

Status: READY TO BEGIN BLIND HUMAN ANNOTATION; ANNOTATION NOT STARTED

- D-014 official scope: `dataset/main/manifests/phase4_tier3_scope_v1.csv`, SHA-256 `76a1397a39a62edb3aa060674a4a81952e62da65372bc4afb34c06d7bed1bb5d`; 40 selected artifacts, 300 frozen findings, 10 exact upstream-task families. All selected findings remain in the frozen Phase-3 feature dataset.
- D-015 controlled assignment: `dataset/main/context/phase4_scenario_context_v1.csv`, SHA-256 `e6cbc4b847b82a6eba09b06deab7375bb8a63ae215029c8354465fdadb7ce95a`; 40 contextual scenarios, unique IDs `P4V1-S001` through `P4V1-S040`, profiles `CTX01`–`CTX08` each used by five artifacts. Every family has distinct profiles for its selected artifacts.
- Allocation contract/version: `d015-v1`; deterministic method/version: `phase4-context-allocation-v1`; literal seed: `D015-PHASE4-CONTEXT-V1`. Implementation record: `docs/phase4_context_assignment_v1.md`. The assignment is controlled experimental metadata, not a claim about the upstream artifacts' actual business state.
- D-016 blind annotation protocol: `docs/annotation_protocol_v1.md`, version `annotation-v1.0`, frozen. Blind input packet đã materialize và validate tại `results/main_annotation/annotation_packet_v1.csv`: 300 unique findings, 40 final contextual scenarios, bảo toàn toàn bộ selected findings và D-015 context đã validate.
- Packet version: `annotation-packet-v1`; presentation order: `annotation-order-v1`, SHA-256 từ literal seed `D016-ANNOTATION-ORDER-V1`, scenario ID và finding ID. Packet SHA-256: `3894be3e5817cef31da5cb7034048f9070dd4cd7c093b4249c8afcf6359d77b8`. Hai TEMP builds và official artifact byte-identical; packet/scope/context/schema validators PASS; full regression suite 237/237 PASS. Allowlist không chứa severity, feature vector, generator identity, rank/relevance hoặc baseline/ML output.
- Annotation recording artifact đã tạo và validate: `results/main_annotation/annotation_v1.csv`, SHA-256 `29e41366bc1686f053a4b77b5f963f0b59b0659ff17c877283ec617c82d5dd42`; 300 records join chính xác với packet, 40 contextual scenarios vẫn frozen. Cả năm trường `human_rank`, `rationale`, `confidence`, `annotator_id`, `annotation_timestamp` đều trống; `rubric_version = annotation-v1.0`.
- Validator hỗ trợ `empty` và `completed`; official empty template PASS, hai TEMP builds và official artifact byte-identical. Full regression suite 272/272 PASS. Hướng dẫn vận hành: `docs/annotation_workflow_v1.md`.
- Human annotation is READY TO START but has NOT started. No human rank has been assigned, no relevance has been derived, and no baseline/ML/evaluation or experimental split has been started by this checkpoint.

Next action: BEGIN BLIND HUMAN ANNOTATION scenario by scenario theo D-016 và `docs/annotation_workflow_v1.md`. Việc xếp hạng do con người thực hiện; task implementation hiện tại chỉ tạo recording template trống. Phase 4 chưa hoàn thành.


---

## Phase-4 Ground-Truth Provenance Checkpoint — D-017

Status: HUMAN RANKING COMPLETE; AI-ASSISTED RESEARCHER ADJUDICATION
RECORDED; FINAL GLOBAL QA PENDING

Accepted:

- Phase-4 annotation contains 300 ranked findings across 40
  scenarios;
- final label source remains researcher-approved `human_rank`;
- ground truth is described as AI-assisted and
  researcher-adjudicated;
- initial ranking used the D-016 blind packet;
- downstream baseline/ML/evaluation outputs were not used to create
  the initial ranking;
- six difficult scenarios underwent explicit post-annotation
  cross-review:
  - P4V1-S002
  - P4V1-S009
  - P4V1-S014
  - P4V1-S019
  - P4V1-S032
  - P4V1-S038
- post-annotation review is classified as adjudication, not as a
  second independent blind annotation pass;
- adjudication v2 changed 99 rank cells;
- three subsequent rationale consistency corrections changed zero
  human ranks;
- completed annotation validation passes with 0 errors.

Historical pre-adjudication artifact:

`results/main_annotation/annotation_v1.before_adjudication_v2_20261005_223816.csv`

Current methodological terminology:

`AI-assisted, researcher-adjudicated ground truth`

Still not completed:

- final global annotation QA;
- explicit annotation freeze;
- derived relevance generation;
- benchmark ground-truth artifact/version;
- final benchmark checksum/freeze record;
- deterministic baseline evaluation;
- ML training/evaluation;
- final statistical analysis.

Next approved task:

Perform final global QA over all 40 scenarios without using
severity-baseline outputs, contextual-baseline outputs, ML
predictions, relevance labels, split/fold assignments or final
evaluation metrics.

Do NOT derive relevance or run baseline/ML evaluation before the
global-QA checkpoint has been accepted.

## Phase-4 Ground-Truth Freeze Checkpoint — D-018

Status: FINAL GLOBAL QA ACCEPTED; ANNOTATION V1 FROZEN

Authoritative annotation:

`results/main_annotation/annotation_v1.csv`

SHA-256:

`ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d`

Population:

- 300 findings;
- 300 unique finding IDs;
- 40 contextual scenarios;
- complete ranks `1..N`;
- completed-state validator PASS with 0 errors.

Final QA disposition:

- rank-sensitive rationale conflicts: 0;
- duplicated rationale groups: 0;
- rank-3/rank-4 cutoff cases manually reviewed: 13;
- semantic boundary distinctions retained: 4;
- weak/required tie-break boundaries retained: 9;
- additional rank changes required: 0.

Ground-truth terminology remains:

`AI-assisted, researcher-adjudicated ground truth`

The annotation is now frozen.

Do NOT edit `annotation_v1.csv` without an explicit versioned
re-opening decision.

The fixed NDCG relevance mapping remains:

`rank 1 -> 3, rank 2 -> 2, rank 3 -> 1, rank 4+ -> 0`

The next approved task is post-freeze deterministic target derivation.

Before ML training, the numeric training-target transformation from
`human_rank` must also be explicitly frozen.

Do NOT run baseline or ML evaluation as part of D-018.

## Phase-4 Derived-Target Checkpoint — D-019

Status: DERIVED TARGET SPECIFICATION FROZEN; TARGET ARTIFACT GENERATED

Source ground truth:

`results/main_annotation/annotation_v1.csv`

Source freeze:

`phase4-annotation-freeze-v1`

Source SHA-256:

`ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d`

Derived target artifact:

`results/main_annotation/phase4_derived_targets_v1.csv`

Derived SHA-256:

`74204c64b2cf4fbda2c130d6afa5ae76248cc6740b075c1ba51f658374c9fbde`

Rows:

`300`

Scenarios:

`40`

NDCG@3-eligible scenarios:

`40`

NDCG@5-eligible scenarios:

`20`

Frozen derived-label definitions:

`relevance_grade`:
rank 1 -> 3, rank 2 -> 2, rank 3 -> 1, rank 4+ -> 0.

`priority_target_norm`:
`(N - human_rank) / (N - 1)` for N > 1.

The frozen `annotation_v1.csv` was not modified.

No baseline or ML evaluation was run.

The next task is to assemble and validate the final prioritization
benchmark by joining frozen labels with the already approved finding,
context and feature records, then verify family-level leakage
constraints before any baseline/model evaluation.


## Phase-4 Benchmark Freeze Checkpoint — D-020

Status: RESEARCH BENCHMARK ASSEMBLED AND FROZEN; FAMILY-BASED
VALIDATION/SPLIT STRATEGY PENDING

Frozen benchmark:

`results/main_benchmark/benchmark_v1.csv`

SHA-256:

`17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`

Population:

- 300 findings;
- 40 contextual scenarios;
- 10 families;
- 300 unique finding IDs.

Join contract:

- targets -> contextual features:
  `finding_id`, one-to-one for the 300 benchmark findings;
- targets -> Phase-4 context:
  `scenario_id`, many-to-one;
- targets -> research-scope metadata:
  `finding_id`, one-to-one.

Important namespace rule:

The feature artifact's original `scenario_id` is preserved as
`source_scenario_id`.

The benchmark `scenario_id` is the contextual Phase-4
`P4V1-Sxxx` identifier.

Family grouping is complete for all 300 rows.

Core ML candidate features are frozen at the raw benchmark
level, but no categorical/numerical encoding has been applied.

`scanner_severity_raw` is baseline-only metadata.

`check_id` is metadata/analysis-only and is excluded from the
core model feature set.

No split, baseline evaluation or ML experiment has been run.

Next approved task:

Freeze the validation/split strategy using `family_id` and
produce a deterministic family/fold manifest before any
baseline or Random Forest evaluation.


## Phase-4 Validation/Split Checkpoint — D-021

Status: FAMILY-BASED VALIDATION STRATEGY FROZEN; EXPERIMENTS NOT YET RUN

Source benchmark:

`results/main_benchmark/benchmark_v1.csv`

Benchmark SHA-256:

`17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`

Validation strategy:

`5-fold GroupKFold`

Grouping key:

`family_id`

Population:

- 300 findings;
- 40 contextual scenarios;
- 10 families;
- 5 outer evaluation folds.

Frozen family-fold manifest:

`results/main_benchmark/family_fold_manifest_v1.csv`

Manifest SHA-256:

`b426135b519add4ec80b339cab77ce191c5506d39e7932b043b9dddaf1b9788a`

Leakage rule:

`train_family_ids ∩ test_family_ids = ∅`

Every family appears in an outer test fold exactly once.

No permanent holdout is used.

No baseline evaluation or Random Forest training/evaluation has been
run.

The next methodology task is to resolve and freeze the severity-only
baseline mapping before any baseline comparison. This is required
because benchmark v1 currently contains no populated
`scanner_severity_raw` values.

## Phase-4 Severity-Baseline Freeze Checkpoint — D-022

Status: STUDY-DEFINED SEVERITY MAPPING FROZEN; BASELINE NOT YET EVALUATED

Authoritative severity mapping:

`results/main_benchmark/severity_mapping_v1.csv`

SHA-256:

`6d765ab79b58c11ea1d65eef85f3429d74fef5f7a2ebcec3ff3fcaca160e4b9f`

Specification:

`docs/phase4_severity_baseline_v1.md`

Coverage:

- 10 benchmark Checkov rules;
- 10/10 mapped;
- HIGH: 4;
- MEDIUM: 6;
- LOW: 0;
- CRITICAL: 0.

Important terminology:

`study-defined severity-only baseline`

The mapping is not native Checkov scanner severity because raw scanner
severity is absent for all 300 benchmark findings.

Baseline score:

`severity_numeric`

Equal-severity findings retain equal scores.

No context, human-label, target or model-based tie-break is allowed.

Frozen source artifacts remain unchanged.

No severity baseline evaluation has been run.

No contextual baseline evaluation has been run.

No Random Forest training/evaluation has been run.

Next approved task:

Freeze and implement the severity-baseline evaluation procedure over
the D-021 family-based outer folds, including tie-aware NDCG handling,
before executing/reporting baseline results.

## Phase-4 Severity-Evaluation Protocol Checkpoint — D-023

Status: SEVERITY BASELINE EVALUATION PROTOCOL FROZEN; REAL EVALUATION NOT YET RUN

Frozen specification:

`docs/phase4_severity_evaluation_v1.md`

Specification SHA-256:

`8c84e6cd0aab705deffb585221627e9a71623a8151f57486d063e73e40e6926a`

Frozen evaluator:

`scripts/evaluate_severity_baseline_v1.py`

Evaluator SHA-256:

`27577a413833c679f92c8592bc28b75c9debedd90d939150aac540d0822a5b9f`

Primary metric:

`NDCG@3`

Secondary metrics:

- `NDCG@5`
- Spearman priority correlation

Tie policy:

- equal severity scores remain tied;
- no deterministic identifier/context/label tie-break;
- NDCG uses expected DCG for tied prediction groups;
- constant-score Spearman is NA, not zero.

Aggregation:

unweighted macro mean over eligible scenarios.

D-021 folds remain the outer reporting partitions.

No real baseline result has been generated.

No contextual baseline has been evaluated.

No Random Forest training/evaluation has been run.

Next approved task:

Execute the frozen D-023 evaluator once against benchmark v1 to
generate the D-024 severity-baseline result artifact, then validate
the result without changing D-022 or D-023 definitions.


## Phase-4 Severity-Baseline Result Acceptance Checkpoint — D-024

Status: SEVERITY-ONLY BASELINE EXECUTED AND ACCEPTED;
CONTEXTUAL BASELINE AND ML NOT YET RUN

- Researcher reviewed and accepted the first real execution of the
  frozen D-023 evaluator (`python -B scripts/evaluate_severity_baseline_v1.py`,
  exit code `0`). The accepted method is the `study-defined
  severity-only baseline`, not native scanner severity.
- Scores: `results/main_baselines/severity_baseline_v1_scores.csv`,
  SHA-256 `46accf0cba87af9b352c00d03581ba38659ddb2c6b27128b18523e91432cb2f1`.
  Score is exclusively the frozen `severity_numeric`; equal severity
  remains tied without context/label/target/fold/identifier/ML tie-break.
- Scenario metrics:
  `results/main_baselines/severity_baseline_v1_scenario_metrics.csv`,
  SHA-256 `939f9bf79741ea4b65ff954e2ea925c7ad2a76a62df52f84591c6208b33d5db7`.
  Summary: `results/main_baselines/severity_baseline_v1_summary.json`,
  SHA-256 `bfe825b903cb0531679f04735f3abd98a4fc548b865f508b52213f80d4139586`.
  Output checksum record SHA-256:
  `45e031adb8e707121b3a04ff4538c2a061bdea473ac6de3dd2805b632aadd955`.
- Accepted scenario-macro metrics: NDCG@3
  `0.6868145556231458` (40/40); NDCG@5
  `0.7119061638257226` (20/40); Spearman priority
  `0.5987812719294657` (24/40 defined, 16/40 NA).
  NDCG uses frozen tie-aware expected DCG; constant-score Spearman is
  NA rather than zero. Fold means are diagnostic only.
- D-018 rank-3/rank-4 relevance-cutoff limitation still applies when
  interpreting NDCG. D-022 severity mapping must not be adjusted to
  improve or weaken observed performance. Frozen D-018–D-023 inputs and
  all four D-024 result artifacts retained their accepted checksums.
- Acceptance metadata:
  `results/main_baselines/severity_baseline_v1_acceptance.json`,
  SHA-256 `1c1571c4f107ed08f01b3417620c2b95f2235d56fedce14ef955fd8a7af0eb00`;
  checksum record:
  `results/main_baselines/severity_baseline_v1_acceptance.sha256`.

Next methodology task: define and freeze the deterministic
context-aware baseline independently of the observed D-024 result and
human labels before executing it. No contextual baseline or ML
training/evaluation has run at this checkpoint; Random Forest is not
next.

## D-025B — Contextual-baseline policy freeze

Status: CONTEXTUAL BASELINE POLICY FROZEN; REAL CONTEXTUAL
BASELINE EVALUATION NOT RUN; ML NOT RUN.

- Specification: `docs/phase4_contextual_baseline_v1.md`, SHA-256
  `b78bb2fc8e4f28a3ab51c398c5f2d4b165b41355880b73aa5ce3060c3a0ca050`.
- Versioned policy: `results/main_benchmark/contextual_baseline_policy_v1.json`,
  SHA-256 `b604f4d7dd2293b99adf4a903aec0f21968b54ded8ac03f074eea8757d137091`.
- Checksum record: `results/main_benchmark/contextual_baseline_policy_v1.sha256`.
- Primary formula: `0.45*S + 0.30*T + 0.25*M`; two secondary
  robustness variants were frozen alongside it. Severity input remains
  the frozen D-022 **study-defined severity**, not native Checkov
  severity. No labels, targets, D-024 performance, or ML results set
  the policy.
- Synthetic-only validation passed; no score or evaluation artifact
  for the real contextual benchmark was created.

Next task: freeze the contextual-baseline execution/evaluation
protocol against D-025 and existing evaluation semantics, then run
it only in a separately authorized task. Do not start ML.

## D-026 — Contextual evaluation protocol freeze

Status: CONTEXTUAL EVALUATION PROTOCOL FROZEN; REAL CONTEXTUAL
BASELINE NOT RUN; ML NOT RUN.

- Evaluator: `scripts/evaluate_contextual_baseline_v1.py`, SHA-256
  `504440690ee310db6d3ae5fc8cb686671d1ce24a57d928fc0639263076789d93`.
- Specification: `docs/phase4_contextual_evaluation_v1.md`, SHA-256
  `05e8e14eab18c8cc1b9fb36aec41491ae15ec308fe9072255418a5177ea64371`.
- Versioned protocol: `results/main_benchmark/contextual_evaluation_protocol_v1.json`,
  SHA-256 `c95f85896af7123865394dd85ad6c4a9b7d409dd1d4aff3faa5bfd745b162f95`;
  checksum record: `contextual_evaluation_protocol_v1.sha256`.
- D-025 primary score remains `0.45*S + 0.30*T + 0.25*M`; two
  pre-frozen variants are secondary robustness checks only. D-023
  tie-aware metric semantics and D-021 family-fold reporting remain
  unchanged.
- 28 synthetic-only evaluator tests PASS. No real contextual score,
  scenario-metric, summary, or checksum result was generated.

Next single task: D-027 real contextual-baseline execution and
post-run QA under the frozen D-025/D-026 protocol. Do not train ML.

## Phase-4 Contextual-Baseline Result Checkpoint — D-027

Status: CONTEXTUAL BASELINE EXECUTED AND ACCEPTED;
DETERMINISTIC BASELINE STAGE COMPLETE;
RANDOM FOREST EXPERIMENT NOT YET STARTED.

- The frozen D-026 evaluator ran exactly once, exit code `0`, and
  post-run QA PASS. The researcher reviewed and accepted its factual
  result. It was not rerun during acceptance.
- Accepted primary scenario-macro metrics: NDCG@3
  `0.5674927576748485` (40/40), NDCG@5 `0.6276728003899732`
  (20/40), Spearman priority correlation `-0.21578478505322668`
  (40/40 defined). D-025 primary formula remains frozen. Sensitivity
  A/B variants remain diagnostics only; folds are diagnostics only.
- Score artifact: `results/main_baselines/contextual_baseline_v1_scores.csv`,
  SHA-256 `e56bbee3d0c62a18948a515289f1b881f1e95d57731a3e916782f8f501dcd37d`.
  Scenario metrics: `results/main_baselines/contextual_baseline_v1_scenario_metrics.csv`,
  SHA-256 `9b36dee0b36173b85323a2088bc4ae7ec3d238351c5abc1e8629a84668006d5e`.
  Summary: `results/main_baselines/contextual_baseline_v1_summary.json`,
  SHA-256 `d2ea2f56179889959d19ad90b242c4013faa728664c4f3c6e2801982ceda98e0`.
  Result checksum record: `results/main_baselines/contextual_baseline_v1.sha256`,
  SHA-256 `a4bc408843237e209a88608a8112d4e6e3502a2b3728f58df3ab343f01835992`.
- Frozen-source and D-024/D-027 result integrity: PASS. Acceptance
  metadata: `results/main_baselines/contextual_baseline_v1_acceptance.json`,
  SHA-256 `c37c6ad6edec02ebaa6ef0d21cb608b119b4d56fdc288cdc05a1ea3a2817ab51`,
  with `contextual_baseline_v1_acceptance.sha256`.
- No ML training or evaluation has started. Phase 4 remains open.

Next approved task: D-028 — define and freeze the Random Forest
experimental protocol **before** any ML training/evaluation. It must
specify the model input feature set, target, preprocessing,
fold-local fitting, family-based outer validation, hyperparameter
policy, random seed, out-of-fold prediction semantics, anti-leakage
constraints, and evaluation metrics. D-028 is not implemented here.

## Phase-6 Random Forest Protocol Freeze Checkpoint — D-028B

Status: RANDOM FOREST EXPERIMENTAL PROTOCOL FROZEN;
REAL ML TRAINING/EVALUATION NOT YET RUN.

- Primary: `rf_severity_context_v1`, twelve D-020 contextual fields
  plus frozen D-022 study-defined `severity_numeric`. Controlled
  secondary ablation: `rf_context_only_v1`, identical inputs except
  no severity channel. `check_id` is lookup-only; `resource_role`
  remains nominal one-hot in both.
- The only RF training target is `priority_target_norm`. Exact D-021
  family folds, train-only preprocessing/model fitting, one
  out-of-family OOF prediction per finding/configuration, fixed model
  parameters and seed `20261006` are frozen. No model tuning or
  result-based primary/ablation selection is permitted.
- Specification: `docs/phase4_random_forest_protocol_v1.md`,
  SHA-256 `cfb5c2ef1aba6704d432be21b8b95632168cd26f7dd7536ca5c36b614512f1bb`.
  Evaluator: `scripts/evaluate_random_forest_v1.py`, SHA-256
  `d5b3aec5bab0e4dd8a3470f9e24e996b7f055d2f2b6928483ba8ecfc0d9588c4`.
  Synthetic tests: `scripts/test_evaluate_random_forest_v1.py`,
  SHA-256 `5ca3cbd2e55bdc9cec91a910eec8e4c87ec753f3a97713a978d81d30f5f04bf4`.
  Versioned protocol: `results/main_benchmark/random_forest_protocol_v1.json`,
  SHA-256 `b2c040ed47c61b5edf75cddb65abbbfb2ab718094dfb9dbc21a9f162093c0707`,
  with `random_forest_protocol_v1.sha256`.
- D-028B synthetic-only tests passed. No real RF result file, OOF
  prediction, RF metric, or feature-importance experiment exists.
  Earlier D-027 text that said “Phase 4 remains open” records its
  historical checkpoint; the latest research status is Phase 4 and
  Phase 5 complete, Phase 6 started at protocol-freeze level.

Next task: independent read-only pre-run audit of frozen D-028
specification, evaluator, tests, protocol/checksums, source hashes,
run/output guards and anti-leakage contract. A real RF run requires
its own later authorization.

## Phase-6 Random Forest OOF Acceptance Checkpoint — D-030

Status: PHASE 6 RANDOM FOREST OOF EXECUTION ACCEPTED AND FROZEN;
FORMAL CROSS-METHOD COMPARISON PENDING.

- The frozen D-028 evaluator executed exactly once in D-029, exit
  code `0`. Researcher review and post-run QA PASS; D-030 did not rerun
  RF or either baseline. Primary remains `rf_severity_context_v1`;
  secondary controlled ablation remains `rf_context_only_v1`.
- Accepted primary scenario-macro values: NDCG@3
  `0.726061026196233` (40/40), NDCG@5 `0.6737746053377667`
  (20/40), Spearman `0.5479347835356129` (40/40 defined).
- Accepted context-only ablation values: NDCG@3
  `0.7568859420745636` (40/40), NDCG@5 `0.7052402127279682`
  (20/40), Spearman `0.5811435909397475` (40/40 defined).
  The ablation's numerically higher aggregates do not alter primary
  identity or authorize post-hoc model changes. Fold results remain
  diagnostic only.
- Frozen OOF scores:
  `results/main_ml/random_forest_v1_oof_scores.csv`, SHA-256
  `cf858d6c44a391805da7fbbd47f8ab1fb37c0d64daa9cf7c3bdf5608db69226c`.
  Scenario metrics:
  `results/main_ml/random_forest_v1_scenario_metrics.csv`, SHA-256
  `38c1b9a6596c5f58cae7444356190a88f2a085a1d4fd0abc7b4be2f3d0b8ff24`.
  Summary:
  `results/main_ml/random_forest_v1_summary.json`, SHA-256
  `622a6cc3ea025960a7edd70c6f236b43d21c3b43a0142b335fd9ae8414e44e6c`.
  Result checksum:
  `results/main_ml/random_forest_v1.sha256`, SHA-256
  `463c06e55b6487e3eec949c90f3ca70d422c18a95714b7182f71c42bfdeb02dd`.
- QA: 300 unique OOF findings, 40 scenarios, 10 families, five
  frozen outer folds, no family leakage, finite scores, 80
  scenario-metric rows, and zero independent metric/summary/fold/
  row-order mismatches. Frozen-source and D-024/D-027 artifact
  integrity PASS.
- Acceptance record:
  `results/main_ml/random_forest_v1_acceptance.json`, SHA-256
  `00b8fafba330d67105302fd6c19fe0585e980bd7a32289b6cb571d6dfa8b73da`,
  with `random_forest_v1_acceptance.sha256`. The approved D-029
  primary Spearman representation differs from frozen summary JSON
  only at the last decimal (`1e-16`); neither result artifact changed.

Next approved task: D-031 formal comparison of the study-defined
severity-only baseline, deterministic contextual baseline, primary
RF, and context-only controlled ablation. D-030 makes no final
cross-method performance or statistical-significance claim.

## Phase-6 Cross-Method Statistical Protocol Freeze — D-031B

Status: **CROSS-METHOD STATISTICAL PROTOCOL FROZEN; REAL D-031 ANALYSIS
NOT YET RUN.**

- D-031 fixes three core NDCG@3 comparisons in one Holm family and
  twelve secondary exploratory tests in a separate Holm family.
  Primary RF remains `rf_severity_context_v1`; `rf_context_only_v1`
  remains a controlled ablation; only the D-027 contextual `primary`
  variant enters comparisons.
- The frozen paired analysis uses accepted machine-readable scenario
  metrics, scenario-macro `A-B` effects, complete two-sided family-level
  label swaps, pairwise-defined missingness, descriptive whole-family
  bootstrap, and immutable alpha/tolerance/seed settings. Formal
  statistical mechanics were frozen after aggregate result visibility;
  this provenance limitation remains explicit.
- Specification: `docs/phase4_cross_method_comparison_v1.md`.
  Evaluator: `scripts/compare_phase4_methods_v1.py`; synthetic tests:
  `scripts/test_compare_phase4_methods_v1.py`; protocol/checksum:
  `results/main_benchmark/cross_method_comparison_protocol_v1.json`
  and `.sha256`. SHA-256 in that order:
  `b84d62a287e69f88ad77a7a0af172de129b2f0bf02d2ad7ea9e6986de04630e1`,
  `965f31c82bb5c48f7d1c03a7703804b10ba58db010ad2d6e502e1e8dc7e292fa`,
  `aaf2b4a877e9e0eeb22ad881173ba9de79a4751beb592b6c4d2bb26727a77e3d`,
  `829233035788e157008d40606de6a27bfa5902c2e8356bfe8151407d8a7af69f`,
  `355ffa3fc9e288099e3f141cae51769d5800ec83afe898d27b8f081c0093c106`.
- The evaluator requires `--run-real`; D-031B created no paired,
  family, summary, or checksum result under `results/main_analysis/`.
  No baseline or RF was rerun; no real p-value, effect or CI was
  calculated.

Next task: independent **read-only pre-run audit** of D-031 specification,
evaluator, synthetic tests, frozen source hashes, pairwise coverage,
family-cluster inference implementation and output guards. Real D-031
comparison requires a separate later execution task.

## Phase-6 Cross-Method Statistical Result Acceptance — D-033

Status: **SEVERITY BASELINE COMPLETE; CONTEXTUAL BASELINE COMPLETE;
RF OOF EXPERIMENT COMPLETE; FORMAL CROSS-METHOD COMPARISON COMPLETE
AND ACCEPTED. PHASE 6 EMPIRICAL EVALUATION COMPLETE.**

- Researcher review accepted the one-time D-032 execution and post-run
  QA. D-033 did not rerun the analysis, either baseline, or RF. Frozen
  D-031 protocol and upstream annotation, targets, benchmark, fold,
  mapping, and method artifacts retain their accepted hashes.
- Core NDCG@3, each on 40 scenarios/10 families: CORE-01
  `contextual_rule - severity_only` Delta_macro
  `-0.11932179794829716`, Holm p `0.17578125` (RQ2 improvement
  hypothesis not supported); CORE-02 `rf_primary - contextual_rule`
  Delta_macro `0.15856826852138456`, Holm p `0.24609375`
  (descriptive improvement, inferentially inconclusive); CORE-03
  `rf_primary - severity_only` Delta_macro `0.03924647057308738`,
  Holm p `0.57421875` (no statistically supported end-to-end
  improvement). None of the three core comparisons has sufficient
  Holm-adjusted evidence at `alpha=0.05`.
- All 12 secondary comparisons remain exploratory; none has an
  adjusted p below `0.05`. Context-only RF remains an ablation, not
  the primary. Bootstrap CIs are descriptive and do not replace the
  family-aware Holm-adjusted test. The analysis has pre-specified
  experimental components but post-result family-aware formal paired
  statistical mechanics.
- Accepted D-032 artifacts: paired CSV
  `results/main_analysis/cross_method_comparison_v1_paired.csv`
  (`98dd0fb2d280e40349f3f7876f88fd26abb726ab1e39c99dbf3b147b490c54f8`);
  family CSV `results/main_analysis/cross_method_comparison_v1_family.csv`
  (`6e55e5c275a8cf14ec6290ef076e4a4c9e474a659af96afdf52465e95b12c9bd`);
  summary `results/main_analysis/cross_method_comparison_v1_summary.json`
  (`5f29744bb5cca6b9dc998650deb061ae5757affedb1d9bf2ec9177f10022178f`);
  checksum `results/main_analysis/cross_method_comparison_v1.sha256`
  (`1823d7f8da56dab0601db8da9ef18699b65d37ae10375207f967a1aa7c1c332f`).
  Acceptance metadata: `results/main_analysis/cross_method_comparison_v1_acceptance.json`
  and `.sha256`.
- Limits remain: ten unequal source families, seven-family secondary
  subsets, family exchangeability assumption, controlled business
  context, adjudicated ground truth, D-018 relevance cutoff, repeated
  rule semantics, and study-defined rather than native scanner severity.
  No method rerun or baseline/model redesign based on observed results
  is authorized.

Next approved work: **Phase 7 robustness, error analysis, and thesis
interpretation** under the frozen methodology. Do not silently create
new confirmatory experiments or change the accepted method identities.

## Phase-7 Error/Robustness Protocol Freeze — D-034

Status: **PHASE 7 ERROR/ROBUSTNESS ANALYSIS PROTOCOL FROZEN;
REAL PHASE-7 ANALYSIS NOT YET RUN.**

- Phase 6 remains complete and frozen through D-033. D-034 authorizes
  descriptive diagnostics only: scenario as the primary unit, family
  as the dependence/heterogeneity unit, finding as trace unit.
  M1 severity-only, M2 contextual primary, M3 RF primary and M4
  context-only RF ablation retain their fixed identities.
- Genuine score ties remain tied. Expected rank, expected top-1/top-3
  inclusion, pairwise order states, sparse thresholds, context and
  technical slices, deterministic multi-label taxonomy, three fixed
  manual case-selection groups, and D-018 nine-scenario cutoff
  sensitivity are frozen in the D-034 specification.
- D-025 S/T/M reconstruction is diagnostic only; the frozen primary
  contextual score must match all 300 saved scores within 1e-12.
  No RF refit, Phase-6 rerun, new p-value/CI, regression calibration
  metric, method redesign or confirmatory hypothesis is authorized.
- Specification `docs/phase7_error_analysis_v1.md`; evaluator
  `scripts/analyze_phase7_errors_v1.py`; synthetic tests
  `scripts/test_analyze_phase7_errors_v1.py`. Protocol JSON
  `results/main_benchmark/phase7_error_analysis_protocol_v1.json`
  and checksum `phase7_error_analysis_protocol_v1.sha256` freeze
  source hashes, semantics, output schemas and the explicit
  `--run-real` guard. SHA-256 in that order:
  `efbe54978417679cb5bd081d74686e04f07aa2a98661497f46f9048731b1e1e1`,
  `826faaf77bd8ab34cf117cdb79ffaa331377a394f816395f873ae62a498c633f`,
  `9c428f0b38eb3ac3b2c361ebdf3806cadb1a82b0b18b603349dbef29bfb4f9a6`,
  `e5efd9fb2b59ecd4d35b1cd39d25071c611e70e4bbe3e9a46373843d4edd3ada`,
  `2eeb9fb109e8f56d5d21e3e33dd531459050c161db5349ce59020aa327864611`.
  Six `phase7_*_v1` real outputs are reserved for D-035 and do
  not exist at D-034 freeze.

Next task: **D-034C independent read-only pre-run audit** of D-034
specification, evaluator, synthetic tests, hashes, joins, diagnostic
semantics and output guards. A real Phase-7 run requires separate
authorization after that audit.

## Phase-7 Finding-Schema Correction and Re-Freeze — D-034D

Status: **CORRECTED PHASE-7 PROTOCOL FROZEN; REAL PHASE-7 ANALYSIS NOT RUN;
D-034C RE-AUDIT REQUIRED.**

- D-034B froze the original protocol. D-034C blocked D-035 after finding
  duplicate `resource_role` in the finding CSV header. No real Phase-7
  output existed. D-034D removed only the redundant explicit header;
  every output CSV schema now has unique names, and all analytical
  semantics and upstream frozen sources remain unchanged.
- Active D-034D SHA-256, in specification/evaluator/tests/protocol JSON/
  checksum order: `8ae7096a67ff4fc0e7e588563e93eb3d2921a36681ae2e9196f395ef0464c714`,
  `c4a9dc182417cc7944d3754b1a2140b6607fb468e89d373c9d68498806fbb8a2`,
  `3b6fab2b05b636d6e944b11d1b1758b3bd41119de6bb2174d886dc314cfd9393`,
  `84041f6969d2a5de72dc969088f8550e7ff72f0e43ec2223681f24b6a4566243`,
  `d6149d294f38a8ca234beb1f4f6cb31dfc6b6878001c3fb023534447594e120e`.
  D-034B hashes above remain historical/superseded, with provenance
  recorded in the corrected protocol JSON.
- Synthetic suite: 24 tests PASS, including the new header regression;
  the no-flag run guard still rejects execution. All six D-035 real
  output paths remain absent.

Next task: **repeat D-034C independent read-only pre-run audit** against
the active D-034D hashes. D-035 remains unauthorized until that audit
passes; no Phase-7 real analysis or new inference is authorized here.

## PROJECT EXECUTION PHASE 7 — EVALUATION & RESEARCH ANALYSIS: D-036 Accepted Checkpoint

Status: **PHASE 7 EMPIRICAL EVALUATION, FORMAL COMPARISON, ROBUSTNESS
AND ERROR ANALYSIS COMPLETED AND ACCEPTED.**

- Phase 5 Baseline Experiments: **COMPLETE**. Phase 6 Random Forest ML:
  **COMPLETE**. Phase 7 Evaluation & Research Analysis: **COMPLETE**.
  D-033 remains authoritative for formal inference; D-035/D-036 add
  descriptive explanation, not new confirmatory evidence.
- D-035 executed its frozen Phase-7 evaluator exactly once, exit 0;
  researcher-reviewed post-run QA PASS. Population: 40 scenarios,
  10 families, 300 findings, 141 case-review rows, 12 selected
  scenarios. D-025 reconstruction: 300 checked, zero mismatches.
- Accepted six D-035 artifacts, path then SHA-256:
  `results/main_analysis/phase7_scenario_diagnostics_v1.csv`
  `f5020833d094ea3d7cbb857bc1a36118caa34fd7c155c1309cf59197718ae16d`;
  `results/main_analysis/phase7_family_diagnostics_v1.csv`
  `874e4ba488f85585bf57aa1ff16122d6429214ad86b5b07c17098eb6f05101d6`;
  `results/main_analysis/phase7_finding_diagnostics_v1.csv`
  `f71919ea7c4e267c67b8748fc3033496ec14eabd8f3923f992eb0fbfe45097ae`;
  `results/main_analysis/phase7_case_review_v1.csv`
  `ae667f2eaa0c0de897d0a985cfc5507de8833d965c569bd9f58ac70f3acf1ad8`;
  `results/main_analysis/phase7_error_analysis_v1_summary.json`
  `b620448f10c0348e58e0cb7211cd6f4cc6143eb2480aa72f2337503bb972757c`;
  `results/main_analysis/phase7_error_analysis_v1.sha256`
  `b3e71edb4ab5d4eb7bc023626be909f1d1537f7ee54097d79038ee6b14dd721f`.
- M1/M2/M3/M4 descriptive mean scenario NDCG@3:
  `0.6868145556231456` / `0.5674927576748485` /
  `0.726061026196233` / `0.7568859420745636`. M3
  `rf_severity_context_v1` remains primary; M4
  `rf_context_only_v1` remains a controlled ablation.
  Contextual order changed in 39/40 scenarios (39 harmful under the
  frozen descriptive definition; one identical). M3/M4 ordering is
  identical in 24 scenarios and changed in 16. No observed result
  authorizes a formula, feature, model, or primary-identity change.
- The structural `tie_feature_resolution` label covers 287/300
  findings and 40/40 scenarios. Small/medium/large scenario strata
  and 40-main/31-rank-boundary sensitivity remain descriptive only.
  The thesis case set is CASE-A=5, CASE-B=6, CASE-C=5, union=12,
  with all membership tags preserved as recorded in the D-036
  acceptance JSON. No case replacement after evidence inspection.
- D-036 metadata:
  `results/main_analysis/phase7_error_analysis_v1_acceptance.json`
  SHA-256 `35bebcf8cd7302a470b26977024f09fb68a2f632ed6e9d5bae39ea7575684ccb`;
  checksum `results/main_analysis/phase7_error_analysis_v1_acceptance.sha256`
  SHA-256 `68f586a5732820a76e39c2bb0060dd7ad666eb904561f4f51e025faa09bbb41c`.
- RQ1 is answerable descriptively for the evaluated corpus/controlled
  benchmark only. RQ2's deterministic-context improvement hypothesis
  is not supported. RQ3 shows descriptive RF improvement over the
  contextual rule, with inconclusive adjusted family-aware inference;
  M3-vs-severity improvement is likewise not statistically supported.
  **PHASE 7 EXIT CRITERIA: PASS.** This does not complete the project.

Next Project Execution Phase: **PHASE 8 — PROTOTYPE + THESIS + DEFENSE**.
No baseline, RF, D-032 or D-035 rerun; no new p-value, CI, model fit,
or method redesign is authorized by this checkpoint.

## PROJECT EXECUTION PHASE 8 — PROTOTYPE + THESIS + DEFENSE: D-037B Policy Freeze

Status: **PHASE-8 PROTOTYPE ARCHITECTURE / DEPLOYMENT POLICY FROZEN;
REAL DEPLOYMENT MODEL TRAINING NOT YET RUN.**

- Phase 5 Baseline Experiments: COMPLETE. Phase 6 Random Forest ML:
  COMPLETE. Phase 7 Evaluation & Research Analysis: COMPLETE/ACCEPTED.
  D-030 OOF, D-033 inference and D-036 interpretation remain frozen.
- Policy ID `phase8-prototype-policy-v1`; active specification
  `docs/phase8_prototype_architecture_v1.md` SHA-256
  `7d6089c3331fc365cd254cb6661097cca7457f4fa3cf4d141f4c0ec8d2aee6bd`;
  protocol `results/main_benchmark/phase8_prototype_policy_v1.json`
  SHA-256 `3f6abff80f079f7b2fc425d0204ee220ea42d536e662362acdee56b284bdcd0c`;
  checksum SHA-256
  `de2929ef34520c63b6c0d1812160c1ce8fce8f646538d822eff274e687007973`.
- Guarded D-038 trainer `scripts/train_deployment_model_v1.py` SHA-256
  `ba60b78998c6ebe8eadc388c3e1a86745bfcdbe2c56734975c89de69aa563c8c`;
  synthetic suite `scripts/test_train_deployment_model_v1.py` SHA-256
  `695359e3a2c7877a4b2c3205f60458eb9d119ecd5f2f976b4d28c8005c8728ad`.
  The 23 synthetic tests PASS; no-flag invocation exits 2. The three
  future deployment package paths are absent.
- Future model ID `rf_severity_context_deployment_v1` is for operational
  prototype only. It will fit one exact D-028 primary pipeline on the
  frozen 300 rows after separate D-038 authorization; no scientific
  metric or new conclusion follows from that fit. Checkov scope,
  unsupported visibility, explicit business context, tie-aware rank,
  `PASS`/`REVIEW`/`ERROR` gate and CLI/JSON contracts are frozen.

Next approved checkpoint: independent **pre-D-038 read-only audit** of
the D-037B policy, trainer and synthetic tests. No `--run-real` call,
deployment model package, CLI prototype or demo output exists yet.

## PROJECT EXECUTION PHASE 8 — D-037D Metadata Contract Re-Freeze

Status: **ACCEPTED/FROZEN; REAL DEPLOYMENT MODEL TRAINING NOT YET RUN;
D-038 BLOCKED PENDING D-037C-R1.** D-037C found only missing explicit
deployment metadata for target, preprocessing and policy path. D-037D
amended those fields and the pre-load metadata checks; no training,
predictor, target, preprocessing, RF parameter or scientific-analysis
semantics changed. All 61 upstream frozen source references remain
byte-identical. D-037B hashes above remain historical/superseded.

Active D-037D SHA-256: specification
`2ec6a79e3039c2eb68f6e2b56f99bda223db85276cf6beaabdea7a49fd2044c0`;
trainer `ef0c4d75337ae3762ae12095ee8a5f43b899ea22d5c4b7049e430a1b0fb7133f`;
synthetic tests `f144fbb7a04edf4a7a6e234230f5c39fbcc4b3464b3dd2e8c88ffc542c0e6cea`;
policy JSON `735bff1ed574c93f9fe320ac27dd07aadbd06988c2c281346efab0b6262cdec5`;
policy checksum `6c4104aa6ad88b1f82c5ed998881d9e26180a56f4be6010d1b4201da14a4ec96`.
The 27 synthetic tests pass; all three future model-package paths are
absent. D-030 OOF, D-033 inference and D-036 Phase-7 interpretation
remain authoritative and unchanged.

Next checkpoint: independent **D-037C-R1 read-only re-audit** of the
active D-037D artifacts. Only a later, separately authorized D-038 may
run the one full-data deployment fit after that audit passes.

## PROJECT EXECUTION PHASE 8 — D-038 Deployment Package Accepted/Frozen

Status: **DEPLOYMENT MODEL TRAINED AND ACCEPTED/FROZEN; PROTOTYPE CLI
NOT YET IMPLEMENTED.** D-037C-R1 passed. D-038 ran the guarded trainer
once, exit 0, on 300 frozen benchmark findings, 40 scenarios and 10
families; no scientific metric was calculated. The model ID is
`rf_severity_context_deployment_v1`, scientific identity remains
`rf_severity_context_v1`, and its purpose is operational prototype.
It is not scientifically evaluated; D-030/D-033/D-036 authority and
conclusions are unchanged.

Frozen package SHA-256: model
`5ed8eb2bb44af178a748c1d6902917f5459a4361ba8171a5181960a06c6eb4c1`;
metadata `14b0cc27474ace77426e25aaa73daa83302a31558503a39246689e7f7219b70c`;
checksum `3bc26fb62422cea2e9b79a42dc3c3e3597f18055d92f82cc71bf534d52f6cbcb`;
active policy `735bff1ed574c93f9fe320ac27dd07aadbd06988c2c281346efab0b6262cdec5`.
These are mandatory pre-load trust anchors for D-039. Acceptance JSON
SHA-256 `1d01104da52a7874de4c8d097e97ff602cb5520eb8d40237dbe0b960bd1a7d57`;
acceptance checksum SHA-256
`aa60e012676545abd350bd11684fc27f1a46ebcd8898db4ec6a1fe8aab1dcb58`.
All 5 active D-037D and 61 upstream frozen source hashes remain valid.

Next task: **INDEPENDENT PRE-D039 PROTOTYPE/LOADER AUDIT**. Terraform
adapter, Checkov wrapper, feature adapter, Security Gate CLI and demo
have not been implemented.


## PROJECT EXECUTION PHASE 8 — D-039 Security Gate Accepted/Frozen

Status: **PROTOTYPE CLI IMPLEMENTED AND ACCEPTED/FROZEN; D-040 OFFICIAL
DEMO NOT YET EXECUTED; NO ACTUAL D-038 OPERATIONAL PREDICTION YET.**
Acceptance timestamp UTC: `2026-10-08T15:48:17.451322+00:00`. Phase 5 Baseline Experiments,
Phase 6 Random Forest ML and Phase 7 Evaluation & Research Analysis
remain COMPLETE/ACCEPTED. The project remains in Phase 8.

Acceptance metadata: `results/prototype/gate_v1/security_gate_v1_acceptance.json` (SHA-256 `25aab30b7b13b929ee8d2dfbc4507f9b7d8f684537e5b267f02a3c04d5237e4c`) and `results/prototype/gate_v1/security_gate_v1_acceptance.sha256` (SHA-256 `5e13d1ba0960f66acf8f3c40cbceb5d8fecee6600cb2fa46ddcb4e1a1030d50f`).

D-039C-R3 PASS WITH WARNINGS is the supplied independent review. Its
3,994 checks are prior audit evidence, not rerun here. Acceptance
reran 176 prototype tests and 36 frozen semantic tests, with 0 failures,
0 errors, 0 skips and exit 0. All 9 prototype, 6 D-038, 5 D-037D and
61 upstream hashes passed. The accepted nine-file hashes are listed
in D-039 of `docs/DECISIONS.md` and the acceptance JSON.

D-038 remains frozen operational model `rf_severity_context_deployment_v1`,
not scientifically evaluated. D-030 OOF/D-033/D-036 authority is unchanged.
The accepted CLI uses isolated Terraform init/validate, full Checkov
3.3.17 scan, strict parsing/provenance, frozen features and D-022
severity, exact 13 predictors, trusted model loading, raw finite
priority and tie-aware ranking, with JSON/SHA-256 output. All failed
findings remain visible on valid completed scans, including unsupported
or unscorable findings with null score. One explicit context tuple
per scan; ten-rule ML scope; conservative unsupported module handling.

PASS/0: completed trustworthy scan with zero failed findings. REVIEW/10:
completed trustworthy processing with failed findings. ERROR/20:
incomplete/unreliable processing. Score does not decide gate; no risk
bands, scientific superiority or new generalization claim.
Sequential JSON/checksum writes can leave a detectable incomplete pair;
provider-backed init may need network/cache and remains a demo preflight
requirement. No partial pair may be treated as a completed result.

**NEXT TASK: D-040 DEMO PREPARATION & PREFLIGHT DESIGN.** Freeze the
provenance-clear fixture/hash, context, tools/versions, model trust,
output paths, gate acceptance criteria and provider/cache/network
readiness. A separate reviewed execution checkpoint is required before
the first official real-model demo. No actual demo/prediction, code
patch, retraining or scientific rerun is authorized by this acceptance.
Any future accepted-source change requires a separate authorized
checkpoint, limited scope, regression tests, material independent review
and explicit new accepted hashes. Historical entries below/above remain
history and do not override this latest accepted state.

---

## Phase-8 D-040B-F — Demo fixture và execution plan accepted/frozen

Status: **D-040 fixture accepted/frozen; provider readiness independently reviewed; official D-040 demo chưa chạy.** Fixture `demo/terraform_v1/` có artifact ID `3179f875ccff2ef4ae11de12626e02b4966cf16b472a6fc6f45ff688f0358481`. Acceptance JSON `results/prototype/gate_v1/d040_demo_fixture_v1_acceptance.json` SHA-256 `88d5683e7b037146f07ba34f476367b193686ce6a3193dcd77563544e5ebbc1d`; sidecar SHA-256 `baf214c1cdb52eb3fb0a654ac2e5625c0c89b6bb499845db27196ac941e9d65e`. Candidate và readiness record cũ không đổi.

Provider `hashicorp/aws 5.100.0/linux_amd64` đã xác minh signing provenance và ZIP SHA-256 `1589a2266af699cbd5d80737a0fe02e54ec9cf2ca54e7e00ac51c7359056f274`; packed mirror/config SHA-256 được khóa trong acceptance JSON và phải đối chiếu lại trước lần chạy chính thức. D-040B-P-R1: PASS WITH WARNINGS. Context A `dev/low/low` (`CTX01`) và B `prod/high/high` (`CTX08`) đã khóa; bốn rule dự kiến vẫn **DESIGN_PLAUSIBLE — NOT YET OBSERVED**. Ngưỡng demo là ít nhất hai distinct supported scored findings cho mỗi context. Chỉ xét chạy B sau A REVIEW/10, QA PASS và đạt ngưỡng.

Thư mục output chính thức `results/prototype/gate_v1/demo_v1/` và bốn output vẫn chưa tồn tại. D-040B-F không gọi model D-038, không chạy official fixture, Checkov, Terraform init/validate trên fixture, và không tính metric nghiên cứu. Official D-040 demo vẫn **chờ authorization riêng**. Project Execution Phase: **PHASE 8 — PROTOTYPE + THESIS + DEFENSE**. **NEXT CHECKPOINT: D-040C AUTHORIZATION REVIEW.**


---

## PROJECT EXECUTION PHASE 8 — D-040D-F Demo Evidence Accepted/Frozen

Status: **D-040 operational demo evidence ACCEPTED/FROZEN** after D-040C-E controlled execution and D-040D-R1 independent `PASS WITH WARNINGS` audit. D-039 implementation and D-040B-F fixture remain accepted/frozen. Context A `dev/low/low` (`CTX01`) and B `prod/high/high` (`CTX08`) both completed with **REVIEW/10**. Each had seven failed findings: four supported/scored, three unsupported/unscored and zero unscorable. Both met the predeclared adequacy threshold. Scores differed between contexts; the four expected ranks remained `1, 2, 3, 4`.

Official outputs under `results/prototype/gate_v1/demo_v1/` remain frozen: `context_dev.json` SHA-256 `a4a3e98f21bde2592f5baeae31527f06903d7275825311a9697a9caf0e290b65`, its checksum-file SHA-256 `3956e67e9d03965ef048865d6260ca0d2c8cff4bce4ad3edfef2a2a7b5647c86`, `context_prod.json` SHA-256 `8b1a3a23cf0e964b360e3863e889270a0b6f97002b74bbfedec0e1b2574430df`, and its checksum-file SHA-256 `ad08684142d11f285a634fa5f3f60f69cbd8531eb700de4fe8758121a6f2d052`.

Fifteen selected execution logs have been archived byte-for-byte in `results/prototype/gate_v1/d040_demo_evidence_v1/`. Evidence manifest `results/prototype/gate_v1/d040_demo_evidence_v1_manifest.json` SHA-256 `8e4e0b5bc2bf4f971c0d353c1fa4fff3fad99e07ccac3bc748f10d4933f353f3`; acceptance `results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json` SHA-256 `af641dd6dc86afff6d097f4be9b3b6566200e18bb0f49527dcfd6c8b55aa0a36` (checksum-file SHA-256 `b11f35cebe5f10d82a197c6a5c595963aa5ea9d1c0a3c1a3e7f128eee25a08d0`). The original raw Checkov stdout JSON was not saved, so scanner evidence remains **LIMITED** despite output/schema/count consistency. Checkov's optional guidance lookup was blocked by network isolation; provider origin was verified independently of Terraform's local-mirror `unauthenticated` label.

No gate/model/scanner rerun or new scientific metric occurred during D-040D-F. D-030/D-033/D-036 scientific conclusions are unchanged; D-038 scores are operational only. **NEXT CHECKPOINT: PHASE 8 THESIS EVIDENCE INTEGRATION & DEFENSE PREPARATION.** Further model experimentation, fixture revision or changed acceptance results require a separate authorized checkpoint.
