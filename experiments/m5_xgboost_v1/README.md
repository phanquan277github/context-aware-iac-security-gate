# M5 XGBoost — nhánh nghiên cứu bổ sung

Đã triển khai và chạy OOF hai lần với cùng cấu hình; QA PASS, **chờ researcher review/acceptance**. Đây là extension theo yêu cầu mới, không thay D-030/D-033/D-036 hoặc deployment/prototype.

- Thiết kế trước kết quả: [RESEARCH_ADDENDUM.md](RESEARCH_ADDENDUM.md), [M5_EXPERIMENT_PROTOCOL.md](M5_EXPERIMENT_PROTOCOL.md), [M5_SOURCE_AUDIT.md](M5_SOURCE_AUDIT.md).
- Config/domain/runtime: [experiment_config.json](experiment_config.json), [environment_manifest.json](environment_manifest.json).
- `protocol.sha256` khóa 9 files trước real M5 outcomes; `pre_run_validation.json` ghi 23 synthetic tests PASS và chưa có real fit/metric tại thời điểm khóa.
- Runner: `scripts/evaluate_xgboost_v1.py`; implementation `core.py`; synthetic suite `scripts/test_evaluate_xgboost_v1.py`.
- Numerical verifier độc lập: `verify.py`; supplemental structural QA: `postrun_checks.py`.
- Report generator: `build_reports.py`, chỉ đọc saved CSV/JSON đã QA, không huấn luyện/chọn tham số.

## Kết quả và tài liệu

Toàn bộ output mới: `results/main_ml_extensions/m5_xgboost_v1/`.

- `run_01/`: primary OOF artifacts, native fold models/configs, metrics, comparison, diagnostics, hashes.
- `run_02/`: controlled reproduction, không thay đổi tham số; max score/metric difference0.0.
- `qa_run_01.json`, `qa_reproduction.json`, `qa_postrun_structural.json`: độc lập đối chiếu saved results.
- `review_package/M5_XGBOOST_VS_RANDOM_FOREST_REPORT.md`: báo cáo tiếng Việt đầy đủ và bảng M1–M5.
- `review_package/M5_DEFENSE_SUMMARY.md`: giải thích cho hội đồng.
- `review_package/M5_REPRODUCTION_RUNBOOK.md`: lệnh thực tế, không ghi đè outputs.
- `review_package/figures/`: ba biểu đồ từ actual results, không có CI giả định.
- `final_repository_qa.json`, `accepted_chain_qa.json`, `final_package.sha256`: integrity và trạng thái Git.

```bash
.venv/bin/python -B scripts/evaluate_xgboost_v1.py --preflight
.venv/bin/python -B -m experiments.m5_xgboost_v1.verify \
  --run results/main_ml_extensions/m5_xgboost_v1/run_02 \
  --compare results/main_ml_extensions/m5_xgboost_v1/run_01
sha256sum -c results/main_ml_extensions/m5_xgboost_v1/final_package.sha256
```

M5 NDCG@3 cao hơn mô tả, chưa có Holm-adjusted statistical support cho improvement. Không gọi equivalence hoặc promote M5. Không đưa P8fixtures vào training; không RF fit, không sửa/runtime/deployment.
