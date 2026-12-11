# Hướng dẫn đọc repository

Dự án nghiên cứu cách ưu tiên xử lý các phát hiện bảo mật trong Terraform do GenAI sinh. Checkov phát hiện cấu hình sai. Thực nghiệm xem xét cách thông tin về triển khai và đặc điểm kỹ thuật của từng finding hỗ trợ xếp thứ tự xử lý so với baseline dựa trên severity. [Thiết kế nghiên cứu](../THESIS_CONTEXT.md) · [Quy ước đọc nguồn](../../AGENTS.md)

Phạm vi đã đánh giá là AWS Terraform HCL với Checkov 3.3.17. Benchmark đã khóa gồm **300 findings, 40 scenarios và 10 source families**, với 10 rule trong phạm vi nghiên cứu và 5 fold tách theo family. Ground truth là thứ tự ưu tiên trong từng scenario, có AI hỗ trợ và được nhà nghiên cứu phân xử. [Benchmark](../../results/main_benchmark/benchmark_v1.json) · [Annotation freeze](../../results/main_annotation/phase4_annotation_freeze_v1.json) · [Fold manifest](../../results/main_benchmark/family_fold_manifest_v1.csv)

## Chọn điểm bắt đầu

| Bạn muốn tìm gì? | Nơi bắt đầu |
|---|---|
| Hiểu thư mục, cấu hình và mã nguồn | [Bản đồ repository](repository_map.md) · [Bản đồ mã theo call flow](05_SOURCE_CODE_MAP.md) |
| Tìm dataset, nhãn và feature evidence | [Dữ liệu và ground truth](02_DATASET_FEATURES_GROUND_TRUTH.md) · [Provenance dữ liệu nguồn](../dataset_source_provenance.md) |
| Truy xuất kết quả đã lưu và kiểm tra SHA-256 | [Evidence và workflows](evidence_and_workflows.md) · [Evidence index](EVIDENCE_INDEX.md) |
| Viết luận văn hoặc soạn phần bảo vệ | [Ma trận chứng cứ](../phase8_thesis_evidence_matrix_v1.md) · [Đề cương luận văn](../phase8_thesis_outline_v1.md) |
| Kiểm tra trạng thái hay phạm vi đã duyệt | [Decisions](../DECISIONS.md) · [Current state](../CURRENT_STATE.md) |

## Project Execution Phases

| Phase | Trạng thái và nơi kiểm tra |
|---|---|
| 0 — Design Freeze | Đã khóa thiết kế và phạm vi. [Research specification](../THESIS_CONTEXT.md) |
| 1 — Dataset / Corpus Preparation | Đã lập hồ sơ nguồn và phân tầng corpus. [Corpus manifest](../../dataset/main/manifests/geniac_corpus_manifest.csv) |
| 2 — Terraform + Checkov Pipeline | Đã có evidence scan Tier A và findings chuẩn hóa. [Scan metadata](../../results/security_scans/checkov/geniac_tier_a/run_metadata.json) |
| 3 — Context & Feature Engineering | Đã khóa feature contract và kết quả trích xuất. [Feature spec](../feature_spec_v1.md) · [Features](../../results/main_context_features/features_v1.csv) |
| 4 — Ground Truth & Benchmark | Đã khóa annotation, target, benchmark và folds. [Annotation](../../results/main_annotation/) · [Benchmark](../../results/main_benchmark/) |
| 5 — Baseline Experiments | M1 severity và M2 contextual rule đã được chấp nhận. [Baseline artifacts](../../results/main_baselines/) |
| 6 — Random Forest ML | D-030 chấp nhận OOF của RF primary và RF context-only ablation. [D-030 acceptance](../../results/main_ml/random_forest_v1_acceptance.json) |
| 7 — Evaluation & Research Analysis | Đã hoàn thành và chấp nhận. D-033 quy định diễn giải suy luận, D-036 quy định diễn giải chẩn đoán mô tả. [D-033](../../results/main_analysis/cross_method_comparison_v1_acceptance.json) · [D-036](../../results/main_analysis/phase7_error_analysis_v1_acceptance.json) |
| **8 — Prototype + Thesis + Defense** | **Phase hiện hành.** D-038 package và D-039 Gate đã khóa. Fixture D-040B-F và bằng chứng demo D-040D-F đã được chấp nhận. Ma trận chứng cứ và đề cương phục vụ bàn giao luận văn và bảo vệ. [Các quyết định mới nhất](../DECISIONS.md) |

