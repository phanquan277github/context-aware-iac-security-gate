# 06 — Tự học và chuẩn bị bảo vệ

[Trước](05_SOURCE_CODE_MAP.md) · [Bắt đầu](00_START_HERE.md) · [Evidence index](EVIDENCE_INDEX.md)

## Ba độ dài giải thích

### 30 giây

Tôi nghiên cứu cách ưu tiên sửa các security findings của Terraform do GenAI tạo. Tôi kết hợp severity với context có evidence và so sánh deterministic rule với Random Forest theo ground truth xếp hạng của researcher. Benchmark có300 findings,40 scenarios,10 source families, đánh giá bằng family-separated OOF. RF có NDCG@3 cao hơn descriptive nhưng không CORE comparison nào significant sau Holm. Prototype chứng minh workflow scan–rank–report, không chứng minh production security hoặc model generalization mới. Nguồn: [D-030](../../results/main_ml/random_forest_v1_summary.json), [D-033](../../results/main_analysis/cross_method_comparison_v1_summary.json).

### 3 phút

1. **Vấn đề:** severity giống nhau có thể che mất khác biệt context; scanner vẫn chịu trách nhiệm phát hiện, nghiên cứu chỉ ưu tiên remediation.
2. **Dữ liệu:** từ240 GenIaC candidates đến109 Tier A,1,706 failed findings,369 research-scope features; benchmark cuối300/40/10. Context được assigned có kiểm soát, không gán nhầm thành runtime facts.
3. **Nhãn:** researcher adjudicate unique human_rank trong scenario qua packet tránh model/severity leakage; relevance và y là transforms freeze sau annotation.
4. **Methods:** M1 severity-only; M2 frozen context formula; M3 primary RF severity+context; M4 context-only ablation. Family là split group, finding là observation, scenario là ranking/metric unit.
5. **Kết quả:** M3 NDCG3 tăng descriptive; M2 thấp hơn M1; M4 cao hơn nhưng vẫn secondary. Holm không significant, không tuyên bố ML vượt baseline chắc chắn.
6. **Prototype:** full-data RF riêng, trusted package, actual A/B scan/predict; REVIEW vì còn failed findings. Không đổi scientific metric bằng demo.

Nguồn theo thứ tự: [dữ liệu](02_DATASET_FEATURES_GROUND_TRUTH.md), [phương pháp](03_METHODS_ML_AND_EVALUATION.md), [demo](04_PROTOTYPE_GATE_AND_REPRODUCTION.md).

### 10 phút

- Phút0–1: nêu research question và phạm vi AWS Terraform/10 rules; không gọi mọi IaC đã cover.
- Phút1–3: mở finding `4cbd8fac…` trong [walkthrough](01_ARCHITECTURE_AND_DATA_FLOW.md), đi từ `.tf`/source hash đến `logging_missing`, giải thích absence chỉ trong candidate scope.
- Phút3–4: mở [annotation freeze](../../results/main_annotation/phase4_annotation_freeze_v1.json), giải thích AI-assisted adjudication, rank/relevance/y khác nhau.
- Phút4–6: mở [fold manifest](../../results/main_benchmark/family_fold_manifest_v1.csv), trình bày allowlist predictors, RF params, held-out family và ties.
- Phút6–8: trình bày bảng metrics và CORE stats; giải thích vì sao CI và Holm không nên trộn; nói cả negative result M2.
- Phút8–9: mở hai [demo JSON](../../results/prototype/gate_v1/demo_v1/), chỉ rõ scores đổi nhưng ranks/gate không đổi.
- Phút9–10: giới hạn10families, annotation, static semantics, post-result formal statistics, raw demo archive gap; kết thúc bằng đóng góp có evidence, không lời hứa production.

## 30 câu hỏi bảo vệ

