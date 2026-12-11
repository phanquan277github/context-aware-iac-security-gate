# Evidence và workflows

[Bắt đầu đọc](README.md) · [Bản đồ repository](repository_map.md) · [Evidence index](EVIDENCE_INDEX.md)

## Workflow khoa học

Điểm vào để **đọc** là [methodology và evaluation](03_METHODS_ML_AND_EVALUATION.md), [ma trận chứng cứ luận văn](../phase8_thesis_evidence_matrix_v1.md) và các acceptance JSON bên dưới. Dữ liệu đi từ source corpus qua scan/normalization. Trích xuất feature và chọn scope cung cấp đầu vào cho nhánh annotation. Annotation và feature evidence hội tụ khi dựng benchmark và folds. Kết quả đánh giá được lưu theo từng checkpoint.

| Chặng | Entrypoint và dữ liệu phụ thuộc | Kết quả lưu và nguồn có thẩm quyền |
|---|---|---|
| Corpus → scan → normalized findings | [Corpus manifest](../../dataset/main/manifests/geniac_corpus_manifest.csv), [scanner](../../scripts/scan_geniac_tier_a_checkov.py) và [normalizer](../../scripts/normalize_geniac_checkov_findings.py). Dùng Tier A Terraform, scan summary và raw findings. | [Source provenance](../dataset_source_provenance.md) · [Run metadata](../../results/security_scans/checkov/geniac_tier_a/run_metadata.json) · [Raw checksum manifest](../../dataset/main/manifests/geniac_checkov_raw_sha256.csv) · [Normalized CSV](../../dataset/main/findings/geniac_tier_a_checkov.csv) |
| Scope, technical features và business context | [Scope builder](../../scripts/build_phase4_tier3_scope.py), [feature extractor](../../scripts/extract_finding_context_features.py) và [context assignment](../../scripts/build_phase4_scenario_context.py). Feature extraction dựa trên normalized scope, Terraform evidence, applicability và taxonomy. Scope Phase 4 được xác định từ frozen features. | [Feature spec](../feature_spec_v1.md) · [Research-scope findings](../../dataset/main/research_scope/research_scope_findings.csv) · [Features](../../results/main_context_features/features_v1.csv) · [Scoped corpus manifest](../../dataset/main/manifests/phase4_tier3_scope_v1.csv) · [Context assignment CSV](../../dataset/main/context/phase4_scenario_context_v1.csv) |
| Annotation → target → benchmark | [Annotation packet builder](../../scripts/build_phase4_annotation_packet.py) và [annotation validator](../../scripts/validate_phase4_annotation.py). D-018 khóa `human_rank`. D-019 dẫn xuất target hồi quy và relevance từ nhãn. Benchmark kết hợp identity, feature, context và nhãn. | [Annotation protocol](../annotation_protocol_v1.md) · [Annotation freeze](../../results/main_annotation/phase4_annotation_freeze_v1.json) · [Annotation CSV](../../results/main_annotation/annotation_v1.csv) · [Derived targets](../../results/main_annotation/phase4_derived_targets_v1.csv) · [Benchmark CSV](../../results/main_benchmark/benchmark_v1.csv) · [Family folds](../../results/main_benchmark/family_fold_manifest_v1.csv) |
| M1 severity và M2 contextual baseline | [M1 evaluator](../../scripts/evaluate_severity_baseline_v1.py) và [M2 evaluator](../../scripts/evaluate_contextual_baseline_v1.py). Cùng benchmark, D-022 severity mapping và chính sách D-025 cho M2. | [D-022 mapping](../../results/main_benchmark/severity_mapping_v1.csv) · [D-025 policy](../../results/main_benchmark/contextual_baseline_policy_v1.json) · [D-024 M1](../../results/main_baselines/severity_baseline_v1_acceptance.json) · [D-027 M2](../../results/main_baselines/contextual_baseline_v1_acceptance.json) |
| M3 RF primary và M4 RF context-only | [RF evaluator](../../scripts/evaluate_random_forest_v1.py) đọc benchmark, severity mapping, preprocessing protocol và family folds. Đánh giá OOF dùng mô hình theo từng fold. | [D-028 protocol](../../results/main_benchmark/random_forest_protocol_v1.json) · [D-030 OOF scores](../../results/main_ml/random_forest_v1_oof_scores.csv) · [Scenario metrics](../../results/main_ml/random_forest_v1_scenario_metrics.csv) · [D-030 acceptance](../../results/main_ml/random_forest_v1_acceptance.json) |
| So sánh và diễn giải | [D-031 evaluator](../../scripts/compare_phase4_methods_v1.py) dùng scenario metrics đã lưu cho các so sánh theo family. [Phase 7 analyzer](../../scripts/analyze_phase7_errors_v1.py) dùng các nguồn đã khóa để tạo robustness và error diagnostics. | [D-033 paired summary](../../results/main_analysis/cross_method_comparison_v1_summary.json) · [D-033 suy luận được chấp nhận](../../results/main_analysis/cross_method_comparison_v1_acceptance.json) · [D-036 diễn giải mô tả được chấp nhận](../../results/main_analysis/phase7_error_analysis_v1_acceptance.json) |

