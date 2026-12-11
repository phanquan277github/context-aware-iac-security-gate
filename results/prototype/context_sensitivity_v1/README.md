# Phân tích bổ sung về đóng góp và độ nhạy theo business context

## Độ nhạy vận hành D-038

Đã đối chiếu 4 workload × 8 profile và 112 cặp context. Cả 25 finding được chấm có thay đổi điểm. Gemini, Claude và DeepSeek giữ nguyên expected rank. P8 Mixed có 6/10 finding đổi hạng, 22/28 cặp context có đảo nghiêm ngặt, 4 cặp finding duy nhất và 46 lần đảo khi tính theo từng cặp context. Tập Top-3 của P8 Mixed ổn định, thứ tự bên trong đổi ở 13/28 cặp. Các số này được tính từ điểm thô và đã được kiểm lại từ artifact.

- [Bảng đầy đủ](d038-context-sensitivity.html) · [Dữ liệu gốc và provenance](d038-context-sensitivity.json)
- [Phân tích từng yếu tố](business_factor_analysis.json) · [Biểu đồ](business_factor_sensitivity.png)
- [Bằng chứng P8 Extended đã xác minh](../phase8_extended_v1/verified_20261114_v1/reports/PHASE8_EXTENDED_TEST_REPORT.md)

Mỗi yếu tố có bốn cặp chỉ đổi một thuộc tính trên từng workload. Mean/max lấy trên mọi độ lệch tuyệt đối của finding trong các cặp. Độ ổn định có xét đồng hạng đếm tỷ lệ quan hệ `>`, `=` hoặc `<` được giữ. Kendall τ-b tính riêng cho mỗi cặp rồi lấy trung bình. Gộp bốn workload, mức trọng yếu cho mean |Δ| 0,0540983, lớn hơn độ nhạy dữ liệu (0,0291603) và môi trường (0,0203827). P8 Mixed ghi nhận tương ứng 10, 2 và 2 lần đảo trong các cặp một yếu tố.

Điểm vận hành đến từ D-038 với archive và model đã xác minh. Các tổ hợp chưa có trên Pages được suy luận từ vector hosted cố định. Các điểm, hạng và tie size tại các profile có report được đối chiếu chính xác. P8 Mixed khớp 80/80 dòng gốc. Đây là bằng chứng về độ nhạy của đầu ra vận hành trên các fixture đã xét. Suy luận về ranking accuracy dựa trên OOF và human labels.

## Ablation OOF trên benchmark frozen

- [Protocol đã băm trước fit](../../main_ml_extensions/feature_group_ablation_v1/protocol.json) · [Kết quả đầy đủ, coverage và CI](../../main_ml_extensions/feature_group_ablation_v1/summary.json)
- [900 OOF predictions mới](../../main_ml_extensions/feature_group_ablation_v1/oof_scores.csv) · [So sánh từng scenario](../../main_ml_extensions/feature_group_ablation_v1/paired_scenarios.csv) · [So sánh theo family](../../main_ml_extensions/feature_group_ablation_v1/paired_families.csv) · [Kiểm tra integrity](../../main_ml_extensions/feature_group_ablation_v1/integrity.json)

| So sánh NDCG@3 | Delta macro | Holm p |
|---|---:|---:|
| M3 − A1 | -0.037161615488590705 | 1.0 |
| M3 − A2 | 0.03924647057308738 | 1.0 |
| M3 − M4 | -0.030824915878330528 | 1.0 |
| A1 − A3 | 0.0764080860616781 | 1.0 |
| A2 − A3 | 0.0 | 1.0 |
| M3 − A3 | 0.03924647057308738 | 1.0 |

A1 cao hơn A3 về NDCG@3 theo mô tả. A2 đổi 300/300 điểm so A3 và giữ toàn bộ thứ tự trong từng scenario. M3 có NDCG@3 thấp hơn A1 và M4 theo mô tả. Không phép kiểm nào đạt ngưỡng Holm 0,05, mức nhỏ nhất ở nhóm secondary là 0,234375. Các CI bootstrap mang tính mô tả. NDCG@3 dùng 40 scenario/10 family. NDCG@5 dùng 20/7. Spearman chỉ dùng các cặp có giá trị xác định. 10 family, size family không đều, sự lặp lại ngữ nghĩa rule và assignment business context có kiểm soát giới hạn statistical power và khả năng generalize. A1–A3 là các đối chứng bổ sung trên cùng benchmark. M3/M4 được lấy từ D-030 và giữ vai trò đã freeze.

