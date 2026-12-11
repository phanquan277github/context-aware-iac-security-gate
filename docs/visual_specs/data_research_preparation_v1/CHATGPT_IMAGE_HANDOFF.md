# Prompt dựng ảnh — Part 1 · Data & Research Preparation

## Brief giao cho công cụ dựng ảnh

Dựng **một ảnh sơ đồ kiến trúc và luồng dữ liệu** cho đề tài “Context-Aware Machine Learning for Security Risk Prioritization of GenAI-Generated Terraform”. Tiêu đề trên ảnh **PART 1 — DATA & RESEARCH PREPARATION**. Phụ đề **Từ GenAI-generated AWS Terraform đến benchmark xếp hạng ưu tiên khắc phục**. Đối tượng đọc mới học AI/ML, cần thấy nguồn dữ liệu, bộ lọc, quan sát Checkov, cách sinh predictors, cách tạo ground truth và đầu ra bàn giao. Chữ trên ảnh dùng tiếng Việt. Giữ nguyên tên công cụ, identifiers, field names và câu lệnh. Mọi nội dung dưới đây đã được đối chiếu với snapshot nghiên cứu. Đường dẫn là tham chiếu in nhỏ hoặc dùng cho chú giải, không cần truy cập repository để dựng ảnh.

### Bố cục

- **Một canvas 16:9 hoặc A3 landscape**, có thể dùng A3 để ưu tiên chữ đọc được. Đọc từ trái sang phải qua 5 cụm có tiêu đề ngắn: **Nguồn**, **Corpus & Checkov**, **Features & Scope**, **Annotation & Targets**, **Benchmark & ML handoff**. Bốn swimlane chức năng đi xuyên qua cụm: **Nguồn dữ liệu**, **Xử lý tự động**, **Đầu vào do nghiên cứu quy định**, **Artifacts & QA**.
- Đặt đường chính ở giữa. Đặt exclusions/tham chiếu trên một dải xám, các inputs/QA lên dải phụ. Tại DP09 và DP11, tách dây sang annotation và dây sang benchmark assembly. DP07 có một dây metadata trực tiếp sang assembly riêng khỏi dây Phase-3 input. DP17 và DP18 là hai lookup độc lập về dữ liệu, sau checkpoint benchmark. Cả hai đi vào DP19.
- Dùng xanh lam cho nguồn/data. Xanh ngọc cho xử lý tự động. Tím cho QA/freeze. Hổ phách cho research/manual. Xám cho dữ liệu ngoài downstream của bước lọc. Xanh đậm cho output. Đường liền mang dữ liệu chính, đường đứt cho nhánh/reference/validation, mũi tên đậm cho bước người nghiên cứu, và đường xám hướng về nhánh rejected. Ghi khóa ngay trên cạnh merge. Giữ chữ số đọc được.
- IDs `DP01…DP19`, `C01`, `R01…R04` dùng để tham chiếu node. Có thể in nhỏ phần ID. Artifact dùng glyph tệp, filter dùng hình thoi khi đủ chỗ, researcher dùng viền hổ phách rõ. Status **research procedure** ở DP02, DP14–DP18. Các node có bước xử lý code xác minh ghi **automated**. DP09 có cả validator tự động và semantic review. DP13 là template lịch sử. Các mục `NOT VERIFIED` dùng icon ghi chú, không vẽ thành chương trình tự động.

## Inventory để vẽ

Mỗi dòng dưới đây đủ cho một hộp. Có thể dùng phần ngắn sau mũi tên làm subtitle. Số lượng ở các cấp dùng đúng đơn vị.

