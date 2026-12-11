# M5 — bảng và lời trình bày cho hội đồng

Trạng thái: QA PASS, chờ researcher acceptance. Hai thuật toán là RF và gradient-boosted XGBoost, không tính RF context-only là thuật toán thứ hai.

| Metric | M3 RF | M5 XGB | Delta | Holm p |
|---|---|---|---|---|
| ndcg_at_3 | 0.726061026196233 | 0.750206229410254 | 0.024145203214020944 | 0.703125 |
| ndcg_at_5 | 0.6737746053377667 | 0.7140123641244194 | 0.04023775878665277 | 0.703125 |
| spearman_priority | 0.547934783535613 | 0.6129464012055973 | 0.06501161766998434 | 0.533203125 |

Benchmark300 findings,40 scenarios,10 families; cùng5folds và13predictors→47encoded. Mỗi finding đúng1prediction held-out-family. Main NDCG@3 population40/10, NDCG@5 20/7, Spearman40/10 cho cặp M3/M5. Hai runs cùng seed cho max difference0.0;0family leakage,0duplicate/missing/nonfinite OOF.

RF trung bình300cây bootstrap; XGB cộng300cây boosting, depth3, learning_rate0.05, squared-error objective. Không tuning bằng test folds, không train lại RF. Đây là cấu hình cố định, không equal-capacity contest hoặc tìm thuật toán tốt nhất trong mọi tình huống.

**Lời nói 60–90 giây:** Em bổ sung XGBRegressor để đáp ứng yêu cầu hai thuật toán ML khác nhau. Em giữ benchmark, target, features, preprocessing và family folds của RF. Kết quả XGB có NDCG@3 cao hơn mô tả,0.750206so với0.726061. Delta0.024145nhưng family-aware Holm p0.703125, nên em chưa khẳng định ưu thế thống kê hoặc equivalence. Trong40scenarios có7tăng,29bằng metric và4giảm; S030 tăng nhiều và S028 giảm nhiều. Kết quả chỉ thuộc benchmark kiểm soát với10families. Em không thay accepted deployment RF hoặc diễn giải score là xác suất rủi ro.

**Nếu hỏi vì sao chưa đổi deployment:** Chưa có adjusted statistical support và operational validation cho M5. Task không tạo full-data M5 deployment model.

**Nếu hỏi context có ích không:** Ba business-context predictors có split trong cả5M5fits, nhưng feature importance training không chứng minh causal value hoặc cải thiện ngoài mẫu. D-033/D-036 tiếp tục authoritative cho kết luận cũ.

**Không nói:** “XGBoost thắng significant”, “p lớn chứng minh bằng nhau”, “context gây tăng/giảm rủi ro”, “mô hình đã được xác nhận cho unseen rules”.

Báo cáo đầy đủ: M5_XGBOOST_VS_RANDOM_FOREST_REPORT.md; machine-readable authority: ../run_01/statistical_summary.json; toàn bộ scores/diagnostics giữ nguyên để review.
