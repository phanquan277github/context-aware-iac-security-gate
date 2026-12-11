# Part 1 — Data & Research Preparation

## Hợp đồng đọc sơ đồ

**Artifact** là một bản Terraform sinh cho một task bởi một cấu hình model. **Finding** là một occurrence của rule trên resource/vị trí source. **Scenario Phase 4** gồm một artifact được chọn, một business context và toàn bộ findings in-scope của artifact. **Family** là exact upstream task dùng giữ những artifact liên quan trong cùng nhóm đánh giá. Unit cho model là finding. Unit xếp hạng là scenario. [`docs/THESIS_CONTEXT.md:12900-13048`](../../THESIS_CONTEXT.md:12900)

`IMPLEMENTED` xác nhận code/workflow và artifact có bằng chứng. `MANUAL/RESEARCH PROCEDURE` là quyết định hoặc công việc đóng băng do nhà nghiên cứu thực hiện, có thể gồm phép biến đổi xác định. `DOCUMENTED ONLY` mô tả chi tiết chỉ có trong tài liệu. `NOT VERIFIED` chỉ phần thiếu bằng chứng. ID DP là nhãn sơ đồ, không phải tên các chương trình thực thi. Thứ tự dưới đây thể hiện dependency, không hàm ý một CLI chạy toàn bộ. Xem [kiểm toán discrepancies](SOURCE_AUDIT.md).

## Các stage

### DP01 — Snapshot GenIaC-SecBench · IMPLEMENTED (snapshot quan sát được)

- **Mục đích** — Cung cấp IaC do GenAI tạo và lineage task/model. AWS Terraform là miền nghiên cứu, phù hợp phạm vi AWS, HCL có cấu trúc cho kiểm tra tĩnh và giữ so sánh scanner nhất quán. Các định dạng khác vẫn có trong nguồn đa định dạng.
- **Input / producer / format** — Dataset công bố bởi Animesh Shaw trên Hugging Face. Generated `.tf/.yaml/.json`, prompt `.json`, master `.csv`, scanner `.json`. Revision local `a9f0b979176e9127aa60c8e8197d03d9fffdda58`.
- **Xử lý / implementation** — Acquisition checkout. Procedure clone/detach được tài liệu hóa. Đọc đúng đường dẫn `generated/{complexity}/{model}/{scenario_id}/main.*`, hai bảng prompts để kiểm tool/provider, master để kiểm `scenario_id,complexity,model,model_mode,iac_format,terraform_valid` và thống kê upstream.
- **Output / location / schema** — `dataset/main/sources/geniac-secbench/`. 100 task, 12 cấu hình model, 1.196 bản sinh, 836 nhãn Terraform và 120 mỗi nhãn CloudFormation/ARM/Kubernetes. Upstream dùng ba scanner Checkov/Trivy/KICS. Scan results và human references đi nhánh tham chiếu.
- **QA / exclusion** — Kiểm remote/HEAD, count theo metadata và theo file. Số nhãn Terraform khác số đuôi `.tf`. License/nguồn từng seed có giới hạn. Các nguồn seed khác và human templates không có đường nối tới benchmark chính. **Nguồn** `PROJECT_RULES.md:3-11` · `docs/dataset_source_provenance.md:131-166` · `dataset/main/sources/geniac-secbench/README.md:53-118,227-238`, upstream `summary_reports/master_results.csv` → `iac_format,model`.

### DP02 — Kiểm kê ứng viên theo lineage · MANUAL/RESEARCH PROCEDURE + IMPLEMENTED (nhánh kiểm tra 204)

- **Mục đích** — Xác định tập ứng viên từ nguồn đa định dạng và giữ cả ứng viên sai format để theo dõi lý do loại.
- **Input** — DP01 master/prompt JSON–CSV và file `main.*`. Khóa đối soát `(complexity,model,scenario_id)`.
- **Xử lý / implementation** — Inventory 240 có tập khóa đúng bằng phép chọn hai prefix `aws-tf-` và `complex-aws-tf-` trong master. Kiểm ngược prompt cho thấy 3 task trong prefix complex dùng CloudFormation. Builder chính xác của inventory 240 và thuật toán tạo `detected_format` chưa xác minh. Script hiện có `inventory_geniac_aws_terraform.py` duyệt `main.tf` theo path, lấy model/task và gắn cờ regex `terraform_like`, tạo một inventory chuyên cho bước parse.
- **Output / schema / location** — `results/source_corpus/geniac_aws_candidate_inventory.csv` có `scenario_id,complexity,model,model_mode,source_iac_format,source_terraform_valid,artifact_path,detected_format,format_match` và các scanner counts từ upstream. Nhánh `geniac_aws_terraform_inventory.csv` có thêm `has_terraform_resource,has_aws_provider,cloudformation_like,terraform_like` · `geniac_metadata_artifact_crosscheck.csv` giữ metadata upstream kèm inventory 204.
- **QA / cardinality / exclusion** — 240 ứng viên, 20 task, 120 simple + 120 complex. 204 `.tf` được đánh dấu `terraform`. 36 `.yaml` được đánh dấu 33 `cloudformation` + 3 `yaml`. 182 trong 204 có cờ regex True. Stage parse đọc cả 204. **Nguồn** `scripts/inventory_geniac_aws_terraform.py:5-99` · `scripts/check_geniac_hcl_parse.py:8-16,33-61` · hai inventory → khóa join và cột định dạng · `prompts/scenarios_complex.json` → `id,tool` · [AU01–AU02](SOURCE_AUDIT.md).

### DP03 — Parse HCL và kiểm bề mặt · IMPLEMENTED

