# Bắt đầu ở đây — hiểu dự án trong 10 phút

Đây là tài liệu **as-built**, đối chiếu repository ngày 2026-10-12 tại HEAD `525ac03cf3692fe386bf740c7cb41e2644909c43` **cộng working tree hiện hữu**. Nhiều artifact đã accepted nhưng chưa được Git-track; HEAD một mình không tái tạo được checkpoint này. Bộ hướng dẫn không thay thế methodology hoặc quyết định đã freeze.

## Bài toán → hệ thống → bằng chứng

Scanner phát hiện nhiều misconfiguration nhưng severity chung không trả lời đầy đủ “trong scenario này nên sửa finding nào trước?”. Dự án nhận Terraform do GenAI tạo, Checkov findings và ba thuộc tính context được kiểm soát; trích chín contextual features có evidence; so sánh ranking severity-only, contextual rule và Random Forest với thứ tự ưu tiên do researcher adjudicate. Output khoa học là OOF scores, ranking metrics và paired statistics; output thực hành là CLI/JSON liệt kê findings, điểm ưu tiên và trạng thái gate. **Scanner tìm vấn đề; extractor mô tả context; con người tạo ground truth; RF dự đoán thứ tự tương đối; gate quản lý kết quả chạy.** Chúng không thay thế nhau.

`IMPLEMENTED`: chuỗi thực nghiệm chính dùng **AWS Terraform HCL từ GenIaC-SecBench**, một Checkov version và mười rule đã chọn. Tên đề tài nói IaC rộng hơn nhưng kết quả không chứng minh cho mọi cloud, định dạng IaC, scanner hoặc model sinh mã. Có 240 candidate trong manifest, 109 Tier A; 1,706 failed findings chuẩn hóa; 369 finding research-scope; benchmark cuối 300 finding/40 contextual scenarios/10 families. Xem [dữ liệu](02_DATASET_FEATURES_GROUND_TRUTH.md).

Giá trị của công trình nằm ở pipeline có provenance, phân biệt applicability/uncertainty, ground truth theo scenario, family-separated evaluation và so sánh trực tiếp với baseline. Đây là đóng góp thực nghiệm trong phạm vi benchmark, không phải tuyên bố đầu tiên trên thế giới về context-aware security ranking.

`IMPLEMENTED`: NDCG@3 macro của M1/M2/M3/M4 lần lượt là **0.6868145556231458 / 0.5674927576748485 / 0.726061026196233 / 0.7568859420745636**, theo summary gốc. **Không có CORE comparison nào significant sau Holm.** M4 là ablation; không nâng thành primary vì điểm cao hơn. Xem [phương pháp và kết quả](03_METHODS_ML_AND_EVALUATION.md).

`KNOWN_LIMITATION`: điểm học từ remediation-priority ground truth, không phải xác suất exploit hoặc thiệt hại thực tế. Annotation là AI-assisted, researcher-adjudicated, không phải nhiều chuyên gia độc lập. Mẫu chỉ có 10 families; static evidence không chứng minh runtime cloud state. Prototype accepted là demonstration, không phải production enforcement.

## P0–P8: trạng thái as-built

Exit criteria dưới đây tóm tắt checkpoint accepted, không thêm tiêu chí nghiên cứu mới. Tên file kế hoạch cũ có thể khác artifact thật.

