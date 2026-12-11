# 03 — Phương pháp, ML và kết luận khoa học

[Trước](02_DATASET_FEATURES_GROUND_TRUTH.md) · [Tiếp](04_PROTOTYPE_GATE_AND_REPRODUCTION.md) · [Evidence index](EVIDENCE_INDEX.md)

## Bốn methods, không đổi vai trò sau khi xem kết quả

| Method | Input / target / processing | Tie policy và nguồn |
|---|---|---|
| M1 severity-only | Study-defined severity theo Checkov rule, LOW1/MEDIUM2/HIGH3/CRITICAL4; không fit, không dùng y | Giữ tied scores; [mapping](../../results/main_benchmark/severity_mapping_v1.csv), [evaluate_severity_baseline_v1.py](../../scripts/evaluate_severity_baseline_v1.py) |
| M2 deterministic contextual rule | Severity + predicates của finding/context; formula frozen, không fit weights vào labels | Ties giữ nguyên; [policy](../../results/main_benchmark/contextual_baseline_policy_v1.json), [score_vector](../../scripts/evaluate_contextual_baseline_v1.py) |
| M3 primary RF severity+context | 13 predictors = severity + 3 scenario + 9 finding context; regression target `priority_target_norm` | Numeric score ties không phá bằng human rank; [RF protocol](../../results/main_benchmark/random_forest_protocol_v1.json), `predictor_frame`, `make_pipeline` |
| M4 context-only RF | 12 predictors, bỏ severity; cùng target, folds, RF parameters | **Ablation** để khảo sát đóng góp severity; không thay primary vì mean cao hơn |

`IMPLEMENTED`: toàn bộ 300 `scanner_severity_raw` trống. M1 là **study-defined severity-only**, không gọi đó là native Checkov severity. Benchmark chỉ dùng MEDIUM2 và HIGH3. Metadata và IDs không phải predictors; rule ID chỉ tra severity mapping.

## Công thức M2 đúng với code/policy

Nguồn: [contextual_baseline_policy_v1.json](../../results/main_benchmark/contextual_baseline_policy_v1.json), [score_vector](../../scripts/evaluate_contextual_baseline_v1.py).

```text
S = severity_numeric / 4
direct_public = 1 nếu internet_exposure=yes hoặc public_access=yes; ngược lại 0
internet_path = 1 nếu reachability=internet và direct_public=0; ngược lại 0
privilege_level = privilege_impact / 3 nếu thuộc 0..3; ngược lại 0
iam_strength = max(privilege_level, wildcard_action=yes, wildcard_resource=yes)
encryption_gap = (encryption_missing=yes)
logging_gap = (logging_missing=yes)
T = max(direct_public, 0.5*internet_path, iam_strength, encryption_gap, logging_gap)
E = (environment=prod); A = (asset_criticality=high); D = (data_sensitivity=high)
M_exposure = direct_public*(E+A+D)/3
M_reachability = 0.5*internet_path*(E+A+D)/3
M_privilege = iam_strength*(E+A)/2
M_encryption = encryption_gap*D
M_logging = logging_gap*(E+A)/2
M = max(M_exposure, M_reachability, M_privilege, M_encryption, M_logging)
score_primary = 0.45*S + 0.30*T + 0.25*M
```

Boolean predicates ở đây nhận0/1. Unknown/NA không kích hoạt positive predicate, không thêm penalty/bonus; điều này **không đổi semantics unknown thành no**. resource_role không đưa vào formula vì category không phải thang risk. Hai sensitivity variants (.50/.25/.25 và .40/.30/.30) là robustness checks, không thêm vào ba CORE hypotheses như các model được chọn sau kết quả.

## Family-based five-fold OOF

`IMPLEMENTED` — [family_fold_manifest](../../results/main_benchmark/family_fold_manifest_v1.csv), D-021 và D-028:

| Fold test | Families | Scenarios | Findings |
|---|---|---:|---:|
| 1 | complex-aws-tf-010 | 4 | 90 |
| 2 | complex-aws-tf-006; complex-aws-tf-008 | 4 | 52 |
| 3 | aws-tf-004; complex-aws-tf-001 | 9 | 55 |
| 4 | aws-tf-003; aws-tf-005 | 14 | 50 |
| 5 | aws-tf-010; complex-aws-tf-002; complex-aws-tf-007 | 9 | 53 |

GroupKFold theo family, không shuffle/không split random seed; RF seed khác với split. Mỗi fold fit pipeline mới trên bốn folds còn lại; held-out family không xuất hiện train. Mỗi finding có đúng một OOF prediction cho M3 và M4. Không có permanent holdout ngoài OOF. Fold sizes không bằng nhau; final metric không trung bình năm fold means với trọng số bằng nhau.

Preprocessing trong [evaluate_random_forest_v1.py](../../scripts/evaluate_random_forest_v1.py), `make_pipeline`:

- 12 contextual fields one-hot, categories cố định từ contract; `drop=None`, `handle_unknown="error"`, `sparse_output=False`; ordinal semantic fields cũng categorical ở đây.
- Severity numeric passthrough cho M3; `ColumnTransformer(remainder="drop")` loại cột khác.
- Pipeline fit trên training rows; fixed categories không được học từ human labels.
- `RandomForestRegressor`: `n_estimators=300`, `criterion="squared_error"`, `max_depth=6`, `min_samples_split=10`, `min_samples_leaf=5`, `max_features=1.0`, `bootstrap=True`, `random_state=20261006`, `n_jobs=1`.
- Không tune hyperparameters trên outer test folds. `predictor_frame` là allowlist; `validate_family_partition`, `validate_oof_population` bắt leakage/cardinality/nonfinite errors. [Tests](../../scripts/test_evaluate_random_forest_v1.py) chứng minh contract mechanics; không chứng minh dữ liệu độc lập hoàn hảo.

## Metrics và cách đọc ties

Nguồn shared mechanics: [evaluate_severity_baseline_v1.py](../../scripts/evaluate_severity_baseline_v1.py), `_gain`, `tie_aware_predicted_dcg_at_k`, `tie_aware_ndcg_at_k`, `spearman_priority`, `scenario_metrics`.

`gain=2^relevance_grade-1`; discount tại vị trí r là `1/log2(r+1)`. NDCG chia predicted DCG cho ideal DCG. Với nhóm score tied, predicted DCG dùng kỳ vọng gain trên hoán vị trong nhóm, kể cả nhóm cắt qua k. Không dùng finding_id để ngầm ưu tiên trong metric. Vì vậy severity tied vẫn có NDCG khác0; đó là tie-aware expectation, không chứng minh biết thứ tự từng finding.

- **NDCG@3 primary:** chỉ scenario N≥3, 40 eligible.
- **NDCG@5 secondary:** chỉ N≥5, 20 eligible; không padding 20 scenario còn lại.
- **Spearman secondary:** predicted priority score với `-human_rank`, tie average ranks; constant score → undefined, không thay0. M1 chỉ24 defined scenarios, M2/M3/M4 có40. Vì tập eligible khác, không so means Spearman như cùng population mà không caveat.
- Aggregation là macro trên eligible scenarios; từng scenario một trọng số. D-033 vẫn cluster theo family khi inference.

## Kết quả gốc D-030 và baselines

Giữ nguyên giá trị serialize trong summary của từng method, không làm tròn để tạo câu chuyện đẹp hơn.

| Method | NDCG@3 (40) | NDCG@5 (20) | Spearman mean | n Spearman |
|---|---:|---:|---:|---:|
| M1 | 0.6868145556231458 | 0.7119061638257226 | 0.5987812719294657 | 24 |
| M2 primary | 0.5674927576748485 | 0.6276728003899732 | -0.21578478505322668 | 40 |
| M3 primary RF | 0.726061026196233 | 0.6737746053377667 | 0.547934783535613 | 40 |
| M4 RF ablation | 0.7568859420745636 | 0.7052402127279682 | 0.5811435909397475 | 40 |

Nguồn: [M1 summary](../../results/main_baselines/severity_baseline_v1_summary.json) `metrics`; [M2 summary](../../results/main_baselines/contextual_baseline_v1_summary.json) `variants.primary`; [RF summary](../../results/main_ml/random_forest_v1_summary.json) `configurations`. OOF source: [random_forest_v1_oof_scores.csv](../../results/main_ml/random_forest_v1_oof_scores.csv). Acceptance: [D-030 artifact](../../results/main_ml/random_forest_v1_acceptance.json).

`KNOWN_LIMITATION`: D-036 reaggregation ghi M1 NDCG@3 `0.6868145556231456` thay vì summary gốc `0.6868145556231458`; một số report RF Spearman ghi `0.5479347835356129`. Đây là sai khác last-bit aggregation/serialization; không sửa frozen numbers. Bảng trên dùng source chỉ định; bảng delta dưới dùng D-033 trực tiếp, không trừ số rounded từ bảng trên.

## D-033: paired statistics

[Protocol](../../results/main_benchmark/cross_method_comparison_protocol_v1.json), [summary](../../results/main_analysis/cross_method_comparison_v1_summary.json) `comparisons`, [paired rows](../../results/main_analysis/cross_method_comparison_v1_paired.csv), [acceptance](../../results/main_analysis/cross_method_comparison_v1_acceptance.json).