| # | Câu hỏi | Trả lời ngắn và bằng chứng |
|---:|---|---|
| 1 | Vì sao cần context? | Severity chung không biểu diễn đầy đủ scenario; hypothesis được kiểm bằng M1/M2/M3, không giả định đúng từ đầu. [THESIS](../THESIS_CONTEXT.md), RQ2/RQ3 và normative D-036 |
| 2 | Vì sao ranking thay vì binary risk label? | Mục tiêu là ưu tiên remediation trong tập findings của scenario; human_rank là authoritative label. [annotation protocol](../annotation_protocol_v1.md) |
| 3 | Tại sao không fix tất cả cùng lúc? | Ranking mô hình hóa thứ tự trong nguồn lực review hữu hạn; không khuyến nghị bỏ các finding rank thấp. [D-019 target](../../results/main_annotation/phase4_derived_targets_v1.json) |
| 4 | ML có thật sự cần không? | Chưa establish necessity; có deterministic baseline để kiểm giá trị thêm. M3 tăng descriptive so M2 nhưng CORE-02 Holm=.24609375. [stats](../../results/main_analysis/cross_method_comparison_v1_summary.json) |
| 5 | p không significant thì đề tài thất bại? | Không; pipeline, benchmark và negative/no-significant results vẫn là evidence. Không significant không chứng minh equivalence. [D-036 acceptance](../../results/main_analysis/phase7_error_analysis_v1_acceptance.json) |
| 6 | Vì sao M4 không làm primary? | M4 được định nghĩa ablation trước kết quả; đổi primary sau nhìn score là selection bias. [RF protocol](../../results/main_benchmark/random_forest_protocol_v1.json) |
| 7 | D-038 có generalize không? | Không có independent evaluation cho full-data package; scientific estimate là D-030 OOF. [metadata](../../results/prototype/model_v1/deployment_model_v1_metadata.json) |
| 8 | Gate được test như thế nào? | D-039 ghi176 prototype +36 semantic tests; D-040 actual fixture/hai contexts bổ sung integration. Mock/real phân tách ở [chương04](04_PROTOTYPE_GATE_AND_REPRODUCTION.md) |
| 9 | Dữ liệu có đủ độc lập không? | Group theo10source families giảm leakage; không bảo đảm template giữa tasks độc lập hoàn toàn. [folds](../../results/main_benchmark/family_fold_manifest_v1.csv) |
| 10 | Finding/scenario/family khác gì? | Finding=ML row; scenario=ranking/evaluation unit; family=split/inference cluster. [benchmark join contract](../../results/main_benchmark/benchmark_v1.json) |
| 11 | 1,706 và300 có mâu thuẫn? | 1,706 raw failed findings,369 approved-scope,300 benchmark sau artifact selection. [corpus/features](02_DATASET_FEATURES_GROUND_TRUTH.md) |
| 12 | Context có phải business facts thật? | Không;8controlled profiles assigned trước annotation,5artifacts/profile. [context assignment](../../dataset/main/context/phase4_scenario_context_v1.csv) |
| 13 | Ground truth có phải expert consensus? | Không; AI-assisted researcher-adjudicated, phải công khai giới hạn single-researcher. [freeze](../../results/main_annotation/phase4_annotation_freeze_v1.json) |
| 14 | Blind annotation nghĩa gì ở đây? | Packet tránh severity/model/feature-vector/fold/generator; vẫn có source/context cần đánh giá. [packet](../../results/main_annotation/annotation_packet_v1.csv), [workflow](../annotation_workflow_v1.md) |
| 15 | Nhãn và y khác gì? | human_rank là nhãn gốc; y=(N-rank)/(N-1) để regress; relevance3/2/1/0 cho NDCG. [target manifest](../../results/main_annotation/phase4_derived_targets_v1.json) |
| 16 | RF score có là xác suất rủi ro? | Không, là prediction của normalized within-scenario priority target; không calibrated exploit probability. [trainer target_metadata](../../scripts/train_deployment_model_v1.py) |
| 17 | Vì sao NDCG@3 primary? | Contract tập trung top remediation priorities; grade mapping freeze trước ML, không chọn k vì tốt. [severity evaluation protocol](../../results/main_benchmark/severity_evaluation_protocol_v1.json) |
| 18 | Scenario có4findings được NDCG@5 không? | Không, eligibility N≥k; chỉ20scenarios eligible@5. [scenario_metrics](../../scripts/evaluate_severity_baseline_v1.py) |
| 19 | Ties có lợi giả cho baseline không? | Tie-aware expected DCG dùng kỳ vọng gain, không ground-truth sort; constant Spearman undefined. [metric tests](../../scripts/test_evaluate_severity_baseline_v1.py) |
| 20 | Checkov không severity thì M1 lấy đâu? | Study-defined frozen rule mapping; raw severity vẫn blank, không fabricate native metadata. [severity mapping](../../results/main_benchmark/severity_mapping_v1.csv) |
| 21 | Unknown và NA có giống missing không? | Unknown applicable thiếu static proof; NA matrix xác định không meaningful. Lỗi parser không được đổi thành unknown. [evidence contract](../../dataset/main/context/feature_evidence_contract.yaml) |
| 22 | Resource=* có luôn privilege3? | Không; D-008 privilege theo Effect/Action, resource breadth tách ở wildcard_resource. [taxonomy](../../dataset/main/context/iam_action_capability_taxonomy.yaml) |
| 23 | AES256 có nghĩa unencrypted? | Không; CKV_AWS_145 đo control KMS-based default encryption chưa đáp ứng. [feature definition](../../dataset/main/context/feature_definitions.yaml) |
| 24 | Egress Internet có chứng minh inbound public? | Không; D-011 giữ direction và applicability, không suy workload attachment/runtime defaults. [inline_egress_decision](../../scripts/context_evidence.py) |
| 25 | VPC khác có flow log thì finding này hết lỗi? | Không; phải resolve vpc_id tới affected VPC. [flow-log regression](../../scripts/test_vpc_flow_log.py) |
| 26 | Vì sao không dùng40independent paired samples? | Nhiều scenarios chung source family; D-033 sign theo10families. [exact_family_permutation](../../scripts/compare_phase4_methods_v1.py) |
| 27 | CI CORE-01 không chứa0 sao Holm không significant? | Bootstrap CI descriptive và adjusted hypothesis test khác procedure; không chọn cái thuận lợi hơn. [stats summary](../../results/main_analysis/cross_method_comparison_v1_summary.json) |
| 28 | Prod phải tăng mọi score? | RF không monotonic constrained; D-040 ba score giảm,một tăng,ranks không đổi. [prod JSON](../../results/prototype/gate_v1/demo_v1/context_prod.json), [dev JSON](../../results/prototype/gate_v1/demo_v1/context_dev.json) |
| 29 | PASS gate có bảo đảm secure? | Không, chỉ complete pipeline không failed findings; REVIEW do presence, không RF threshold. [gate_status](../../scripts/prototype_v1/ranking_gate_schema.py) |
| 30 | Tái lập fresh clone đã đủ chưa? | Nhiều accepted artifacts untracked, provider mirror ngoài repo, raw demo stdout thiếu; cần quản lý provenance/package riêng, không claim một clone HEAD đủ. [EVIDENCE_INDEX](EVIDENCE_INDEX.md) |