| ID | Nhãn hiển thị | Đầu vào → biến đổi → đầu ra |
|---|---|---|
| DP01 | Snapshot GenIaC-SecBench | Nguồn của Animesh Shaw trên Hugging Face, revision `a9f0b979176e9127aa60c8e8197d03d9fffdda58`. **1.196 bản sinh**, **100 task**, **12 cấu hình** · `master_results.csv` gắn nhãn 836 Terraform và 120 mỗi format CloudFormation, ARM, Kubernetes. Output `generated/.../main.*` + prompts + model/task metadata. |
| DP02 | Kiểm kê ứng viên | Đối chiếu master/prompt/source theo hai prefix `aws-tf-` và `complex-aws-tf-` → **240 ứng viên, 20 task**. `main.tf` inventory riêng có **204 file**. 36 YAML đến từ ba task CloudFormation có prefix gây nhầm. Tên script tạo inventory 240 chưa xác minh. |
| DP03 | Parse HCL và kiểm bề mặt | **204 .tf → 171 parseable, 33 malformed**. `terraform fmt -check` exit 0/3 · `hcl2` đếm resource/module. Deployable surface cần ≥1 resource hoặc module. Output parse/structure CSV và candidate roots. |
| DP04 | Validate và phân tier | Candidate roots và inventory 240 → `terraform init` rồi `terraform validate` → manifest SHA-256 và source Tier A. **111 validate PASS** · 2 thiếu surface · **109 Tier A**. Extended **169 = 109 A + 60 B**, chỉ Tier A đi scanner chính. |
| DP05 | Checkov 3.3.17 | **109 Tier A roots** → quét `main.tf`, Terraform framework, không tải module ngoài → raw JSON + scan summary + failed-row CSV. **1.706 failed observations**, 5.029 passed checks · 107 artifact có failed, 2 không có. Passed là summary count, không phải ML rows. |
| DP06 | Chuẩn hóa finding | Raw rows + metadata qua `candidate_id` → tách type/name/span, giữ Checkov ID/address/path, `finding_id = SHA-256(candidate, rule, resource, path, line range)` với dấu pipe → **1.706 unique findings, 146 rules**. Assert uniqueness · không vẽ step merge/drop duplicates. |
| C01 | Feature contracts | Applicability matrix `check_id × 9`, schema 1.1, Evidence d009-v1, IAM d008-v1 và role d010-v1. Dây policy vào DP07–DP09, business domains vào DP11. |
| DP07 | Lọc 10 rule nghiên cứu | 146-rule catalog + allowlist → **369 findings, 81 artifacts, 14 tasks, 9 resource types**. Hai payload 369: input Phase 3 lọc từ normalized CSV bằng matrix · metadata research-scope bổ sung domain/priority để join benchmark. |
| DP08 | Trích technical context | Finding + HCL theo `candidate_id`/span + contracts → 9 biến tĩnh, dữ liệu rule-specific và `feature_evidence` JSON. `unknown` = applicable nhưng thiếu evidence · `no` = kết luận âm có evidence · `not_applicable` = matrix False. |
| DP09 | QA và freeze features | Validators + semantic audit → `features_v1.csv`, **369 × 9 = 3.321 technical cells**, 1.031 applicable (gồm 216 unknown), 2.290 NA · 369 extracted. Audit trong applicable gồm 369 automated-verified và 662 manual-verified. |
| DP10 | Chọn Tier-3 | Group theo artifact, giữ toàn bộ findings nếu có **≥3** → **40 artifact, 300 findings, 10 exact task families** · 20 artifact có ≥5. `family_id` là upstream task, bao gồm nhiều model outputs của cùng task. |
| DP11 | Gán business context | 40 selected artifacts + 8 profile nghiên cứu → deterministic balanced allocation → **40 scenario P4V1-S001…S040**. Mỗi artifact nhận đúng 1 profile, mỗi profile 5 artifacts, trong mỗi family profile phân biệt. Domains `dev/prod × low/high × low/high`. |
| DP12 | Blind annotation packet | D-014 scope + context + normalized finding + feature identity/source refs + Terraform excerpt → 300 blind packet rows. Hiện rule/resource/span và business context · ẩn model sinh, severity, feature vector sẵn, ranks, labels, folds và mọi baseline/ML outputs. |
| DP13 | Recording template | Packet IDs và display order → template 300 rows, `rubric_version=annotation-v1.0` · cột người chấm chờ điền. |
| DP14 | Xếp hạng và freeze ground truth | Xem toàn bộ findings trong scenario, so sánh urgency và evidence → `human_rank` duy nhất 1..N, rationale, confidence. AI hỗ trợ, researcher phân xử cuối. Kiểm cấu trúc và global QA → `annotation_v1.csv` frozen · 13 cutoff flags review, 9 weak/forced tie-breaks giữ nguyên. |
| DP15 | Hai giá trị từ rank đã khóa | `human_rank + N` → `relevance_grade` cho NDCG (1→3, 2→2, 3→1, 4+→0) và `priority_target_norm=(N-rank)/(N-1)` cho hồi quy. N=1 defensive 1.0, benchmark thật 3–29. Hai cột này cùng provenance D-018. |
| DP16 | Ghép và freeze benchmark v1 | Join `finding_id` 1:1 cho target, frozen features, metadata · join `scenario_id` n:1 cho business/family. Giữ `source_scenario_id` cho task upstream. Output **300 × 43, 40 scenario, 10 family, 10 rule, 9 resource types**. 12 raw context columns. |
| DP17 | Family-fold lookup | `family_id` → `evaluation_fold`, 10 family rows, 5 fold IDs, mỗi family một test assignment. Metadata cho đánh giá phía sau. |
| DP18 | Severity lookup của nghiên cứu | `check_id` → `severity_numeric`, 10 rules, 4 HIGH (=3), 6 MEDIUM (=2). `scanner_severity_raw` trống cả 300 benchmark rows · study-defined mapping giữ tệp riêng. |
| DP19 | Bàn giao ML Training & Evaluation | 3 tệp frozen: benchmark CSV, fold manifest CSV, severity mapping CSV. **X** 3 business + 9 technical, RF chính thêm một severity lookup · **y** `priority_target_norm` · **reference/group** `human_rank`, `relevance_grade`, `scenario_id`, `family_id`. |
| R01 | Tham chiếu upstream | Checkov/Trivy/KICS upstream và human-reference data. Dừng ở nhánh provenance. Nguồn thứ cấp và pilot/contrastive cũng nằm ngoài MAIN. |
| R02 | Ngoài Tier A | **131 ứng viên** = 60 Tier B + 36 wrong format + 33 malformed HCL + 2 non-actionable. Giữ lý do trong manifest · Tier B có bản extended. |
| R03 | Ngoài 10 rule | **1.337 failed observations** được giữ trong normalized corpus đầy đủ. |
| R04 | Mật độ thấp | **41 artifact, 69 finding** không vào Tier-3 · các feature rows vẫn nằm ở Phase 3. |