- **Mục đích** — Tách file sai cú pháp và xác định có tài nguyên/module để phân tích.
- **Input** — DP02 inventory 204 `.csv` và source `.tf`.
- **Xử lý / implementation** — `check_geniac_hcl_parse.py` copy từng file vào thư mục tạm, gọi `terraform fmt -check -no-color main.tf` (timeout 30 s), xem exit 0/3 là parse được. `build_geniac_hcl_candidates.py` tạo thư mục `dataset/main/candidates/geniac_hcl/<candidate_id>/main.tf` cho parseable. `audit_geniac_hcl_structure.py` dùng `hcl2.load`, đếm resource/module/data/provider/terraform/variable/output/locals. `deployable_surface = resource_blocks>0 or module_blocks>0`.
- **Output** — `results/source_corpus/geniac_validation/hcl_parse_summary.csv` (`hcl_parse_ok,fmt_exit_code,fmt_output`). `results/source_corpus/geniac_hcl_validation/structure_summary.csv` (`candidate_id,file_size_bytes,python_hcl2_parse_ok,*_blocks,meaningful_hcl,deployable_surface`).
- **QA / exclusion** — 204 → 171 parseable, 33 malformed. Hai bản parseable thiếu resource/module. Log có code/timeout. Parse và structure là hai kiểm tra riêng. **Nguồn** `scripts/check_geniac_hcl_parse.py:38-113` · `scripts/build_geniac_hcl_candidates.py:6-67` · `scripts/audit_geniac_hcl_structure.py:45-193` · parse/structure CSV → các cột trên.

### DP04 — Validate Terraform, phân tier và cố định source · IMPLEMENTED

- **Mục đích** — Chọn corpus sạch cho scan chính theo chất lượng cấu hình và hỗ trợ truy vết từng source byte.
- **Input** — DP02 inventory 240. DP03 parse/structure và 171 thư mục candidate `.tf`.
- **Xử lý / implementation** — `validate_geniac_hcl_candidates.py` chạy `terraform init -backend=false -input=false -no-color` (180 s), sau init thành công chạy `terraform validate -no-color` (120 s). Manifest left join bằng `candidate_id = complexity__model__scenario_id`. Thứ tự phân loại là detected format → HCL parse → deployable surface → validate status. SHA-256 từ file upstream. Copy nguyên source thành `main.tf` cho mỗi tier. Tier A yêu cầu cả format, syntax, surface và cả hai lệnh PASS.
- **Output / schema / location** — `results/source_corpus/geniac_hcl_validation/validation_summary.csv` với `init_exit_code,validate_exit_code,*_timeout,status` · `dataset/main/manifests/geniac_corpus_manifest.csv` với lineage, parse/structure/status, `corpus_tier,include_main_evaluation,include_extended_corpus,exclusion_or_tier_reason,sha256` · `dataset/main/corpus/{geniac_tier_a,geniac_extended}/<candidate_id>/main.tf` · `dataset/main/manifests/geniac_candidate_provider_versions.csv` lưu provider provenance.
- **QA / failure / cardinality** — Trong 171 lượt validate có 111 PASS, 12 INIT_FAILED, 48 VALIDATE_FAILED. Manifest 240 gồm 109 A. 60 B parseable + có bề mặt nhưng init/validate fail. 36 WRONG_FORMAT. 33 MALFORMED_HCL. 2 NON_ACTIONABLE_HCL. 0 REVIEW_REQUIRED. Extended có 169 (= A+B), main scan chỉ 109 A. Hash kiểm lại 240/240 upstream, 109/109 Tier A và 169/169 extended. `TIER_A_CLEAN` là trạng thái validate, dùng scan để thu findings riêng. **Nguồn** `scripts/validate_geniac_hcl_candidates.py:132-255` · `scripts/build_geniac_corpus_manifest.py:56-79,116-159,174-313,333-388` · manifest → các cột trên · `docs/dataset_source_provenance.md:199-242`.

### DP05 — Checkov Tier A scan và trích failed observations · IMPLEMENTED

- **Mục đích** — Thu quan sát rule tĩnh ở phạm vi Terraform root.
- **Input** — DP04 109 `.tf` và manifest `.csv` chọn `include_main_evaluation=True`.
- **Xử lý / implementation** — `scan_geniac_tier_a_checkov.py` chạy trong candidate dir thật, với Checkov 3.3.17: `checkov --file main.tf --framework terraform --output json --quiet --soft-fail --download-external-modules false`. Stdout JSON và stderr riêng. Đọc object hoặc list theo framework. Cộng summary passed/failed/skipped/parsing_errors/resources. Flatten riêng `results.failed_checks[]`. Không lọc 10 rule trong lệnh scan. Raw JSON ví dụ chỉ chứa mảng failed. Passed được kiểm ở summary.
- **Output** — `results/security_scans/checkov/geniac_tier_a/{raw/*.json,logs/*,scan_summary.csv,findings_raw.csv,run_metadata.json}`. Flat record giữ candidate/task/model, source digest, scanner/version, `check_id,bc_check_id,check_name,severity,resource,file_path,file_line_range,check_result,evaluated_keys,guideline`. `dataset/main/manifests/geniac_checkov_raw_sha256.csv` giữ hash và byte count của JSON địa phương.
- **QA / failure / cardinality** — Timeout, JSON hỏng/shape sai và parsing errors có trạng thái riêng. Không diễn giải soft-fail exit 0 như zero findings. 109 `SCAN_OK`, 5.029 passed checks, 1.706 failed occurrences từ 107 artifact, 2 artifact zero failed, 0 skipped/parsing errors. 109 raw JSON local đối chiếu khớp. Implicit Checkov configuration và archive bất biến chưa xác minh. **Nguồn** `scripts/scan_geniac_tier_a_checkov.py:74-149,205-461,521-655` · `run_metadata.json` → `command_template,artifacts_scanned,findings_extracted` · `scan_summary.csv` → `scan_status,passed_checks,failed_checks,skipped_checks,parsing_errors` · `docs/dataset_source_provenance.md:244-278`.

### DP06 — Findings chuẩn hóa và identity · IMPLEMENTED

