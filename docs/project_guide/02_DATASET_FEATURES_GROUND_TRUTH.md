# 02 — Dataset, features và ground truth

[Trước](01_ARCHITECTURE_AND_DATA_FLOW.md) · [Tiếp](03_METHODS_ML_AND_EVALUATION.md) · [Evidence index](EVIDENCE_INDEX.md)

## Corpus không đồng nghĩa benchmark

`IMPLEMENTED` — đếm lại CSV hiện tại, không lấy số dự kiến làm số đạt được:

| Tầng | Quy mô thực | Nguồn |
|---|---|---|
| Source inventory | 240 candidates; 20 source tasks | [GenIaC manifest](../../dataset/main/manifests/geniac_corpus_manifest.csv) |
| Tiers | 109 TIER_A_CLEAN; 60 TIER_B_ANALYZABLE_WITH_ERRORS; 36 WRONG_FORMAT; 33 MALFORMED_HCL; 2 NON_ACTIONABLE_HCL | `corpus_tier`; chỉ 109 `include_main_evaluation=True` |
| Scanner corpus | 109 scans; 1,706 unique failed finding IDs; 107 candidates có failed findings; 146 rules | [scan metadata](../../results/security_scans/checkov/geniac_tier_a/run_metadata.json), [normalized CSV](../../dataset/main/findings/geniac_tier_a_checkov.csv) |
| Research-scope features | 369 unique findings; 81 candidates; 14 source tasks; 10 rules | [features_v1.csv](../../results/main_context_features/features_v1.csv) |
| Contextual benchmark | 300 unique findings; 40 artifacts/candidates; 40 scenarios; 10 families; 9 resource types; 10 rules | [benchmark_v1.csv](../../results/main_benchmark/benchmark_v1.csv) |
| Main feature cells | 3,321 = 1,031 applicable + 2,290 NA; trong applicable có 216 unknown | Chín cột finding-context trong features_v1 |
| Benchmark feature cells | 2,700 = 870 applicable + 1,830 NA; trong applicable có 184 unknown | Chín cột tương ứng trong benchmark |

Hai candidates không có failed findings giải thích vì sao 109 scans nhưng 107 candidate IDs trong failed-finding table; không coi đó là missing scan.

Source được ghi trong [dataset_source_provenance](../dataset_source_provenance.md): `https://huggingface.co/datasets/AnimeshShaw/GenIaC-SecBench`, observed revision `a9f0b979176e9127aa60c8e8197d03d9fffdda58`. Đây là provenance đã ghi nhận của snapshot; manifest `artifact_path`/`sha256` mới là phép đối chiếu từng artifact. Không dùng Git revision của project làm revision dataset. License/provenance từng seed và immutable archive của raw scans còn giới hạn; xem chính tài liệu provenance, không gán thêm license bằng suy đoán.

### Distribution các rule thực dùng

| Rule | Main features | Benchmark | Feature ngoài resource_role |
|---|---:|---:|---|
| CKV_AWS_130 | 87 | 76 | internet_exposure, reachability, public_access |
| CKV_AWS_382 | 83 | 81 | reachability |
| CKV2_AWS_11 | 55 | 43 | logging_missing |
| CKV_AWS_145 | 30 | 12 | encryption_missing |
| CKV2_AWS_6 | 26 | 12 | public_access |
| CKV_AWS_355 | 21 | 19 | privilege_impact, wildcard_resource |
| CKV_AWS_260 | 21 | 21 | internet_exposure, reachability, public_access |
| CKV_AWS_290 | 18 | 16 | privilege_impact, wildcard_action, wildcard_resource |
| CKV_AWS_38 | 16 | 15 | internet_exposure, reachability, public_access |
| CKV_AWS_117 | 12 | 5 | Không thêm feature ngoài resource_role |

Nguồn applicability: [rule_context_applicability.csv](../../dataset/main/context/rule_context_applicability.csv), không suy applicability từ tên rule hoặc từ feature đang có value.

## Identity và chống leakage