## Ba walkthrough thực hành có evidence

### A. Finding → nhãn → OOF: P4V1-S001

Mở [source main.tf](../../dataset/main/corpus/geniac_tier_a/simple__gpt-5__aws-tf-005/main.tf) lines47–56, tìm ID `4cbd8fac538d3c0943212e9afbadfd77ca45011443845a9bac09b5e6e84581c7` trong [features](../../results/main_context_features/features_v1.csv), [annotation](../../results/main_annotation/annotation_v1.csv), [OOF](../../results/main_ml/random_forest_v1_oof_scores.csv). Tự giải thích vì sao logging_missing=yes có evidence nhưng human_rank=4, rồi tính y=0. Đây là ví dụ có đầy đủ research lineage; [chương01](01_ARCHITECTURE_AND_DATA_FLOW.md) ghi số đối chiếu.

### B. Cùng VPC demo, context đổi nhưng gate giữ nguyên

Mở [demo Terraform](../../demo/terraform_v1/main.tf), tìm `aws_vpc.demo`; join [dev](../../results/prototype/gate_v1/demo_v1/context_dev.json) với [prod](../../results/prototype/gate_v1/demo_v1/context_prod.json) bằng ID `2be1a92a47c98d71dc22d7dc7c3aee95c98326077112fb0443018b283ea5530d`. Score .009356597052396097→.10570904798988472; rank4→4; REVIEW10→REVIEW10. Giải thích score sensitivity khác ranking sensitivity; không đem kết quả này làm NDCG.