- **Mục đích** — Định danh occurrence ổn định và nối source/scan metadata cho phân tích.
- **Input** — DP05 `findings_raw.csv`, `scan_summary.csv`. DP04 Tier A manifest `.csv`.
- **Xử lý / implementation** — Left join scan/corpus metadata qua `candidate_id`. Giữ `check_id` gốc. Derive `check_namespace` (`CKV2`/`CKV`), resource type AWS hoặc module/data, tên là segment cuối. Giữ `resource` gốc. Giữ `file_path` scanner. Parse JSON `file_line_range` thành `line_start,line_end`. `artifact_resource_id=SHA256(candidate_id|resource)` · `finding_id=SHA256(candidate_id|check_id|resource|file_path|file_line_range)` trên giá trị stringify/strip và UTF-8. `scanner_severity` lấy từ `severity`, `scanner_severity_available` là cờ. Ba placeholder `context_variant_id,risk_label,risk_score` rỗng.
- **Output** — `dataset/main/findings/geniac_tier_a_checkov.csv` chứa IDs, `artifact_sha256`, rule/resource/path/span, scanner, scan/corpus metadata và field raw.
- **QA / failure / cardinality** — 1.706 → 1.706 unique IDs, 146 rule, 57 resource types. Assert giữ row count, ID duy nhất, candidate/check/resource hiện diện, mọi record `SCAN_OK`. Collision ID làm assert fail. Thao tác gộp/xóa bản trùng hoặc chuẩn hóa full resource address/path kiểu runtime **NOT IMPLEMENTED** ở normalizer này. Severity trống 1.706/1.706. **Nguồn** `scripts/normalize_geniac_checkov_findings.py:30-96,110-246,249-273,327-389` · normalized CSV → `finding_id,file_path,scanner_severity`.

### DP07 — Rule scope, metadata và input Phase 3 · IMPLEMENTED

- **Mục đích** — Giới hạn nghiên cứu ở rule AWS có semantics context được xác định.
- **Input** — DP06 normalized CSV và danh sách rule/chính sách nghiên cứu. Applicability matrix CSV version đã khóa.
- **Xử lý / implementation** — `build_geniac_checkov_rule_catalog.py` nhóm bằng `check_id` · `build_research_scope_rules.py` lưu allowlist và lý do context-sensitive. `build_research_scope_findings.py` lọc exact rule ID, join metadata rule. Để dựng input Phase 3, giữ thứ tự row/cột của normalized CSV, lọc cùng 10 IDs bằng matrix. Cách dựng được lưu trong báo cáo closeout.
- **Output** — `dataset/main/findings/geniac_checkov_rule_catalog.csv` (146), `dataset/main/research_scope/research_scope_rules.csv` (10), `dataset/main/research_scope/research_scope_findings.csv` (369. Thêm `security_domain,context_sensitive,research_priority`), input tạm `/tmp/phase3_closeout_main_input.csv` (369. Cùng tập IDs và schema normalized, hash khác bảng metadata).
- **QA / failure / cardinality** — 1.706 → 369 trên 81 artifact, 14 task, 9 resource types. 1.337 failed observations ngoài allowlist vẫn có ở corpus quét. Figure dùng quyết định scope của nghiên cứu từ bảng rule, Feature Spec v1.0 và D-007–D-014, không diễn giải là scanner chỉ chạy 10 checks. **Nguồn** `scripts/build_geniac_checkov_rule_catalog.py:37-108` · `scripts/build_research_scope_rules.py:16-177` · `scripts/build_research_scope_findings.py:30-84` · `results/main_context_features/feature_validation_report.md:7-36` · `docs/feature_spec_v1.md:7-25`.

### DP08 — Technical-context extraction và evidence · IMPLEMENTED

- **Mục đích** — Chuyển evidence tĩnh gắn với finding thành 9 biến logic kèm bằng chứng truy được.
- **Input** — DP07 369 dòng CSV. DP04 `geniac_tier_a/<candidate_id>/main.tf`. Các YAML schema, definitions, evidence/2 taxonomy và matrix CSV. Dùng `candidate_id` tìm source, line span và `evaluated_keys` khoanh finding, `check_id` chọn matrix/handler.
- **Xử lý / implementation** — `extract_finding_context_features.py`: `initialize_features`, `extract_features`, `enforce_applicability`, `main`. API nhận `--input` và `--output`, mặc định là pilot. Rule-handler đọc span và relationship ở candidate scope khi cần, kết hợp scanner evidence đúng rule, role taxonomy exact lookup, IAM capability d008-v1. Matrix áp dụng lần cuối trước schema check và thống kê unknown. `context_evidence.build_evidence` lưu provenance SHA/path/span, matrix hash, và basis theo feature.
- **Output** — CSV 25 cột gồm identity/rule/resource/span, 9 technical values, `feature_extraction_status,schema_validation_errors,applicable_unknown_count,applicable_unknown_features,feature_evidence` (JSON trong CSV). Output tạm được kiểm rồi persist ở DP09.
- **QA / failure / cardinality** — 369 inputs và 369 records. Thiếu source hoặc matrix row, role unmapped hoặc evidence mâu thuẫn có thể chặn extraction. Thiếu bằng chứng hợp lệ ở một feature applicable giữ `unknown` kèm lý do. Xem đặc tả từng feature phía dưới. **Nguồn** `scripts/extract_finding_context_features.py:172-225,228-280,821-1127,1201-1243,1247-1535` · `scripts/context_evidence.py:1159-1245` · evidence contract → `required_provenance,required_decision_basis,unknown_requires`.

### DP09 — Validation, kiểm semantic và freeze Phase 3 · IMPLEMENTED + MANUAL/RESEARCH PROCEDURE