```text
source_id → upstream source_task_id → family_id
    → artifact_id (= candidate ở benchmark này)
    → scenario_id (artifact + assigned controlled context)
    → finding_id
```

D-013/D-014: family là exact upstream task, không merge task simple/complex chỉ vì có suffix hoặc chủ đề giống nhau. Tất cả artifacts từ cùng task phải ở cùng evaluation fold. Source `scenario_id` cũ của features được giữ thành `source_scenario_id`; scenario benchmark là `P4V1-Sxxx`. Không join hai trường này vì tên gần giống.

Research normalizer [stable identities](../../scripts/normalize_geniac_checkov_findings.py) dùng candidate/check/resource/path/line-range cho finding ID; benchmark join features/metadata one-to-one bằng finding_id, context many-to-one bằng scenario_id ([join_contract](../../results/main_benchmark/benchmark_v1.json)). Không dùng human_rank, context profile hoặc model prediction làm finding identity.

Operational logical matching: [normalization_identity.py](../../scripts/prototype_v1/normalization_identity.py), `assign_finding_ids`, dùng check/resource identity/relative path/span, phân biệt duplicate bằng scanner-evidence digest; duplicate không phân biệt được là lỗi. Artifact hash giữ nguyên giữa A/B, context ID thay đổi. **Không join research và demo bằng resource label giống nhau.**

`KNOWN_LIMITATION`: family grouping bảo vệ chia split theo nguồn task đã biết, không chứng minh mọi template hoặc ý tưởng giữa hai task hoàn toàn độc lập. SHA kiểm byte identity, không phát hiện toàn bộ semantic duplicates.

## Schema thật cần biết

[Feature CSV](../../results/main_context_features/features_v1.csv) có 25 cột: identities `finding_id,candidate_id,scenario_id,check_id,check_name,resource,resource_type,source_path,line_start,line_end,evaluated_keys`; chín feature bên dưới; `feature_extraction_status,schema_validation_errors,applicable_unknown_count,applicable_unknown_features,feature_evidence`.

[Benchmark](../../results/main_benchmark/benchmark_v1.csv) có **43 cột**, theo thứ tự hiện tại:

```text
scenario_id,finding_id,finding_display_order,family_id,source_id,
source_task_id,source_scenario_id,artifact_id,candidate_id,context_profile_id,
check_id,check_name,resource_type,resource,source_path,line_start,line_end,
scanner_severity_raw,environment,asset_criticality,data_sensitivity,
internet_exposure,reachability,privilege_impact,resource_role,public_access,
wildcard_action,wildcard_resource,encryption_missing,logging_missing,
feature_extraction_status,applicable_unknown_count,applicable_unknown_features,
human_rank,scenario_size,relevance_grade,priority_target_norm,
annotation_freeze_id,annotation_sha256,context_assignment_version,
feature_spec_version,frozen_features_sha256,benchmark_freeze_id
```

Feature evidence JSON không copy vào benchmark; trace về frozen feature CSV bằng finding_id/hash. Metadata/IDs dùng join, grouping và audit, không đưa thẳng vào predictor matrix.

## Từng predictor thực dùng

Contract: [schema 1.1](../../dataset/main/context/context_schema.yaml), [feature definitions](../../dataset/main/context/feature_definitions.yaml), [Evidence v1](../../dataset/main/context/feature_evidence_contract.yaml). `B` dưới đây là domain `yes/no/unknown/not_applicable`. Trong RF, cả feature ordinal cũng được one-hot theo fixed domains; “ordinal trong semantics” không đồng nghĩa numeric encoding trong model.