Khi truy một finding, dùng `finding_id` để đối chiếu feature CSV và `(scenario_id, finding_id)` để tra annotation/target. Dùng `scenario_id` của Phase 4 cho bảng context, `family_id` cho folds. Trường scenario bên bảng features giữ namespace của nguồn. [Giải thích identity và join](02_DATASET_FEATURES_GROUND_TRUTH.md)

Để trích bảng luận văn, đọc số liệu từ artifact gắn với từng acceptance. D-030 cung cấp đánh giá OOF, D-033 cung cấp kết luận suy luận, D-036 cung cấp giới hạn diễn giải chẩn đoán. Giới hạn tái lập gồm checkout nguồn/ignored artifacts cần phục hồi, các thiết lập scan lịch sử chưa xác định hết và phạm vi benchmark với 10 families. Raw Tier A hiện lưu cục bộ và có manifest kiểm tra bytes. [Provenance](../dataset_source_provenance.md) · [Ma trận chứng cứ](../phase8_thesis_evidence_matrix_v1.md)

## Workflow vận hành

Điểm vào để **đọc** là [D-037D policy](../../results/main_benchmark/phase8_prototype_policy_v1.json), [D-039 acceptance](../../results/prototype/gate_v1/security_gate_v1_acceptance.json) và [D-040D-F acceptance](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json). Fixture D-040 là đầu vào của Gate. Package D-038 cung cấp mô hình cho scoring sau các kiểm tra trust. Hai nhánh gặp nhau ở vector feature được xác minh.

| Chặng | Entrypoint và dependency | Evidence và nơi kiểm chứng |
|---|---|---|
| Deployment package | [D-038 trainer](../../scripts/train_deployment_model_v1.py) đã tạo pipeline RF full-data từ benchmark, target, severity và preprocessing frozen. [Trust loader](../../scripts/prototype_v1/trust.py) kiểm tra bytes theo path cố định trước deserialize. | [Model artifact](../../results/prototype/model_v1/deployment_model_v1.joblib) · [Metadata](../../results/prototype/model_v1/deployment_model_v1_metadata.json) · [D-038 acceptance](../../results/prototype/model_v1/deployment_model_v1_acceptance.json) |
| Fixture và scanner | [D-039 CLI](../../scripts/run_prototype_gate_v1.py) nhận Terraform root và một tuple context. Tạo snapshot, chạy Terraform init/validate và Checkov, kiểm tra scan/identity rồi tải model đã xác thực. | [D-040B-F fixture acceptance](../../results/prototype/gate_v1/d040_demo_fixture_v1_acceptance.json) · [Terraform/Checkov runner](../../scripts/prototype_v1/terraform_checkov.py) · [Normalizer](../../scripts/prototype_v1/normalization_identity.py) · [Provider readiness](../../results/prototype/gate_v1/d040_provider_readiness_v1.json) |
| Features → raw scores → expected ranks → Gate JSON | [Feature adapter](../../scripts/prototype_v1/feature_adapter.py) tái sử dụng semantics nghiên cứu; D-022 cung cấp severity. RF cho điểm các finding hỗ trợ. [Ranking/Gate/schema](../../scripts/prototype_v1/ranking_gate_schema.py) bảo toàn ties và giữ finding không hỗ trợ với điểm null. | [D-039 contract](../../results/prototype/gate_v1/security_gate_v1_acceptance.json) · [Context A JSON](../../results/prototype/gate_v1/demo_v1/context_dev.json) · [Context B JSON](../../results/prototype/gate_v1/demo_v1/context_prod.json) |
| Evidence demo accepted | D-040 dùng cùng fixture cho A `dev/low/low` và B `prod/high/high`. Hai lượt đều `REVIEW/10`, mỗi lượt 7 failures gồm 4 scored và 3 unsupported. Điểm thay đổi trong khi bốn expected ranks giữ nguyên. | [D-040D-F manifest](../../results/prototype/gate_v1/d040_demo_evidence_v1_manifest.json) · [Archive inventory và 15 logs](../../results/prototype/gate_v1/d040_demo_evidence_v1/) · [D-040D-F acceptance](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json) |