- **Mục đích** — Chốt feature set trước xếp hạng và giữ audit trail cho giá trị tĩnh.
- **Input** — DP08 feature CSV/evidence JSON, DP07 findings, matrix và source DP04.
- **Xử lý / implementation** — Schema/general validator kiểm headers, contract/value domain, identity, match source/hash/span và references, applicability/count. Evidence v1 validator đối chiếu schema, provenance, facts và reason code. Tái dựng những quan hệ source phù hợp. Semantic audit độc lập kiểm lại phần evidence cần nghiên cứu, rồi persist output tạm nguyên byte.
- **Output** — `results/main_context_features/features_v1.csv` SHA `67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164` · `feature_validation_report.md` · `docs/feature_spec_v1.md`.
- **QA / failure / cardinality** — 369 EXTRACTED, 3.321 cells, 1.031 applicable, 2.290 NA và 216 unknown nằm trong applicable. Audit 369 AUTOMATED_VERIFIED + 662 MANUAL_VERIFIED, 0 thiếu bằng chứng/mâu thuẫn/thất bại. Schema/general/evidence validator PASS và 180/180 test tại checkpoint. Validator structural và shared parser hỗ trợ audit. Semantic review là bước riêng. **Nguồn** `scripts/validate_finding_context_features.py:84-134,155-279` · `scripts/validate_context_evidence.py:363-490,792-814` · `results/main_context_features/feature_validation_report.md:36-105`.

### DP10 — Chọn Tier-3 Primary Benchmark · IMPLEMENTED

- **Mục đích** — Chọn scenario đủ finding để xếp remediation priority, giữ nguyên findings của artifact đã chọn.
- **Input** — DP09 frozen features CSV (369). D-013/D-014.
- **Xử lý / implementation** — `build_phase4_tier3_scope.py` kiểm SHA, group bằng `candidate_id`, mỗi group phải có đúng một upstream `scenario_id`. Gán `source_id=geniac-secbench,` `source_task_id=upstream scenario_id,` `family_id=source_task_id,` `artifact_id=candidate_id`. Chọn `artifact_finding_count >= 3`. Tính SHA tập IDs từ danh sách đã sort, phân cách và kết thúc bằng newline. Không lấy top-n theo severity.
- **Output** — `dataset/main/manifests/phase4_tier3_scope_v1.csv` với `source_id,source_task_id,family_id,artifact_id,candidate_id,finding_count,selected,selection_rule,feature_spec_version,features_v1_sha256,finding_ids_sha256`.
- **QA / failure / cardinality** — 81 hiện diện, 40 selected chứa toàn bộ 300 findings, 10 exact families, 10 rules, 9 types. 20 artifact có ≥5 findings. 41 không đạt ngưỡng gồm 13 × 1 + 28 × 2 = 69 findings còn ở Phase 3. Hash/duplicates/count/family inconsistency chặn output đã chấp nhận. **Nguồn** `scripts/build_phase4_tier3_scope.py:12-93` · `scripts/validate_phase4_tier3_scope.py` · `docs/THESIS_CONTEXT.md:12968-13003`.

### DP11 — Phân bổ business context D-015 · IMPLEMENTED (phân bổ) + MANUAL/RESEARCH PROCEDURE (thiết kế)

- **Mục đích** — Đặt điều kiện nghiệp vụ có kiểm soát để hỏi remediation priority trong một scenario.
- **Input** — DP10 40 selected artifact/family IDs, schema YAML, 8 profile nghiên cứu. Không thêm Terraform feature để chọn profile.
- **Xử lý / implementation** — `build_phase4_scenario_context.allocate_profiles` dùng max-flow, edge family→profile capacity 1, profile→sink 5, SHA-ordered deterministic với seed `D015-PHASE4-CONTEXT-V1`. `build_rows` đặt IDs `P4V1-S001..S040` theo thứ tự ổn định. Một artifact → một scenario. Một scenario → mọi finding của artifact chia sẻ `environment,asset_criticality,data_sensitivity`.
- **Output** — `dataset/main/context/phase4_scenario_context_v1.csv`, 40 dòng: `scenario_id,source_id,source_task_id,family_id,artifact_id,candidate_id,context_profile_id`, 3 giá trị context, seed/versions, hashes/counts.
- **QA / failure / cardinality** — 8 profile × 5 artifact, trong mỗi family không lặp profile. Seed/join/scope và schema được validate. Unfeasible flow hoặc scope không khớp → lỗi. Gán trước và độc lập với rank, severity/feature values, folds và predictions. **Nguồn** `scripts/build_phase4_scenario_context.py:21-75,78-172` · `scripts/validate_phase4_scenario_context.py` · `docs/THESIS_CONTEXT.md:13006-13052`.

### DP12 — Blind annotation packet D-016 · IMPLEMENTED

- **Mục đích** — Đưa bằng chứng khách quan và context đủ để so sánh findings trong scenario, giảm anchoring.
- **Input** — DP10 selected scope. DP11 context. DP09 frozen features để đối soát identity và source refs. DP06 normalized observations. DP04 Terraform candidate root.
- **Xử lý / implementation** — `build_phase4_annotation_packet.load_inputs/build_rows` kiểm SHA scope/context/features, join bằng artifact và `finding_id`, đối chiếu metadata/span, lấy Terraform excerpt và source refs liên quan. Sắp thứ tự hiển thị bằng SHA-256(seed, scenario_id, finding_id) với seed `D016-ANNOTATION-ORDER-V1` và separator U+001F. Source ref hiển thị local `main.tf`.
- **Output** — `results/main_annotation/annotation_packet_v1.csv`: scenario/profile/context, order, finding/rule/resource, span, excerpt, additional refs, packet/order versions. Packet dùng allowlist. Model sinh, scanner/mapped severity, feature vector, target, rank cũ, folds, baseline/model và metrics bị ẩn.
- **QA / failure / cardinality** — 300 unique trên 40 scenario, giữ đúng toàn bộ tập DP10. Khác hash, sai candidate path/span hoặc metadata, thiếu/excess finding làm fail. Hai TEMP builds và official packet byte-identical tại checkpoint. **Nguồn** `scripts/build_phase4_annotation_packet.py:27-38,69-140,142-196` · `scripts/validate_phase4_annotation_packet.py` · `docs/CURRENT_STATE.md:34-45` · `docs/annotation_protocol_v1.md:41-98`.

### DP13 — Recording template · IMPLEMENTED