| Feature / kiểu / domain | Ý nghĩa, applicability và proof | Unknown/NA policy | Code / regression coverage |
|---|---|---|---|
| environment — categorical dev/prod | Controlled scenario context, mọi benchmark row | Không missing/unknown; không đo deployment thật | [allocate_profiles](../../scripts/build_phase4_scenario_context.py), [context tests](../../scripts/test_phase4_scenario_context.py) |
| asset_criticality — ordinal low/high | Business criticality được assigned trước annotation | Như trên; không suy từ resource_role | Cùng allocator/tests |
| data_sensitivity — ordinal low/high | Sensitivity của controlled workload | Như trên | Cùng allocator/tests |
| internet_exposure — categorical B | Direct inbound exposure; rules130/260/38; direction, affected boundary, endpoint/path facts | Thiếu proof→unknown, không suy từ missing prevention/egress; matrix false→NA | [facts_for_rule](../../scripts/context_evidence.py), [subnet](../../scripts/test_subnet_standalone_route.py), [EKS tests](../../scripts/test_eks_public_endpoint.py) |
| reachability — categorical internal/internet/unknown/NA | Network path/capability; rules130/260/38/382; giữ direction, association, routes hoặc egress/endpoint | Không biến Internet egress thành inbound; unresolved path→unknown | `subnet_internet_route`, `inline_egress_decision`; [egress tests](../../scripts/test_inline_egress_d011.py) |
| privilege_impact — ordinal 0/1/2/3/unknown/NA | D-008 potential capability của selected IAM statement; rules290/355. 0=Deny;1=observation;2=mutation;3=privilege administration/delegation/unrestricted authorization | Effect/Action chưa resolve hoặc Action chưa classify→unknown; resource breadth không nâng level; resolved level3 có thể bảo toàn với unresolved phần còn lại | [classify_privilege_impact](../../scripts/extract_finding_context_features.py), [privilege tests](../../scripts/test_extract_finding_context_features_privilege.py) |
| resource_role — categorical identity/primary_data/logging/network/compute/other | Mọi in-scope finding; exact resource_type lookup d010-v1 | Empty/unmapped type là failure, không implicit other/prefix | `infer_resource_role`; [role tests](../../scripts/test_extract_finding_context_features_resource_role.py) |
| public_access — categorical B | Rules130/260/38/CKV2_AWS_6; objective access config. S3 theo D-012, không missing PAB⇒public | Evidence chưa đủ→unknown; resource relationship và access controls phải trace | `s3_public_access_decision`, `eks_public_endpoint_decision`; [S3 tests](../../scripts/test_s3_public_access_d012.py) |
| wildcard_action — categorical B | CKV_AWS_290; wildcard syntax trong Checkov-relevant statement, không “list dài” | Không chọn được statement→unknown, không whole-policy fallback | `analyze_iam_statement`; [statement tests](../../scripts/test_extract_finding_context_features_iam_statement.py) |
| wildcard_resource — categorical B | Rules290/355; Resource=* hoặc wildcard ARN của selected statement | Reference unresolved không thành no | `analyze_iam_statement`; [Resource tests](../../scripts/test_extract_finding_context_features_iam_resource.py) |
| encryption_missing — categorical B | CKV_AWS_145; **KMS-based default encryption** chưa đáp ứng; linked/inline bucket-specific control/inventory | AES256 có encryption nhưng thiếu control KMS; unresolved không fabricate absence; parser failure phải báo | `s3_kms_control_decision`; [KMS tests](../../scripts/test_s3_kms_control.py) |
| logging_missing — categorical B | CKV2_AWS_11; thiếu VPC Flow Logging cho affected VPC trong candidate scope | Flow log của VPC khác không phủ VPC này; relation unresolved không đủ proof absence | `vpc_flow_log_decision`; [flow-log tests](../../scripts/test_vpc_flow_log.py) |
| severity_numeric — numeric 1–4 | Chỉ M1/M3 dùng severity mapping study-defined theo rule; không gán ngược vào scanner severity | Rule ngoài mapping không đoán; thực tế benchmark chỉ 2 và3 | [severity mapping](../../results/main_benchmark/severity_mapping_v1.csv); [baseline tests](../../scripts/test_evaluate_severity_baseline_v1.py) |

M3 dùng 12 contextual predictors + severity=13; M4 bỏ severity=12. Không dùng `check_id` như predictor; chỉ lookup severity. M2 dùng predicates theo công thức riêng, không dùng resource_role như mức độ rủi ro.

