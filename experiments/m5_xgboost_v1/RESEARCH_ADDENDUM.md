# Research addendum — M5 XGBoost v1

User yêu cầu ngày 2026-11-17: trường yêu cầu ít nhất hai thuật toán ML khác nhau. XGBoost từ OPTIONAL thành REQUIRED trong nhánh hoàn thành đề tài này. M3/M4 cùng RF không thay thế yêu cầu đó.

Phạm vi mới: XGBRegressor full context, cùng benchmark300/40/10, target, 13predictors, OHE domains, family folds và ranking metrics. Được phép thêm thuật toán/config cố định, OOF training, paired analysis, diagnostics và một reproduction run; không đổi nhãn/features/splits/accepted methods. P8 synthetic assets không phải training/test data khoa học.

Giữ nguyên historical D-030/D-033/D-036 và D-038/D-040/Extended P8. Addendum là file mới, không sửa hồi tố decisions/governance. M5 không vào runtime và không thay deployment model. Kết quả sẽ ở trạng thái QA completed / researcher review pending, không tự accepted.

Tiêu chí: complete one-prediction-per-finding OOF, family overlap0, predictor47encoded/13logical contract, same eligible paired populations, exact family-cluster sign-swap + Holm3, descriptive cluster bootstrap, immutable old artifacts, two fixed-config runs compared. Diagnostics không causal, no claim equivalence from nonsignificance. Không cần M5 thắng M3.