- **Mục đích** — Giữ chính xác IDs và thứ tự packet để thu annotation.
- **Input** — DP12 packet CSV đã khóa.
- **Xử lý / implementation** — `build_phase4_annotation_template.py` tạo 300 rows identity và `rubric_version=annotation-v1.0`, 5 cột người chấm để trống. `validate_phase4_annotation.py` kiểm mode `empty` và `completed`.
- **Output** — Historical empty template tại đường dẫn `results/main_annotation/annotation_v1.csv` ở checkpoint D-016. Đường dẫn hiện tại là artifact đã điền của DP14.
- **QA / failure / cardinality** — 300 hàng, 40 scenario. Duplicate, order/ID mismatch, hash packet hay template có human fields khác kỳ vọng làm validation fail. SHA template lịch sử `29e41366bc1686f053a4b77b5f963f0b59b0659ff17c877283ec617c82d5dd42`. **Nguồn** `scripts/build_phase4_annotation_template.py:14-82` · `scripts/validate_phase4_annotation.py:25-95` · `docs/CURRENT_STATE.md:34-45`.

### DP14 — Xếp hạng, adjudication, QA và freeze annotation · MANUAL/RESEARCH PROCEDURE + IMPLEMENTED (validator)

- **Mục đích** — Có reference remediation order độc lập với kết quả model/baseline.
- **Input** — DP12 blind packet, DP13 template, rubric `annotation-v1.0`.
- **Xử lý** — Đọc toàn bộ scenario rồi so sánh urgency: exposure/reachability, khả năng tác động IAM, giá trị tài sản, hậu quả dữ liệu, environment và compensating controls. Giải thích bằng source evidence và context, theo so sánh tương đối. Xếp hạng 1..N duy nhất, rank 1 ưu tiên cao nhất. Ties tạm có thể dùng khi thảo luận rồi phá tie để nộp. AI hỗ trợ draft/reasoning. Researcher chịu trách nhiệm duyệt final ranks. Sáu scenario khó được cross-review khi đã thấy rank/rationale của lượt đầu. Ghi adjudication, không coi đây là lượt mù độc lập thứ hai.
- **Output** — `results/main_annotation/annotation_v1.csv`: `scenario_id,finding_id,finding_display_order,human_rank,rationale,confidence,annotator_id,annotation_timestamp,rubric_version` · `phase4_annotation_freeze_v1.{json,sha256}`. Snapshot before adjudication riêng. Một researcher adjudicator cuối. `annotator_id` chứa 296 AI_DRAFT / 4 A1. `confidence` cho phép high/medium/low, hiện có 170 high/130 medium.
- **QA / failure / cardinality** — 300 final ranks/40 scenario. Completed validator kiểm exact packet membership, rank 1..N, rationale, confidence, ID và timestamp. QA 0 structural errors, 0 contradiction hay duplicate rationale groups. 13 rank-3/rank-4 flags được xem, 4 ranh giới có khác biệt semantics và 9 weak/forced tie-breaks giữ nguyên. Adjudication v2 thay 99 rank cells. Các sửa rationale sau đó giữ rank. Hạn chế subjectivity và overlap semantics giữa dữ liệu context dùng để reasoning và predictors vẫn tồn tại. Rubric comparative và blinding giảm circularity. **Nguồn** `docs/THESIS_CONTEXT.md:6699-6709,13054-13183` · `docs/DECISIONS.md:1418-1938` · `scripts/validate_phase4_annotation.py:14-95` · freeze JSON → `final_global_qa`.

### DP15 — Hai giá trị dẫn xuất D-019 · MANUAL/RESEARCH PROCEDURE (phép tính xác định. Builder NOT VERIFIED)

- **Mục đích** — Chuyển rank đã khóa thành utility thứ hạng và numeric regression target với vai trò riêng.
- **Input** — DP14 annotation CSV frozen, nhóm `scenario_id`, `N` là số findings nhóm.
- **Xử lý** — `relevance_grade=max(4-human_rank,0)` trên rank hợp lệ, ánh xạ 1→3, 2→2, 3→1, 4+→0 dùng đánh giá NDCG. `priority_target_norm=(N-human_rank)/(N-1)` nếu N>1, N=1 lấy 1.0 phòng vệ, benchmark thực tế N=3..29. Rank nguồn là `human_rank`. Không derive từ Checkov hay mapped severity.
- **Output** — `results/main_annotation/phase4_derived_targets_v1.{csv,json,sha256}`, CSV có scenario/finding/order, `human_rank,scenario_size,relevance_grade,priority_target_norm,annotation_freeze_id,annotation_sha256`.
- **QA / failure / cardinality** — 300/40, exact one-to-one annotation, rank và hash nguồn, domain [0,1]. Relevance 40/40/40/180 ở grade 3/2/1/0. 40 scenario đủ ≥3, 20 đủ ≥5. Artifact đã materialize. Chưa xác minh entry point tạo. **Nguồn** `docs/THESIS_CONTEXT.md:13186-13215` · `docs/phase4_target_derivation_v1.md:19-110` · freeze JSON → `source_annotation,relevance_grade,priority_target_norm`.

### DP16 — Assembly và freeze benchmark D-020 · MANUAL/RESEARCH PROCEDURE (artifact xác minh. Builder NOT VERIFIED)

