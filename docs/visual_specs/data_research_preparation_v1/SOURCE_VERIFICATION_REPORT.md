# Báo cáo xác minh nguồn

**Kết luận** `READY_FOR_DIAGRAM`. Bên nhận có đủ dependency, cardinality, định danh và giới hạn để vẽ pipeline offline. Các mục `UNVERIFIED` dưới đây giới hạn tuyên bố về provenance/tái lập lịch sử, và đã hiện diện trong handoff. Trạng thái READY áp dụng cho đặc tả dựng ảnh.

## Kết quả đối chiếu

| Thành phần | Trạng thái | Bằng chứng và giới hạn |
|---|---|---|
| Nguồn GenIaC-SecBench | PASS | HEAD local khớp revision `a9f0b979176e9127aa60c8e8197d03d9fffdda58` · 100 tasks từ 60+40 entries, 1.196 generated records, 12 model configurations · metadata 836 Terraform/120 CloudFormation/120 ARM/120 Kubernetes. `dataset/main/sources/geniac-secbench/summary_reports/master_results.csv` → `iac_format,model` · `prompts/{scenarios,scenarios_complex}.json` → `id,provider,tool`. [Bài báo upstream v2](https://arxiv.org/abs/2608.28021v2) |
| Phạm vi ứng viên và sai format | PASS / CONFLICT | 240 tuple khớp prefix upstream. 3 task CloudFormation có prefix `complex-aws-tf` và tạo 36 YAML · tập 204 khác khớp AWS + Terraform theo prompt và tập `.tf`. So sánh 20 tasks/candidate selection và 17 tasks/HCL inventory. `results/source_corpus/geniac_aws_candidate_inventory.csv` → `scenario_id,detected_format,artifact_path` · AU01. |
| Số vendors và generator inventory 240 | CONFLICT / UNVERIFIED | README local ghi 4 vendors, preprint v2 ghi 6. Dùng 12 config IDs được kiểm từ master. Source sinh chính xác `geniac_aws_candidate_inventory.csv` và classifier chưa xác minh. [AU02–AU03](SOURCE_AUDIT.md#phân-loại-phát-hiện-và-xử-lý-tài-liệu) |
| HCL, validation, các tier | PASS | 204 → 171 parseable → 111 validate PASS · 2 thiếu surface → 109 A. Manifest 240 có 60 B / 36 wrong format / 33 malformed / 2 non-actionable. Kiểm SHA 240/240 source, 109/109 Tier A copy, 169/169 extended copy. 239 source SHA duy nhất · cặp trùng byte thuộc non-actionable. `dataset/main/manifests/geniac_corpus_manifest.csv` → `artifact_path,sha256,corpus_tier` · `scripts/build_geniac_corpus_manifest.py:174-313`. |
| Checkov raw và flatten | PASS | 109 local JSON khớp cả byte lengths lẫn SHA. Multiset gồm candidate, check, resource, path, span và disposition khớp chính xác flat CSV 1.706 rows. 109 SCAN_OK, 5.029 passed, 0 skipped/parsing errors. `dataset/main/manifests/geniac_checkov_raw_sha256.csv` → `raw_json_path,size_bytes,sha256` · `results/security_scans/checkov/geniac_tier_a/{scan_summary,findings_raw}.csv`. |
| Scan infrastructure và license lịch sử | UNVERIFIED | Cấu hình Checkov ngầm, vị trí immutable archive đầy đủ, proof binary/package lịch sử và independent license per-seed thiếu bằng chứng. Các raw JSON local hiện có · số file raw Git-tracked bằng 0. `docs/dataset_source_provenance.md:131-149,199-242,244-278`. |
| Normalization và danh tính | PASS | Tính lại 1.706 SHA finding IDs từ raw tuples, khớp 1.706 unique normalized rows. Cột native severity rỗng. Code dùng assertions để phát hiện ID trùng. `scripts/normalize_geniac_checkov_findings.py:220-264,342-378` · normalized CSV → `finding_id,scanner_severity`. |
| Scope, input Phase 3 và matrix | PASS | 10 rules, 369 IDs giống nhau giữa matrix-filtered input, metadata và features. Tái dựng input CSV trong bộ nhớ đúng SHA closeout · artifacts metadata có hash khác và đã join đúng. Matrix 10×9, features và benchmark không có NA/applicability mismatch. `results/main_context_features/feature_validation_report.md:7-36` · `dataset/main/context/rule_context_applicability.csv` · `results/main_benchmark/benchmark_v1.json` → `sources.finding_metadata`. |
| Feature evidence và acceptance | PASS | SHA canonical và SHA hai implementation files khớp checkpoint. Schema/general/evidence validators chạy chỉ đọc đều PASS. 369 records/3.321 cells, 1.031 applicable, 2.290 NA, 216 unknown. Validator evidence kiểm 5.963 source refs. Semantic audit 369 automated/662 manual verified là acceptance lịch sử, được dẫn từ report. `results/main_context_features/feature_validation_report.md:36-105`. |
| Tier-3 và context assignment | PASS | Validators D-014/D-015 PASS: 81/369 → 40 artifacts/300 findings/10 exact task families · 41/69 Phase-3-only · 40 unique contextual scenarios · mỗi CTX01–08 có 5 và không lặp trong family. `dataset/main/manifests/phase4_tier3_scope_v1.csv` → `selected,finding_count,family_id` · `dataset/main/context/phase4_scenario_context_v1.csv` → `scenario_id,context_profile_id`. |
| Blind packet và frozen annotation | PASS | Packet/completed validators PASS, đủ 300 rows/40 scenarios và 1.500 human field cells đã điền. Kiểm rank là tập 1..N đúng từng scenario. Frozen provenance ghi AI-assisted, researcher-adjudicated · 296 AI_DRAFT và 4 A1 là markers. `phase4_annotation_freeze_v1.json` → `ground_truth_description,final_global_qa` · `annotation_v1.csv` → `annotator_id,human_rank`. |
| Số người gán nhãn độc lập | UNVERIFIED | Một researcher có trách nhiệm phê duyệt được tài liệu hóa · các lượt AI assistance và cross-review không tạo bằng chứng second independent blind annotator hoặc IAA. Những kế hoạch lịch sử về independent annotation không dùng làm kết quả. `docs/DECISIONS.md:1647-1813` · AU07. |
| D-019 targets | PASS / UNVERIFIED | Recompute trong bộ nhớ công thức, values và ranks khớp 300/300 · grade `3/2/1/0 = 40/40/40/180`. N=3..29. Artifact và nguồn freeze đúng hash. Entry point tạo historical CSV chưa xác minh. `results/main_annotation/phase4_derived_targets_v1.json` → `source_annotation,priority_target_norm,relevance_grade`. |
| D-020 benchmark assembly | PASS / UNVERIFIED | File 300×43 đúng hash. Exact joins và keys đối chiếu cả 300: feature/target/metadata 1:1, context n:1, membership đúng packet/annotation, đủ 40 scenarios và 10 families. 300 native severity rỗng · benchmark technical 184 unknown trong 870 applicable, 1.830 NA. Builder lịch sử chưa xác minh. `results/main_benchmark/benchmark_v1.json` → `benchmark,join_contract,sources`. |
| D-021 / D-022 sidecars | PASS / UNVERIFIED | 10 family rows phủ đúng 40 scenario và 300 findings, ghi 5 fold IDs · severity chứa đúng 10 checks theo 6×2 và 4×3. Bảng tra và freeze records khớp sidecars, chưa xác minh builder lịch sử. `results/main_benchmark/{family_fold_manifest_v1,severity_mapping_v1}.json` → `family_fold_manifest,mapping_artifact`. |
| Hợp đồng downstream | PASS | y đọc `priority_target_norm` · `relevance_grade` dành cho ranking utility. 12 context + severity lookup cho X của RF chính. Giữ `scenario_id` và `family_id` cho grouping và split. `scripts/evaluate_random_forest_v1.py:48-55,177-196,250-256,340-355`. |
| Đồng bộ tài liệu sơ đồ | PASS | JSON parse được, 24 node IDs duy nhất (19 stage, 1 contract, 4 branch endpoints) và 39 cạnh hợp lệ. Đối chiếu Mermaid theo node IDs và toàn bộ cặp from/to · graph không có chu trình. Kiểm cấu trúc văn bản và liên kết · chưa kiểm kết quả render bằng Mermaid engine. |

## Freeze digests đối chiếu chính

| Artifact | SHA-256 |
|---|---|
| `results/main_context_features/features_v1.csv` | `67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164` |
| `dataset/main/manifests/phase4_tier3_scope_v1.csv` | `76a1397a39a62edb3aa060674a4a81952e62da65372bc4afb34c06d7bed1bb5d` |
| `dataset/main/context/phase4_scenario_context_v1.csv` | `e6cbc4b847b82a6eba09b06deab7375bb8a63ae215029c8354465fdadb7ce95a` |
| `results/main_annotation/annotation_packet_v1.csv` | `3894be3e5817cef31da5cb7034048f9070dd4cd7c093b4249c8afcf6359d77b8` |
| `results/main_annotation/annotation_v1.csv` | `ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d` |
| `results/main_annotation/phase4_derived_targets_v1.csv` | `74204c64b2cf4fbda2c130d6afa5ae76248cc6740b075c1ba51f658374c9fbde` |
| `results/main_benchmark/benchmark_v1.csv` | `17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a` |
| `results/main_benchmark/family_fold_manifest_v1.csv` | `b426135b519add4ec80b339cab77ce191c5506d39e7932b043b9dddaf1b9788a` |
| `results/main_benchmark/severity_mapping_v1.csv` | `6d765ab79b58c11ea1d65eef85f3429d74fef5f7a2ebcec3ff3fcaca160e4b9f` |

Nguồn đối chiếu là SHA ghi ở `docs/CURRENT_STATE.md:11-23,34-378`, `results/main_benchmark/benchmark_v1.json` → `benchmark,sources`, và sidecar của benchmark, annotation freeze, derived targets, family fold và severity mapping.

## Kiểm tra chạy lại trên artifacts chỉ đọc

- `validate_context_schema.py` — PASS, 3 business/9 technical, 10 rules.
- `validate_finding_context_features.py --input results/main_context_features/features_v1.csv --findings dataset/main/research_scope/research_scope_findings.csv` — PASS, 369 references, 0 errors/0 warnings.
- `validate_context_evidence.py --input results/main_context_features/features_v1.csv` — PASS, 767 hash refs và 5.196 source literals, 0 errors/0 warnings.
- `validate_phase4_tier3_scope.py` và `validate_phase4_scenario_context.py` — PASS, 0 errors/0 warnings.
- `validate_phase4_annotation_packet.py` và `validate_phase4_annotation.py --state completed` — PASS, 300 rows mỗi bảng, 0 errors.

Các lệnh được gọi với `.venv/bin/python -B`. Phép kiểm còn gồm đọc CSV/JSON, băm file và tái lập logic join/target trong bộ nhớ. Historical QA records được dẫn riêng. Lần kiểm toán này tạo các file đặc tả trong thư mục hiện tại.