Đọc mục D-040D-F ở cuối `CURRENT_STATE.md` cùng acceptance record. Đoạn mở đầu nói demo chưa chạy phản ánh một checkpoint cũ. Một số chương hướng dẫn hiện có cũng là snapshot trước M5. [Current state](../CURRENT_STATE.md) · [D-040D-F acceptance](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json)

## Ba tập evidence cần phân biệt

- **Khoa học được chấp nhận.** D-030 lưu đánh giá RF ngoài mẫu theo family, D-033 lưu so sánh thống kê và D-036 lưu diễn giải chẩn đoán. Khi trích số liệu hoặc kết luận, mở acceptance record và artifact được dẫn trong [ma trận chứng cứ](../phase8_thesis_evidence_matrix_v1.md).
- **Vận hành được chấp nhận.** D-038 là pipeline Random Forest triển khai đã fit trên toàn bộ 300 dòng. D-039 dùng package đó để tạo điểm ưu tiên và JSON trên Terraform đầu vào. D-040D-F lưu hai lượt demo có kiểm soát trên một fixture synthetic. Phạm vi chứng minh của demo là hành vi trên fixture, còn formal metrics thuộc D-030/D-033. [D-038](../../results/prototype/model_v1/deployment_model_v1_acceptance.json) · [D-039](../../results/prototype/gate_v1/security_gate_v1_acceptance.json) · [D-040D-F](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json)
- **Nhánh M5 XGBoost.** Đã có hai OOF runs và QA tái lập. `research_completion_qa.json` ghi `QA_COMPLETED_PENDING_RESEARCHER_REVIEW` và `acceptance_record_created=false`. M5 có protocol và kết quả riêng. Deployment model và demo accepted vẫn dùng D-038. [Addendum](../../experiments/m5_xgboost_v1/RESEARCH_ADDENDUM.md) · [M5 QA](../../results/main_ml_extensions/m5_xgboost_v1/research_completion_qa.json)

## Repository Maintenance Policy

- Kết quả của audit bảo trì ngày 19-11-2026 ghi nhận **137.539 file thường**, **2.932.891.648 byte cấp phát**, **2.029 file P0** và **11.240 nhóm trùng SHA-256**. Audit không xóa file và không xác nhận script nào có thể loại bỏ. Số liệu mô tả baseline trước khi thêm bộ hướng dẫn này.
- **15 cache candidates P4 chưa được phê duyệt.** Byte giống nhau có thể thuộc hai đường dẫn với vai trò độc lập, chẳng hạn source upstream và bản corpus, hoặc hai run dùng để đối chiếu tái lập.
- Giữ nguyên tên, đường dẫn và bytes của frozen artifacts, manifests và acceptance records. Giữ `.venv/`, provider ZIP, chữ ký, cấu hình mirror và provider cache đang dùng cho đến khi có quy trình phục hồi được kiểm chứng. Source checkout, annotation và Checkov raw evidence có thể nằm trong vùng Git ignored hoặc untracked.
- Mỗi thao tác cleanup cần researcher duyệt **candidate ID và exact path**. Đối chiếu SHA-256, metadata và tham chiếu trước khi sao lưu ngoài repository. Chỉ xử lý sau khi bản sao khớp hash. Kiểm tra lại frozen hashes, Git và khả năng phục hồi sau thao tác.

## Cách hiểu kết quả kiểm chứng

Audit bảo trì đạt **PASS** cho frozen integrity và **PARTIAL** cho khả năng dựng lại toàn bộ lịch sử từ môi trường sạch. Một Git clone riêng lẻ có thể thiếu accepted model, corpus, logs, dữ liệu untracked và provider mirror. Hiện có raw JSON Tier A để kiểm tra bằng manifest, còn raw Checkov stdout của D-040 không được lưu. Bộ hướng dẫn chỉ chỉ đường tới evidence và các lệnh kiểm tra SHA-256 đã có. Mọi lần chạy mới cần phạm vi và ủy quyền riêng. [Giới hạn nguồn dữ liệu](../dataset_source_provenance.md) · [Các bước kiểm chứng](evidence_and_workflows.md)