- **Mục đích** — Gộp predictors, research labels và lineage thành một dòng/unique finding.
- **Input** — DP15 derived targets CSV. DP09 frozen features. DP11 scenario context. DP07 canonical research-scope metadata. Annotation DP14 là provenance nguồn của target. Kết quả join đối chiếu được với annotation và packet.
- **Xử lý** — Lấy targets làm trục, ghép features và metadata mỗi thứ 1:1 theo `finding_id`, scenario context n:1 qua `scenario_id=P4V1-Sxxx`. Giữ `features_v1.scenario_id` dưới tên `source_scenario_id`. Giữ rule name/resource/type/source span và `scanner_severity_raw` trống. Không đưa model/mode, Terraform excerpt, rationale hay JSON evidence đầy đủ vào benchmark row.
- **Output** — `results/main_benchmark/benchmark_v1.{csv,json,sha256}`, canonical freeze `phase4-benchmark-freeze-v1`. 43 cột, 12 core context columns thô (3 business + 9 technical), rank/target/relevance và IDs/provenance. Chưa có encoded feature matrix trong CSV.
- **QA / failure / cardinality** — 300 unique finding IDs, 40 artifacts/scenarios, 10 families, 10 rules, 9 resource types. Joins đầy đủ và 300 native severity trống. Kích thước nhóm 3–29. 2.700 technical cells, 1.830 NA, 184 unknown nằm trong 870 applicable. Versioned reopen nếu thay artifact đã freeze. **Nguồn** `docs/THESIS_CONTEXT.md:13216-13253` · `docs/DECISIONS.md:2040-2140` · `benchmark_v1.json` → `benchmark,join_contract,sources,core_ml_candidate_features,excluded_from_core_ml` · `docs/benchmark_statistics_v1.md:5-66`.

### DP17 — Bảng nhóm family D-021 · MANUAL/RESEARCH PROCEDURE (artifact xác minh. Builder NOT VERIFIED)

- **Mục đích** — Bàn giao một assignment trước thí nghiệm để ghép theo family.
- **Input** — DP16 benchmark CSV, group `family_id`.
- **Xử lý / output** — Chính sách 5-fold GroupKFold, không shuffle, không permanent holdout. Bảng `results/main_benchmark/family_fold_manifest_v1.{csv,json,sha256}` lưu `family_id,evaluation_fold,scenario_count,finding_count,scenario_ids,context_profile_ids,environments,asset_criticalities,data_sensitivities,split_freeze_id`.
- **QA / failure / cardinality** — 10 family rows, 5 fold IDs, một test fold/family, các family train/test rời nhau, assignments độc lập với nhãn/chất lượng model. Đây là metadata bàn giao. **Nguồn** `docs/THESIS_CONTEXT.md:13254-13288` · `docs/phase4_validation_split_v1.md:19-77` · fold manifest JSON → `evaluation_policy,folds,family_fold_manifest`.

### DP18 — Bảng tra severity D-022 · MANUAL/RESEARCH PROCEDURE (artifact xác minh. Builder NOT VERIFIED)

- **Mục đích** — Cung cấp comparator severity và predictor severity đã khóa khi scanner không cấp severity native cho benchmark.
- **Input** — DP16 tập 10 `check_id` và semantics of checks. Quyết định D-022 dùng study-defined mapping độc lập context, labels, folds và kết quả models.
- **Xử lý / output** — `results/main_benchmark/severity_mapping_v1.{csv,json,sha256}`. Lookup `check_id → severity_numeric`. Trường bảng gồm `check_name,severity_class,policy_basis,mapping_source,mapping_version,scanner_native_severity,context_used,human_label_used`. Scale LOW 1, MEDIUM 2, HIGH 3, CRITICAL 4.
- **QA / failure / cardinality** — 10/10 rules covered, 4 HIGH + 6 MEDIUM. Không fallback cho rule unmapped. Giữ raw severity null/empty trong benchmark. Bảng riêng được join ở consumer. **Nguồn** `docs/THESIS_CONTEXT.md:13289-13325` · `docs/DECISIONS.md:2241-2304` · severity JSON → `mapping_artifact,severity_scale,severity_distribution,anti_leakage`.

### DP19 — Dataset handoff · IMPLEMENTED (hợp đồng đọc)

- **Mục đích** — Cấp inputs và grouping cho downstream ML Training & Evaluation.
- **Input** — DP16 benchmark CSV 300 × 43. DP17 fold CSV 10×family. DP18 severity CSV 10×rule. Hashes/freeze IDs của chúng.
- **Xử lý / output** — Hợp đồng chọn 12 raw contextual predictors và lookup `severity_numeric` cho RF chính (13 logical predictors). Context-only dùng 12. `priority_target_norm` là y của regression. `relevance_grade` là utility cho đánh giá, `human_rank` là reference order, `scenario_id` nhóm xếp hạng, `family_id` để lookup fold. `check_id` phục vụ provenance và lookup severity. Metadata/evidence, confidence và labels có vai trò riêng khỏi predictor vector.
- **QA / failure / cardinality** — Consumer ràng buộc tập 300 unique findings, 40 scenarios, 10 family/fold assignments, 5 fold IDs và coverage 10 rule. Missing/domain mismatch gây lỗi. Sơ đồ chấm dứt ở hợp đồng handoff. **Nguồn** `scripts/evaluate_random_forest_v1.py:48-55,177-196,250-256,340-355` · `results/main_benchmark/random_forest_protocol_v1.json` → `target.training_label`.

## Chi tiết 9 technical features

Các giá trị trong CSV là text theo `context_schema.yaml` 1.1. Ký hiệu **B** dưới đây là `yes|no|unknown|not_applicable`. **Unknown** là applicable nhưng evidence không đủ, phải có attempt, reason code và detail. **No** là kết luận âm có phạm vi bằng chứng. **Not applicable** là ô False theo matrix, basis gồm rule, feature và matrix SHA. Tất cả ví dụ dưới đây trích record thật theo prefix `finding_id` duy nhất ở [features_v1.csv](../../../results/main_context_features/features_v1.csv), đường dẫn/facts đầy đủ trong `feature_evidence`. Áp dụng theo rule trước, resource type/lineage chọn đối tượng cụ thể.