### Các mũi tên và điều kiện

| Cạnh | Dữ liệu / định dạng / khóa |
|---|---|
| DP01 → DP02 | Master CSV + prompts JSON + IaC · đối chiếu tuple `complexity,model,upstream scenario_id`. |
| DP01 → R01 | Nhánh tham chiếu upstream scans + human source. |
| DP02 → DP03 · DP02 → DP04 | 204 HCL cho parse · inventory CSV 240 đi thẳng vào manifest qua `candidate_id`. |
| DP03 → DP04 | Parse/structure CSV + 171 roots, `candidate_id`. |
| DP04 → R02 · DP04 → DP05 | Sai tier tách riêng · Tier A original HCL + manifest SHA cho scan. |
| DP05 → DP06 · DP04 → DP06 | 1.706 failed CSV + summary, cộng source metadata qua `candidate_id`. |
| DP06 → DP07 · DP07 → R03 | Full normalized CSV được lọc theo `check_id`. |
| C01 → DP07, DP08, DP09, DP11 | Matrix cho scope · schema/taxonomy/evidence cho feature và QA · domain business cho allocation. |
| DP04 → DP08 · DP07 → DP08 · DP08 → DP09 | Candidate HCL + 369 input rows → technical CSV có evidence → freeze. |
| DP09 → DP10 · DP10 → R04 · DP10 → DP11 | Features group theo artifact, tách <3 · 40 selected artifact/family IDs đi allocate. |
| DP10, DP11, DP09, DP06, DP04 → DP12 | Scope membership, business qua `artifact_id`, finding refs và normalized facts qua `finding_id`, HCL qua path/span. |
| DP12 → DP13 · DP12, DP13 → DP14 | Packet evidence và template recording keys · nhánh researcher. |
| DP14 → DP15 → DP16 | Frozen human_rank → derived labels CSV → base 300 rows của assembly. |
| DP09, DP07, DP11 → DP16 | Technical và research-scope metadata qua `finding_id` 1:1 · business qua contextual `scenario_id` n:1. |
| DP16 → DP17, DP18, DP19 · DP17, DP18 → DP19 | Frozen benchmark · family membership và check IDs tạo hai lookup sidecar · bàn giao CSV chính + lookup. |

### Insets nội dung nếu đủ chỗ

**0. Vì sao AWS Terraform.** HCL có cấu trúc để kiểm tra tĩnh và truy theo resource/path/span. Giới hạn AWS Terraform giúp giữ cùng loại evidence, miền cloud và scanner cho nghiên cứu. Có thể ghi các họ model ở dải provenance: Claude (Opus standard, CoT, thinking và Sonnet), Gemini (3.1 Pro và 3.7 Flash), GPT (4o, 5 và 5 thinking), Llama 3, Mistral, Phi-3. Các họ model là nguồn sinh artifact. D-014 gom leakage families theo ID task chính xác. Số vendor giữa README và bài báo upstream khác nhau, nên chỉ ghi **12 cấu hình**.

**1. Profile và hai namespace.** Dùng công thức `2×2×2` và mỗi ô 5 artifacts. CTX01–08 lần lượt là `dev/low/low`, `dev/low/high`, `dev/high/low`, `dev/high/high`, `prod/low/low`, `prod/low/high`, `prod/high/low`, `prod/high/high`. `source_scenario_id` là ID upstream task. `scenario_id` là định danh của artifact và assigned context trong benchmark.