Gate xác định trạng thái dựa trên kết quả xử lý và failed checks. Điểm RF phục vụ sắp thứ tự những finding được hỗ trợ trong scan. D-038 metadata ghi mô hình triển khai không có đánh giá khoa học độc lập. Hai demo outputs là evidence vận hành trên fixture đã khóa. Raw Checkov stdout không được lưu nên không thể đối chiếu lại nguyên bytes của scanner response. Offline replay còn phụ thuộc đúng provider ZIP/config ở ngoài repository. [Prototype architecture](../phase8_prototype_architecture_v1.md) · [Giới hạn demo](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json)

Extended P8 cung cấp coverage chức năng bổ sung. Xem evidence đã lưu và manifest riêng khi cần nói về case matrix. [Test matrix](../../tests/phase8_extended/PHASE8_EXTENDED_TEST_MATRIX.md) · [QA đã lưu](../../results/prototype/phase8_extended_v1/verified_20261114_v1/aggregate_qa.json)

## M5 XGBoost — nhánh khoa học đang chờ review

M5 dùng benchmark, target, predictors và family folds đã khóa để so sánh XGBoost với accepted M3 OOF. Entrypoint [M5 evaluator](../../scripts/evaluate_xgboost_v1.py) và [protocol](../../experiments/m5_xgboost_v1/M5_EXPERIMENT_PROTOCOL.md) thuộc một extension riêng. [Kết quả run chính](../../results/main_ml_extensions/m5_xgboost_v1/run_01/) · [QA lần tái lập](../../results/main_ml_extensions/m5_xgboost_v1/qa_reproduction.json) · [Báo cáo khoa học](../../results/main_ml_extensions/m5_xgboost_v1/review_package/M5_XGBOOST_VS_RANDOM_FOREST_REPORT.md)

Trạng thái hiện tại là **đã thực thi và QA, chờ researcher review/acceptance**. Hai runs đối chiếu tái lập trong môi trường đã ghi nhận. Đọc từng artifact trong đúng phạm vi của M5. D-033 và D-036 vẫn là nguồn cho các kết luận đã chấp nhận trước đó, còn D-038/D-039/D-040 có bộ evidence vận hành riêng. [Research addendum](../../experiments/m5_xgboost_v1/RESEARCH_ADDENDUM.md) · [Trạng thái QA](../../results/main_ml_extensions/m5_xgboost_v1/research_completion_qa.json)

## Kiểm chứng kết quả đã lưu

Các lệnh bên dưới đọc bytes và so với checksum. Chạy từ repository root, trừ hai sidecar JSON demo dùng tên file tương đối trong thư mục chứa chúng. Một sidecar acceptance xác minh bytes của acceptance JSON. Để kiểm tra cả chuỗi, đối chiếu thêm từng path/hash trong acceptance, policy hoặc manifest với file được dẫn.

```bash
sha256sum -c results/main_ml/random_forest_v1_acceptance.sha256
sha256sum -c results/main_analysis/cross_method_comparison_v1_acceptance.sha256
sha256sum -c results/main_analysis/phase7_error_analysis_v1_acceptance.sha256
sha256sum -c results/prototype/model_v1/deployment_model_v1.sha256
sha256sum -c results/prototype/model_v1/deployment_model_v1_acceptance.sha256
sha256sum -c results/prototype/gate_v1/security_gate_v1_acceptance.sha256
sha256sum -c results/prototype/gate_v1/d040_demo_fixture_v1_acceptance.sha256
sha256sum -c results/prototype/gate_v1/d040_demo_evidence_v1_manifest.json.sha256
sha256sum -c results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json.sha256
(cd results/prototype/gate_v1/demo_v1 && sha256sum -c context_dev.json.sha256 context_prod.json.sha256)
sha256sum -c experiments/m5_xgboost_v1/protocol.sha256
sha256sum -c results/main_ml_extensions/m5_xgboost_v1/final_package.sha256
```

Evidence trùng checksum có giá trị xác minh snapshot hiện có. Khả năng dựng lại toàn bộ lịch sử từ Git và môi trường sạch vẫn **PARTIAL**. Các entrypoint ở trên phục vụ việc đọc source, provenance và contracts. Tài liệu điều hướng không cấp quyền chạy lại experiment, chạy demo hay ghi đè output.