| Feature / domain | Rule và đối tượng | Cách trích xuất, unknown và QA | Ví dụ input evidence → output |
|---|---|---|---|
| `internet_exposure` · B | 130 subnet · 260 SG ingress · 38 EKS | Bằng chứng inbound trực tiếp theo D-011. 260 dùng failed HTTP ingress observation · 38 đọc explicit endpoint/CIDR · auto public IP của 130 để unknown về direct exposure. EKS absent/unresolved hoặc path hẹp thiếu proof giữ unknown. Egress 382 là NA. QA direction/affected object/span. `scripts/extract_finding_context_features.py:940-1019` · `scripts/context_evidence.py:895-990`. | `67280ac8681f`, EKS `aws_eks_cluster.main`, `method=affected_eks_public_endpoint` → `yes`. |
| `reachability` · internal/internet/unknown/NA | 130 subnet · 260 ingress · 38 EKS · 382 egress | Tìm subnet→route table→default route→IGW attachment trong cùng candidate, gồm supported indexed/standalone association · 260/38 dùng evidence tương ứng · 382 dùng egress finding và phân giải inline với `evaluated_keys`/destination/protocol. Không đủ liên kết/path hoặc inline scope mơ hồ → unknown. Kiểm route/IGW bindings, direction, proof source. `scripts/extract_finding_context_features.py:984-1059,1389-1392` · `scripts/context_evidence.py:378-613`. | `c8d641e244c8`, `aws_subnet.public[0]`, `method=subnet_route_association_igw` → `internet`. |
| `privilege_impact` · "0"/"1"/"2"/"3"/unknown/NA | 290 và 355, IAM statement liên quan | Chọn đúng statement index từ `evaluated_keys`, resolve Effect/Action, lookup D-008 action taxonomy, lấy mức cao nhất cho Allow · Deny=0, read=1, mutation=2, admin/delegation/unrestricted=3. Effect/Action/statement unresolved hoặc action unclassified → unknown, trừ khi mức 3 đã được chứng minh trong Allow. Resource breadth hoặc Condition không tự nâng level. QA statement scope và taxonomy. `scripts/extract_finding_context_features.py:126-150,618-700,768-800` · `scripts/validate_context_evidence.py:235-362`. | `ed5becef34fe`, `policy/Statement/[0]/Action`, action capability có `operational_mutation` → `2`. |
| `resource_role` · identity/primary_data/logging/network/compute/other | Mọi rule trong matrix | Map exact `resource_type` qua d010-v1. `other` phải có mapping · missing/unmapped type là lỗi. Schema không có unknown/NA cho feature này. QA declaration/type/entry/version. `scripts/extract_finding_context_features.py:228-280,844-854` · `scripts/context_evidence.py:1188-1199`. | `c8d641e244c8`, `resource_type=aws_subnet` → `network`. |
| `public_access` · B | 130/260/38, và 6 S3 bucket | Network evidence theo nhánh tương ứng. S3 theo D-012, inventory controls có liên kết đúng bucket: grant public và PAB tương ứng không chặn → yes · đủ 4 PAB flags True trên bucket → no · PAB thiếu, unresolved, controls/path không đủ → unknown. QA bucket linkage, cùng candidate, ACL/policy/facts nguồn. `scripts/context_evidence.py:110-145,240-375,895-990`. | `67280ac8681f`, EKS affected endpoint proof → `yes` · báo cáo Phase 3 ghi 18 unknown S3 vì `insufficient_access_control_evidence`. |
| `wildcard_action` · B | 290 IAM statement · 355 là NA cho biến này | Resolve Action literal hoặc list · wildcard được chứng minh → yes · tập đầy đủ literal không wildcard → no · thiếu/partial/unresolved và chưa có wildcard xác quyết → unknown. QA đúng statement, direct tokens. `scripts/extract_finding_context_features.py:643-721`. | `ed5becef34fe`, Statement[0] Action giải được, không wildcard → `no`. |
| `wildcard_resource` · B | 290/355 IAM statement | Parse Resource literal/list, `*` hoặc wildcard token có proof trực tiếp. Literal list đầy đủ scoped → no · expression chưa giải được và thiếu direct wildcard → unknown. Token trích trong chuỗi expression động chưa đủ kết luận. QA giữ statement index/Resource facts. `scripts/extract_finding_context_features.py:700-766`. | `ed5becef34fe`, Resource ở statement liên quan → `yes`. |
| `encryption_missing` · B | 145 S3 bucket | Tìm cấu hình default encryption inline/standalone linked đúng bucket. AES256 hoặc candidate inventory chứng minh thiếu **KMS-based control** → yes. Link/dynamic/module/algorithm unresolved → unknown · linked explicit KMS trong FAILED là conflict được raise. Schema cho no, nhánh FAILED chính hiện không phát no. QA inventory và control seen/absence. `scripts/context_evidence.py:615-778`. | `5c693b23d264`, `aws_s3_bucket.static_assets_primary`, evidence AES256, KMS control chưa thỏa → `yes`. |
| `logging_missing` · B | CKV2_AWS_11, VPC | Tìm `aws_flow_log` và link `vpc_id` đến đúng VPC trong candidate. Đủ bằng chứng không có linked control → yes · unresolved link/module → unknown · linked log trong FAILED là conflict. Schema cho no · nhánh FAIL chính hiện không phát no. QA affected VPC và candidate-wide inventory. `scripts/context_evidence.py:781-842`. | `4cbd8fac538d3`, `aws_vpc.main`, `flow_log_declarations=[]`, `modules=[]` → `yes`. |

Ma trận rút gọn và số finding, theo `dataset/main/context/rule_context_applicability.csv`, `results/main_context_features/features_v1.csv` và `results/main_benchmark/benchmark_v1.csv` → `check_id`. Mọi hàng có `resource_role`. Các biến không liệt kê là NA.

| Rule ID | Ý nghĩa scope | Applicable bổ sung | Phase 3 | Benchmark |
|---|---|---|---:|---:|
| CKV_AWS_130 | Subnet tự gán public IP | internet_exposure, reachability, public_access | 87 | 76 |
| CKV_AWS_382 | Egress không giới hạn | reachability | 83 | 81 |
| CKV_AWS_260 | HTTP ingress từ Internet | internet_exposure, reachability, public_access | 21 | 21 |
| CKV_AWS_38 | EKS public endpoint | internet_exposure, reachability, public_access | 16 | 15 |
| CKV2_AWS_6 | S3 Public Access Block | public_access | 26 | 12 |
| CKV_AWS_145 | KMS S3 default encryption | encryption_missing | 30 | 12 |
| CKV_AWS_355 | Wildcard Resource trong IAM | privilege_impact, wildcard_resource | 21 | 19 |
| CKV_AWS_290 | IAM write permissions bị rule flag | privilege_impact, wildcard_action, wildcard_resource | 18 | 16 |
| CKV_AWS_117 | Lambda ngoài VPC | chỉ resource_role | 12 | 5 |
| CKV2_AWS_11 | VPC flow logging | logging_missing | 55 | 43 |