| Phase | Exit criterion | Deliverable thật / trạng thái | Decision và bằng chứng |
|---|---|---|---|
| P0 — design | Scope, identity, feature/evidence contract rõ | `IMPLEMENTED`: specification/config | D-003, D-007–D-014; [THESIS_CONTEXT](../THESIS_CONTEXT.md), [DECISIONS](../DECISIONS.md), [context config](../../dataset/main/context/) |
| P1 — corpus | Candidate phân tier, có source lineage | `IMPLEMENTED`: manifest 240; Tier A 109 | [provenance](../dataset_source_provenance.md), [manifest](../../dataset/main/manifests/geniac_corpus_manifest.csv) |
| P2 — scan | Scan metadata, stable finding ID, scope filter | `IMPLEMENTED`: 1,706 → 369 | [run metadata](../../results/security_scans/checkov/geniac_tier_a/run_metadata.json), [scope](../../dataset/main/research_scope/research_scope_findings.csv) |
| P3 — features | Feature/evidence acceptance trước downstream use | `IMPLEMENTED`: 369-row features | D-007–D-012; [CURRENT_STATE](../CURRENT_STATE.md), [features](../../results/main_context_features/features_v1.csv) |
| P4 — labels | Annotation, target, benchmark, split freeze | `IMPLEMENTED`: 300/40/10; five folds | D-013–D-021; [annotation freeze](../../results/main_annotation/phase4_annotation_freeze_v1.json), [benchmark](../../results/main_benchmark/benchmark_v1.json), [folds](../../results/main_benchmark/family_fold_manifest_v1.csv) |
| P5 — baselines | Frozen scores và metric outputs | `IMPLEMENTED`: M1/M2 | D-022–D-027; [severity acceptance](../../results/main_baselines/severity_baseline_v1_acceptance.json), [context acceptance](../../results/main_baselines/contextual_baseline_v1_acceptance.json) |
| P6 — RF | Một OOF prediction/finding/config, tách family | `IMPLEMENTED`: M3 primary, M4 ablation | D-028–D-030; [RF acceptance](../../results/main_ml/random_forest_v1_acceptance.json) |
| P7 — analysis | Paired statistics và interpretation accepted | `IMPLEMENTED`: không CORE significance sau Holm | D-033, D-036; [stats acceptance](../../results/main_analysis/cross_method_comparison_v1_acceptance.json), [diagnostic acceptance](../../results/main_analysis/phase7_error_analysis_v1_acceptance.json) |
| P8 — prototype | Trusted package + CLI + actual A/B | `IMPLEMENTED`: D-038/D-039/D-040 | [model acceptance](../../results/prototype/model_v1/deployment_model_v1_acceptance.json), [gate acceptance](../../results/prototype/gate_v1/security_gate_v1_acceptance.json), [demo acceptance](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json) |

## Luồng đọc sáu chương

1. [01 — Architecture/data flow](01_ARCHITECTURE_AND_DATA_FLOW.md): theo một finding thật xuyên pipeline.
2. [02 — Dataset/features/ground truth](02_DATASET_FEATURES_GROUND_TRUTH.md): hiểu mẫu, context, nhãn và identity.
3. [03 — Methods/evaluation](03_METHODS_ML_AND_EVALUATION.md): model, metrics, kết luận được phép.
4. [04 — Prototype/reproduction](04_PROTOTYPE_GATE_AND_REPRODUCTION.md): đọc demo trước khi tự chạy.
5. [05 — Source map](05_SOURCE_CODE_MAP.md): mở code theo call flow.
6. [06 — Defense/self-study](06_DEFENSE_AND_SELF_STUDY.md): luyện trình bày và kiểm tra hiểu biết.

Dùng [EVIDENCE_INDEX](EVIDENCE_INDEX.md) để truy claim về nguồn, snapshot và caveat. `IMPLEMENTED` nghĩa có code/artifact được đối chiếu, **không đồng nghĩa task tài liệu chạy lại mọi test**. `DESIGNED_ONLY`: có thiết kế nhưng chưa có bằng chứng thực thi tương ứng. `NOT_VERIFIED`: chưa kiểm chứng. `KNOWN_LIMITATION`: giới hạn phải giữ khi diễn giải.

## Quy tắc đọc nguồn

[AGENTS](../../AGENTS.md) quy định: **THESIS_CONTEXT → DECISIONS → CURRENT_STATE → PROJECT_RULES → code/output/lịch sử**. Đọc normative/finalized sections, không lấy “Editorial Planning Notes — Non-Normative” làm methodology. `research_protocol_amendment_v2.2.md` là lịch sử nếu không được bảo lưu rõ.

Phần đầu CURRENT_STATE còn mô tả D-040 chưa chạy; phần cuối D-040D–F và acceptance ghi accepted. Các cờ `experiment_status=false` trong benchmark manifest là trạng thái lúc freeze P4, không phải cuối P8. Hướng dẫn ghi nhận sự lệch thời điểm này, không sửa tài liệu gốc.