### C. Negative result phải giữ nguyên

Mở [CORE summary](../../results/main_analysis/cross_method_comparison_v1_summary.json) và [D-036 acceptance](../../results/main_analysis/phase7_error_analysis_v1_acceptance.json). CORE-01 delta−.11932179794829716, Holm .17578125; M2 harmful order-change39/40 theo diagnostic definition. Hãy trình bày một đoạn bảo vệ không dùng hai câu sai “context vô dụng” và “M1 statistically superior”.

## 18 câu tự kiểm tra

1. Có bao nhiêu raw findings, scope findings, benchmark findings? Chúng khác nhau ở phép chọn nào?
2. `scenario_id` trong raw/features có cùng nghĩa benchmark không?
3. Vì sao exact upstream task dùng làm family, không grouping theo resource type?
4. Một finding có mấy OOF predictions cho mỗi configuration?
5. Fold4 giữ lại những families nào, có bao nhiêu findings?
6. Feature nào matrix cho CKV_AWS_117 ngoài resource_role?
7. Tại sao unknown count không bao gồm NA?
8. Resource wildcard có thể đồng thời privilege1 không? Cần Action evidence gì?
9. Flow log cho VPC khác được ghi trong absence proof như thế nào?
10. Phân biệt missing KMS control và bucket không encryption.
11. Tự tính y khi N=7,rank3; relevance bằng bao nhiêu?
12. Tại sao IDs/check_id/human_rank không vào RF predictor allowlist?
13. Tại sao NDCG@5 và Spearman của M1 có eligibility khác NDCG@3?
14. Điểm M4 cao hơn cho phép đổi tên primary không?
15. Bootstrap CI và Holm-adjusted p-value có cùng decision role không?
16. D-038 metadata có field nào ngăn hiểu nhầm scientific evaluation?
17. `unsupported_findings` chứa unscorable case khác unsupported rule ở điểm nào?
18. Raw scanner stdout của D-040 có được giữ đủ để replay normalization độc lập không?

Mini exercise chỉ đọc: mở CSV bằng `csv.DictReader`, filter theo exact finding_id/scenario_id, in columns cần kiểm; không ghi CSV. Dùng đoạn kiểm JSON/checksum ở [chương04](04_PROTOTYPE_GATE_AND_REPRODUCTION.md) trước khi đọc demo. Đáp án đối chiếu cho câu11: y=4/6, relevance=1; câu5: aws-tf-003 + aws-tf-005,50findings. Đừng dùng một finding đơn lẻ để tính scenario NDCG.

`KNOWN_LIMITATION`: những ví dụ trên là minh họa từ frozen artifacts, không independent replication mới. Khi trả lời ngoài scope bằng chứng, nói `NOT_VERIFIED` và chỉ ra artifact/test còn thiếu thay vì suy từ tên hàm hoặc design diagram.