**2. Mini matrix.** Mọi rule dưới đây dùng `resource_role`. Applicable thêm:
- `CKV_AWS_130/260/38`: `internet_exposure,reachability,public_access`.
- `CKV_AWS_382`: `reachability` theo egress.
- `CKV2_AWS_6`: `public_access`.
- `CKV_AWS_145`: `encryption_missing` theo KMS default encryption.
- `CKV_AWS_355`: `privilege_impact,wildcard_resource`.
- `CKV_AWS_290`: `privilege_impact,wildcard_action,wildcard_resource`.
- `CKV_AWS_117`: chỉ `resource_role`.
- `CKV2_AWS_11`: `logging_missing`.

**3. Trace thật qua các cột.** `simple__gpt-5__aws-tf-005/main.tf` → Checkov `CKV2_AWS_11`, `aws_vpc.main`, lines 47–56, FAILED, native severity null → `finding_id=4cbd8fac538d3…` → `resource_role=network,logging_missing=yes,reachability=not_applicable` → `P4V1-S001,CTX02,dev/low/high` → `human_rank=4,N=4` → `relevance_grade=0,priority_target_norm=0.0`. Bên lookup D-022 ghi `CKV2_AWS_11 → severity_numeric=2`. Các data object trên mũi tên gồm HCL artifact, raw/normalized finding, feature+evidence, assigned context, rank, derived labels và benchmark row.

### Chú thích bắt buộc

- **Quan sát scanner** là trạng thái rule trên cấu hình. **ground truth** là thứ tự ưu tiên do researcher phê duyệt trong scenario.
- **Technical context** truy về Terraform/scanner evidence. **business context** là metadata được gán trước, một profile cho mỗi artifact trong MAIN.
- Scope AWS Terraform + Tier A + 10 rules + ≥3 findings tạo ra benchmark có điều kiện. Prompt upstream cũng có thể yêu cầu security state.
- Subjectivity, weak tie-break tại rank 3/4 và overlap giữa evidence/feature semantics ảnh hưởng cách đọc ground truth. Initial blind packet và annotation freeze là ràng buộc provenance.
- Thiếu historical generator riêng cho inventory 240/targets/benchmark/fold/severity artifacts. Raw Tier-A JSON local khớp checksum. Immutable archive, implicit Checkov config và license độc lập từng seed còn chưa rõ. Tóm ở một note nhỏ **Giới hạn provenance**.
- Các labels `human_rank`, `relevance_grade`, `priority_target_norm` mang ba vai trò riêng. Dừng sơ đồ ở handoff. Giữ Security Gate inference, D-040/P8 fixtures, training, đánh giá và các kết quả model ngoài ảnh.

## Chân trang nguồn

In dòng ngắn **GenIaC-SecBench snapshot · Feature Spec v1.0 · D-013–D-022 · benchmark v1**. Nếu bố cục cho phép, thêm source tag rút gọn cho các cụm:

| Cụm | Reference để tra |
|---|---|
| Upstream/tiers | `GenIaC-SecBench/summary_reports/master_results.csv` → `iac_format` · `dataset/main/manifests/geniac_corpus_manifest.csv` → `corpus_tier,sha256` · `scripts/build_geniac_corpus_manifest.py:174-313`. |
| Scan/normalization | `scripts/scan_geniac_tier_a_checkov.py:205-244,399-461` · `scripts/normalize_geniac_checkov_findings.py:220-246,342-389` · `run_metadata.json` → `artifacts_scanned,findings_extracted`. |
| Technical | `dataset/main/context/rule_context_applicability.csv` · `scripts/extract_finding_context_features.py:821-1127,1201-1243` · `results/main_context_features/feature_validation_report.md:36-105`. |
| Business/annotation/targets | `docs/THESIS_CONTEXT.md:12968-13215` · `scripts/build_phase4_scenario_context.py:21-41,78-172` · `scripts/build_phase4_annotation_packet.py:142-196` · `phase4_annotation_freeze_v1.json` → `final_global_qa`. |
| Benchmark/handoff | `results/main_benchmark/benchmark_v1.json` → `benchmark,join_contract,sources` · `family_fold_manifest_v1.csv` và `severity_mapping_v1.csv` · `scripts/evaluate_random_forest_v1.py:177-196,250-256,340-355`. |

Nguồn công bố [GenIaC-SecBench](https://huggingface.co/datasets/AnimeshShaw/GenIaC-SecBench) · [Bài báo upstream v2](https://arxiv.org/abs/2608.28021v2).