Evidence v1 gồm `provenance`, `features`, `not_applicable`: finding/source SHA/span, scanner/evaluated_keys, matrix hash; mỗi applicable feature có value/status/object/scope/method/version/facts/source_refs. Unknown phải có attempted + approved reason code/detail. NA chỉ cần rule/feature/matrix provenance, không bịa Terraform proof. [General validator](../../scripts/validate_finding_context_features.py) kiểm structural/domain/applicability/references; [evidence validator](../../scripts/validate_context_evidence.py) tái dựng nhiều facts từ source. Shared parser/builder không phải oracle độc lập chứng minh mọi semantics; manual acceptance vẫn có vai trò.

## Annotation, relevance và target

D-015: 8 profiles dev/prod × low/high × low/high, mỗi profile 5 artifacts; mỗi artifact có **một** contextual scenario trong primary benchmark. Đây không phải 8 bản sao finding cho training. Selection theo finding density được xác định trước labels/results, không bỏ finding khó để tăng metric.

D-016/D-017: [annotation protocol](../annotation_protocol_v1.md), [workflow](../annotation_workflow_v1.md), [blind packet](../../results/main_annotation/annotation_packet_v1.csv) cho researcher xếp remediation priority trong scenario. Packet tránh severity, extracted feature vector, model scores/folds và generator identity; cho phép source/finding facts và business context cần để adjudicate. Rank cuối unique 1..N, có rationale/confidence/annotator/timestamp. Ground truth được mô tả đúng là **AI-assisted, researcher-adjudicated**; không claim independent multi-rater agreement.

Review v2 xem lại sáu scenarios S002/S009/S014/S019/S032/S038; 99 ranks thay đổi trước freeze. [Freeze D-018](../../results/main_annotation/phase4_annotation_freeze_v1.json) timestamp `2026-10-05T16:03:32Z`, SHA annotation `ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d`. QA cuối 0 structural/rationale conflicts; 13 rank3/4-cutoff flags reviewed: 4 có semantic distinction, 9 forced/weak tiebreak. Không sửa rank sau khi thấy performance.

| Đại lượng | Contract | Vai trò |
|---|---|---|
| human_rank | Unique integer 1..N, 1 ưu tiên cao nhất | Nhãn gốc do researcher adjudicate |
| relevance_grade | Rank1→3, rank2→2, rank3→1, rank4+→0 | Gain của NDCG, không predictor |
| priority_target_norm | `(N-human_rank)/(N-1)` với N>1 | Continuous target y của regressor |
| predicted score | RF output trên predictor vector | Không phải human rank hoặc calibrated risk probability |
| predicted rank | Thứ tự trong scenario, có tie policy | Phục vụ ranking; không so trực tiếp với gate state |

D-019 [target manifest](../../results/main_annotation/phase4_derived_targets_v1.json), D-020 [benchmark manifest](../../results/main_benchmark/benchmark_v1.json) bảo toàn hashes và join cardinality. Benchmark SHA `17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`.

## Contrastive A/B: ba phạm vi không được trộn

1. **Primary benchmark**: một assigned context/artifact, không paired A/B experiment cho mỗi row.
2. **Historical contrastive fixtures**: [summary](../../results/contrastive_checkov_verification/contrastive_verification_summary.csv) có 10 CTX families, raw signatures A/B equal ở cả10; chỉ5 VERIFIED có in-scope findings,5 REVIEW vì0 in-scope. [check_contrastive_signature](../../scripts/check_contrastive_signature.py) kiểm raw/in-scope signature. Đây là equivalence/coverage evidence, không tự thành learned-ranking effect hay human-label validity.
3. **D-040 operational A/B**: cùng byte-identical Terraform/model, đổi ba context inputs từ dev/low/low sang prod/high/high; scores thay đổi, ranks và gate giữ nguyên. Không có nhãn ground truth độc lập, không đo causal benefit hoặc generalization. Chi tiết [chương 04](04_PROTOTYPE_GATE_AND_REPRODUCTION.md).

`DESIGNED_ONLY/NOT_VERIFIED`: các phân tích B2 rộng hơn trong thiết kế không được coi đã hoàn tất chỉ vì tồn tại các fixtures và demo này.