## Các phép biến đổi dùng để ghi nhãn mũi tên

| Mũi tên | Schema trước → sau, khóa, dữ liệu giữ/không chuyển và QA | Ví dụ thật |
|---|---|---|
| DP04 → DP05 | Terraform HCL + manifest lineage → scanner JSON có `summary`, `results.failed_checks[]` → raw CSV có flattened fields. Link bằng candidate + source SHA · toàn bộ code block/scanner entity có ở JSON, mũi tên CSV mang observation và span/evaluated keys. Validate status, hash và số occurrence. | `simple__gpt-5__aws-tf-005/main.tf` → raw `CKV2_AWS_11`, `aws_vpc.main`, `FAILED`, `[47, 56]` · raw JSON sample trong [từ điển](DATA_DICTIONARY.md). |
| DP05 → DP06 | Raw CSV + summary + manifest → stable hash IDs, derived type/name/span/namespace. Giữ rule/address/file_path scanner và source SHA, giữ kỳ vọng lượng dòng và unique IDs. | `/main.tf`, `[47, 56]` → `line_start=47,line_end=56,resource_type=aws_vpc,finding_id=4cbd8fac…`. |
| DP06 → DP07 → DP08 | Filter theo frozen `check_id` · raw facts + candidate source + matrix/taxonomies → feature/evidence schema. Kèm sha source/span, bảo toàn IDs · raw severity và upstream density counts không đi vào vector technical. | `CKV2_AWS_11` + VPC candidate inventory → `logging_missing=yes,resource_role=network,reachability=not_applicable`. |
| DP09 → DP10 → DP11 | Feature rows → group đủ finding → scope manifest → context CSV 1:1 trên artifact. Tạo namespace mới `P4V1-Sxxx`, keep task/family · identity finding không đổi. | `simple__gpt-5__aws-tf-005`, count 4 → `P4V1-S001`, family `aws-tf-005`, CTX02 `dev/low/high`. |
| DP11 + DP09 + DP06 + DP04 → DP12 → DP13 → DP14 | Context join theo artifact, normalized facts theo finding, excerpt theo path/span → blind rows → blank template → rank/rationale/confidence/provenance. Validate exact packet population và ranks. Chỉ các cột allowlist vào blind packet. | `P4V1-S001` / `4cbd8fac…` / `main.tf:47–56`, display 4 → `human_rank=4` (display order là trường độc lập). |
| DP14 → DP15 | `human_rank` + số dòng trong scenario → hai trường số và metadata freeze · giữ rank/IDs, kết quả derivation không mang rationale/confidence. | Rank 4, N=4 → relevance 0, target 0.0. |
| DP15 + DP09 + DP11 + DP07 → DP16 | 1:1 finding target/feature/metadata + n:1 scenario context → benchmark raw 43 cột. Giữ source scenario riêng, bỏ excerpt/evidence JSON đầy đủ khỏi row, tái join được ở các bảng nguồn. | Example benchmark `P4V1-S001`, finding `4cbd8fac…`, `logging_missing=yes`, `scanner_severity_raw=""`, target 0.0. |
| DP16 + DP17 + DP18 → DP19 | Benchmark + family fold lookup + rule severity lookup → hợp đồng X/y/group. Không dựng thêm dữ liệu huấn luyện trong sơ đồ. | Ví dụ rule `CKV2_AWS_11` tra `severity_numeric=2` D-022 · `priority_target_norm=0.0` đi vào y. |

## Các profile business context

| Profile | environment | asset_criticality | data_sensitivity | Số scenario |
|---|---|---|---|---:|
| CTX01 | dev | low | low | 5 |
| CTX02 | dev | low | high | 5 |
| CTX03 | dev | high | low | 5 |
| CTX04 | dev | high | high | 5 |
| CTX05 | prod | low | low | 5 |
| CTX06 | prod | low | high | 5 |
| CTX07 | prod | high | low | 5 |
| CTX08 | prod | high | high | 5 |

Profile cân bằng ở cấp artifact/scenario. Số finding/profile lần lượt 27, 53, 40, 30, 38, 47, 38, 28. Điều kiện business là metadata gán có kiểm soát, không suy từ tên hay trạng thái runtime. [Allocator](../../../scripts/build_phase4_scenario_context.py:21) · [Benchmark, `context_profile_id`](../../../results/main_benchmark/benchmark_v1.csv)

### Giới hạn cần giữ trên sơ đồ

Tập chính điều kiện hóa trên Tier A, rule scope và finding density. Không suy rộng sang toàn bộ nguồn đa định dạng, mọi IaC Terraform hoặc unseen rules. Quan sát Checkov và evidence tĩnh mô tả cấu hình trong scope được kiểm, không đo risk thực tế sau triển khai. Ground truth là thứ tự remediation trong scenario theo nghiên cứu, với AI assistance, adjudication và ranh giới tie-break được ghi. Bằng chứng input/evidence và label có thể chia sẻ semantics, nên giữ blind packet và kiểm provenance trên sơ đồ. Chưa xác minh builder lịch sử của một số artifact, license theo từng seed, archive bất biến, hoặc implicit Checkov config. [`docs/THESIS_CONTEXT.md:10426-10525,10623-10680,13115-13183`](../../THESIS_CONTEXT.md:10426) · [`docs/dataset_source_provenance.md:131-149,244-278`](../../dataset_source_provenance.md:244) · [Kiểm toán nguồn](SOURCE_AUDIT.md)