| CORE contrast (left−right) | Mean delta NDCG@3 | Raw p | Holm p | Descriptive 95% family-bootstrap CI |
|---|---:|---:|---:|---|
| CORE-01 M2−M1 | -0.11932179794829716 | 0.05859375 | 0.17578125 | [-0.1889942123978279, -0.028897443673540697] |
| CORE-02 M3−M2 | 0.15856826852138456 | 0.123046875 | 0.24609375 | [-0.00578402697335172, 0.2854041601046839] |
| CORE-03 M3−M1 | 0.03924647057308738 | 0.57421875 | 0.57421875 | [-0.05061273650931616, 0.12278387438588437] |

Mỗi CORE gồm40 scenarios/10families. Exact family sign permutation có `2^10=1024` assignments: một sign cho mọi differences trong cùng family; statistic vẫn là equal-scenario mean; two-sided absolute statistic với tolerance `1e-12`. Đây là conditional sign-symmetry/exchangeability analysis, không randomized trial. Code: `exact_family_permutation`, `holm_adjust` trong [compare](../../scripts/compare_phase4_methods_v1.py).

Holm điều chỉnh đúng3 CORE tests; 12 secondary exploratory comparisons là family riêng. Không CORE nào p-adjusted<.05. Bootstrap percentile95%, family clusters,10,000 repetitions, seed20261007 chỉ descriptive; CI CORE-01 không chứa0 **không lật quyết định Holm** vì hai procedures khác nhau. Formal paired plan được freeze sau khi aggregate outputs đã thấy: không gọi toàn bộ analysis là preregistered trước mọi kết quả.

## D-036: diễn giải có giới hạn

[Acceptance diagnostics](../../results/main_analysis/phase7_error_analysis_v1_acceptance.json), [summary](../../results/main_analysis/phase7_error_analysis_v1_summary.json), [case review](../../results/main_analysis/phase7_case_review_v1.csv): 40 scenario diagnostics,10family,300finding;12 selected case scenarios,141 case-review rows. Case selection theo frozen performance/order rules, không cherry-pick ví dụ đẹp.

- M2 order-change classification so với M1: harmful39, identical1, helpful0 theo định nghĩa pairwise diagnostics; không biến thành luật “context luôn có hại”.
- M3/M4 ordering identical24 scenarios, changed16;56 findings đổi expected rank. M4 cao hơn descriptive nhưng vẫn ablation.
- Sensitivity loại9 weak/forced rank3/4-cutoff scenarios còn31, chỉ descriptive; không tạo p-value mới hoặc sửa primary population.
- NDCG3 primary M3 cao hơn M1/M2, nhưng NDCG5 M1 cao hơn M3. Kết luận phải giữ metric-specific scope.

| RQ | Experiment/evidence | Kết luận được support | Không được suy ra |
|---|---|---|---|
| RQ1: pattern misconfiguration? | Manifest, raw/scoped CSV; [benchmark statistics](../benchmark_statistics_v1.md) | Mô tả evaluated AWS Terraform corpus và selection | Tỷ lệ lỗi của mọi GenAI/IaC ngoài corpus |
| RQ2: context vs severity? | CORE-01, M1/M2 frozen summaries | Contextual formula cụ thể không cải thiện primary metric trong benchmark; Holm không significant | Context vô dụng nói chung hoặc M1 chắc chắn tốt hơn ngoài mẫu |
| RQ3: ML vs contextual rule? | D-030 + CORE-02/D-033 + D-036 | RF tăng descriptive NDCG3 so với M2; inference chưa establish superiority | ML cần thiết/tốt hơn chắc chắn, production benefit |

Threats to validity:10 clustered families; single-source selection; nhiều ít finding/scenario khác nhau; controlled context không phải business facts thực; AI-assisted single-researcher adjudication; forced unique ranks và coarse relevance; shared static parser/evidence logic; missing raw severity; known rules, không unseen-rule evaluation; post-result formal analysis; không deployment outcome/attack validation. [THESIS](../THESIS_CONTEXT.md) normative D-033/D-036 và [DECISIONS](../DECISIONS.md) giữ những ranh giới này.

## D-030 khác D-038 ở đâu?

| | D-030 scientific RF | D-038 operational RF |
|---|---|---|
| Training rows cho prediction | Chỉ các families ngoài held-out fold | Toàn bộ300 benchmark rows |
| Output | OOF score CSV và metrics | Serialized full-data pipeline |
| Mục đích | Đánh giá trên held-out families | Inference cho prototype |
| Scientific evaluation | Accepted D-030; stats D-033 | `deployment_model_scientifically_evaluated=false` |
| Được dùng chứng minh generalization? | Chỉ trong phạm vi family OOF đã nêu | Không; demo không thay OOF performance |

Nguồn D-038: [metadata](../../results/prototype/model_v1/deployment_model_v1_metadata.json), [trainer](../../scripts/train_deployment_model_v1.py) `execute_real`, [acceptance](../../results/prototype/model_v1/deployment_model_v1_acceptance.json). Không training/retraining/predict mới trong task tài liệu này.