## Demo hosted P8 Mixed

Nhánh `workload/p8-mixed-context-demo` đã được công bố sau khi chủ dự án phê duyệt hai file fixture. Manifest P8 và SHA-256 xác nhận đây là fixture tổng hợp nguyên bản. `123456789012` trong ARN mẫu trùng định dạng AWS sử dụng làm ví dụ. Rà soát tĩnh hai file không phát hiện credentials. [Tài liệu ARN của AWS](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference-arns.html)

Commit fixture `cc95d27` và hai commit đổi riêng context được push tuần tự. [Push Signal CTX01](https://github.com/phanquan277github/context-aware-iac-security-gate-ci/actions/runs/48772316049) xác nhận thay đổi context trước khi push `d01fc84` cho CTX03, dẫn tới [Push Signal CTX03](https://github.com/phanquan277github/context-aware-iac-security-gate-ci/actions/runs/48772415864). Main tiếp tục dùng `prod / high / high`.

**HOSTED PASS.** [CTX01](https://phanquan277github.github.io/context-aware-iac-security-gate-ci/reports/48772342311/attempt-1/report.html) và [CTX03](https://phanquan277github.github.io/context-aware-iac-security-gate-ci/reports/48772450924/attempt-1/report.html) cùng `REVIEW/10`, 36 failed, 10 scored, 26 unsupported và 0 unscorable. Terraform digest, model SHA-256, runtime archive, 36 finding IDs, severity, 90 giá trị kỹ thuật, điểm thô và hạng đều khớp bằng chứng P8 tương ứng. CTX01 → CTX03 đổi 10 điểm, 5 hạng và đảo nghiêm ngặt 3 cặp finding. Top-1 từ `CKV_AWS_290` sang `CKV_AWS_260`. Chrome xác nhận [Context Comparison](https://phanquan277github.github.io/context-aware-iac-security-gate-ci/#comparison) hiển thị đúng 10 điểm, 5 hạng, ghép đủ 36 ID.

[Bằng chứng đối chiếu hosted](hosted_p8_mixed.json) chứa URL, SHA-256 của report/record và kết quả P8 cục bộ, ba cặp đảo thứ tự và số liệu đọc trực tiếp từ Dashboard.

## Kiểm lại và tái lập

Từ root của repository nghiên cứu, dùng môi trường `.venv` đã khóa. Các lệnh dưới đây ghi vào thư mục tạm hoặc in kết quả kiểm tra. Hai lần chạy tạo dự đoán chỉ cần thiết khi tái lập độc lập.

```bash
root=$PWD
tmp=$(mktemp -d)
.venv/bin/python -B results/prototype/context_sensitivity_v1/analyze_factors.py --output-dir "$tmp/factors"
.venv/bin/python -B results/main_ml_extensions/feature_group_ablation_v1/verify_analysis.py
.venv/bin/python -B results/main_ml_extensions/feature_group_ablation_v1/run_ablation.py --output-dir "$tmp/oof"
```

Để tái suy luận từ archive và report Pages, chạy từ repository CI nằm cùng cấp. Trình unpack xác minh archive trước khi giải nén. Lệnh chỉ cần khi kiểm lại từ nguồn hosted.

```bash
cd "$root/../context-aware-iac-security-gate-ci"
export SENSITIVITY_ARCHIVE_SHA=975ae49a69a61af6e06d64c081368d31ed0308856677f2e7a64fadb97d76d434
export CI_GATE_MANIFEST_SHA256=e9c723e256dfbe31ea927ad74990686b94b2f8d7831bc7c665b55ba109a73fa2
export CI_GATE_DEV_ONLY=1
python3 -I -B .github/ci_gate.py unpack security_gate_payload/ci-gate-v1.tar "$SENSITIVITY_ARCHIVE_SHA" "$tmp/release"
"$root/.venv/bin/python" -I -B "$root/results/prototype/context_sensitivity_v1/replay_scores.py" "$tmp/release" "$tmp/replayed.json"
```

Integrity PASS cho các pin D-030/D-033/D-036, 61 nguồn policy D-037D, D-038, gói M5 và archive CI. Bộ regression liên quan có 55 PASS và một test lịch sử FAIL vì test thuộc thời điểm D-028 còn yêu cầu output D-030 chưa tồn tại. Kết quả và kỳ vọng của bài test cũ được giữ nguyên.
