# Audit nguồn M5 — khả thi trước huấn luyện

Đã xác định target, split và scoring contract, không có blocker phương pháp. XGBoost đã có sẵn; không tải/cài package. Audit đã đọc dữ liệu và accepted artifacts, không chỉ tên file.

| Question | Verified contract | Evidence |
|---|---|---|
| M3 target | priority_target_norm; frozen y only | `scripts/train_deployment_model_v1.py:329` |
| Target derivation | (N-human_rank)/(N-1), N=1→1; relevance3/2/1/0 | `docs/phase4_target_derivation_v1.md:51` |
| Preprocessing | ColumnTransformer + fixed-domain dense OHE; severity numeric passthrough | `scripts/evaluate_random_forest_v1.py:199` |
| Predictors | Exact13 primary fields; check_id lookup only; no identifiers/labels | `scripts/evaluate_random_forest_v1.py:170` |
| RF seed/params | seed20261006,300trees,depth6,split10,leaf5,max_features1,bootstrap,n_jobs1 | `scripts/evaluate_random_forest_v1.py:105` |
| Five folds | D-021 family_fold_manifest_v1.csv; no regenerated split | `scripts/evaluate_random_forest_v1.py:340` |
| Ties | expected DCG over full tied score groups | `scripts/evaluate_severity_baseline_v1.py:179` |
| Aggregation | scenario-macro over eligible, fold means diagnostic | `scripts/evaluate_random_forest_v1.py:303` |
| Secondary | NDCG@5 and defined-only Spearman | `scripts/evaluate_random_forest_v1.py:271` |
| Independent cluster | family; one sign/family, scenario-macro statistic | `scripts/compare_phase4_methods_v1.py:270` |
| Bootstrap | whole-family bootstrap10000/seed20261007 | `scripts/compare_phase4_methods_v1.py:303` |

Nguồn khoa học M3 authoritative: results/main_ml/random_forest_v1_acceptance.json (D-030), accepted OOF scores/scenario CSVs. D-033 formal inference and D-036 interpretation remain unchanged. Không chạy entrypoint evaluator RF; chỉ tái sử dụng các hàm thuần. Đọc nguyên metrics/OOF M3 đã lưu, không thay thế. Benchmark300rows/40scenarios/10families; validator đối chiếu annotation, target, feature, context và manifest theo identity.

Runtime: {"python": "3.12.3", "numpy": "2.5.3", "pandas": "3.0.5", "scikit_learn": "1.9.1", "xgboost": "3.4.1", "joblib": "1.6.0"}

XGBoost sklearn wrapper source: /home/phanquan277/projects/context-aware-iac-security-gate/.venv/lib/python3.12/site-packages/xgboost/sklearn.py. Kiểm thử tương thích Pipeline bằng dữ liệu synthetic trước real fit. Schema OHE gồm 47 cột (46 categorical indicators + severity); tests kiểm tra tên/thứ tự thực tế.

Đã kiểm tra applicability, unknown/NA/no, D-022 mapping, target và metrics. Lựa chọn tham số/thống kê M5 ghi trong protocol trước kết quả M5. Baseline SHA bảo vệ 1160 file cũ, gồm Extended P8 assets/evidence; P8 không được dùng huấn luyện.
