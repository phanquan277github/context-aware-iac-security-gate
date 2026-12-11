# M5 reproduction runbook

Chạy từ repository bằng môi trường hiện có, không install/update dependency. Python3.12.3, NumPy2.5.3, pandas3.0.5, sklearn1.9.1, XGBoost3.4.1, joblib1.6.0. Nếu khác version, preflight từ chối; cần thẩm định môi trường, không tự đổi config đã khóa.

```bash
cd ~/projects/context-aware-iac-security-gate
.venv/bin/python -B -m unittest scripts.test_evaluate_xgboost_v1 -q
sha256sum -c experiments/m5_xgboost_v1/protocol.sha256
.venv/bin/python -B scripts/evaluate_xgboost_v1.py --preflight
```

Preflight chỉ structural/hash checks, không fit. Mặc định thiếu --preflight/--run-real sẽ exit2. Không --force. Đầu vào duy nhất để train là frozen benchmark300rows; labels/features/context/manifest read-only xác minh identity. Old evaluators không được chạy lại.

Hai lần chính run_01/run_02 đã tồn tại, không chạy lại vào đó. Muốn tái lập dùng tên thư mục mới dưới extension root, ví dụ:

```bash
.venv/bin/python -B scripts/evaluate_xgboost_v1.py --run-real   --output results/main_ml_extensions/m5_xgboost_v1/reproduction_new_01
.venv/bin/python -B -m experiments.m5_xgboost_v1.verify   --run results/main_ml_extensions/m5_xgboost_v1/reproduction_new_01   --compare results/main_ml_extensions/m5_xgboost_v1/run_01   --output /tmp/m5_reproduction_new_01_qa.json
```

Đó là5fit M5mới với cấu hình cũ, không RFfit. Output đã tồn tại bị từ chối trước fit; không xóa partial artifacts. Không chỉnh tham số sau khi xem scores. Trên máy/môi trường khác phải ghi lại mọi khác biệt và chỉ kết luận tái lập khi verifier PASS.

OOF, metrics và M3/M5 comparison được tạo trong cùng runner: không có standalone step đọc tùy ý score rồi tùy chọn test. Chỉ paired M5−acceptedM3 cho3metrics đã khóa. Muốn **xác minh comparison hiện có không retrain**, chạy:

```bash
.venv/bin/python -B -m experiments.m5_xgboost_v1.verify   --run results/main_ml_extensions/m5_xgboost_v1/run_01
.venv/bin/python -B -m experiments.m5_xgboost_v1.verify   --run results/main_ml_extensions/m5_xgboost_v1/run_02   --compare results/main_ml_extensions/m5_xgboost_v1/run_01
(cd results/main_ml_extensions/m5_xgboost_v1/run_01 && sha256sum -c artifacts.sha256)
(cd results/main_ml_extensions/m5_xgboost_v1/run_02 && sha256sum -c artifacts.sha256)
git diff --check
```

Verifier tính lại metric/statistics từ saved rows độc lập, không fit/predict. Supplemental QA đọc native M5boosters để inspect schema/importance, không acceptedD038predict:

```bash
.venv/bin/python -B -m experiments.m5_xgboost_v1.postrun_checks   --run results/main_ml_extensions/m5_xgboost_v1/run_01   --output /tmp/m5_supplemental_fresh_qa.json
```

Các path /tmp JSON cũng dùng exclusive creation; chọn tên mới nếu có rồi, không --force. protocol.sha256 được tạo sau23synthetic tests, trước realM5outcomes; pre_run_validation.json ghi nhận realfits=0 tại thời điểm khóa. Additional postrun/report code không thay frozen runner/config/protocol; final_package.sha256 khóa cả package hoàn chỉnh.

Xem kết quả:

```bash
cat results/main_ml_extensions/m5_xgboost_v1/run_01/m5_summary.json
cat results/main_ml_extensions/m5_xgboost_v1/run_01/statistical_summary.json
less results/main_ml_extensions/m5_xgboost_v1/review_package/M5_XGBOOST_VS_RANDOM_FOREST_REPORT.md
less results/main_ml_extensions/m5_xgboost_v1/review_package/M5_DEFENSE_SUMMARY.md
```

Đường dẫn dữ liệu quan trọng: m5_oof_scores.csv (300), m5_scenario_metrics.csv (40), m5_fold_metrics.csv (5), m3_m5_family_metrics.csv (30family×metric rows), m3_m5_paired_comparison.csv (120 bao gồm20excludedNDCG@5), comparison_matrix.csv (15method×metric), finding_diagnostics.csv (300), finding_group_diagnostics.csv, scenario_group_diagnostics.csv, training_feature_importance.csv (235), fold_provenance.json. Native XGB outer-fold UBJ chỉ phục vụ audit; OHE schema được lưu và có thể dựng lại từ fixed categories, không phải deployment pipeline joblib và không được đưa vào runtime.

Scientific boundary: D-030/D-033/D-036 và accepted D-038/D-040/P8 giữ nguyên. Kết quả M5 pending researcher review, không acceptance metadata. Không dùng P8fixtures để đánh giá khoa học; không đưa XGBoost vào gate.
