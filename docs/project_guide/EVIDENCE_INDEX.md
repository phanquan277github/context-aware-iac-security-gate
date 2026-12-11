# Evidence index — chống suy diễn vượt artifact

[Bắt đầu](00_START_HERE.md) · [Kiến trúc](01_ARCHITECTURE_AND_DATA_FLOW.md) · [Dữ liệu](02_DATASET_FEATURES_GROUND_TRUTH.md) · [Methods](03_METHODS_ML_AND_EVALUATION.md) · [Prototype](04_PROTOTYPE_GATE_AND_REPRODUCTION.md) · [Code](05_SOURCE_CODE_MAP.md) · [Tự học](06_DEFENSE_AND_SELF_STUDY.md)

## Snapshot và cách đọc trạng thái

Audit ngày **2026-10-12**, repository HEAD **`525ac03cf3692fe386bf740c7cb41e2644909c43`**. Cột Commit dùng:

- **H**: file tracked ở HEAD này, đọc current bytes; không phải khẳng định commit này là commit tạo artifact.
- **W**: working-tree snapshot trên HEAD này; nguồn liên quan untracked hoặc modified, **không có commit bảo toàn current contents**. Dùng acceptance ID/hash để trace nội dung.
- **S**: source repository revision riêng, không phải project HEAD.

`IMPLEMENTED`: có artifact/code phù hợp được đọc/đối chiếu. Không đồng nghĩa đã chạy lại toàn bộ experiments/tests. `DESIGNED_ONLY`: có kế hoạch nhưng không đủ artifact thực thi trong phạm vi audit. `NOT_VERIFIED`: thiếu hoặc chưa kiểm chứng bằng chứng cần thiết. `KNOWN_LIMITATION`: giới hạn phải giữ. `PARTIAL` chỉ dùng khi một phần evidence tồn tại nhưng chuỗi chưa đủ. Authority không phụ thuộc tracked/untracked.

## Claim → evidence

| Claim | Trạng thái | Nguồn cụ thể / symbol, section hoặc field | Commit | Decision/Evidence ID | Caveat |
|---|---|---|---|---|---|
| Hierarchy THESIS > DECISIONS > CURRENT_STATE > RULES > code | IMPLEMENTED | [AGENTS](../../AGENTS.md), Research Context Hierarchy | H | Governance | Editorial planning notes không normative |
| P8 đã accepted | IMPLEMENTED | [DECISIONS](../DECISIONS.md), D-040D–F; [acceptance](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json), accepted_timestamp_utc | W | d040-demo-evidence-v1-acceptance | Opening CURRENT_STATE còn checkpoint cũ |
| GenIaC URL/revision xác minh local | IMPLEMENTED | [provenance](../dataset_source_provenance.md); `dataset/main/sources/geniac-secbench/.git`, remote origin/HEAD | S: a9f0b979176e9127aa60c8e8197d03d9fffdda58 | GenIaC acquisition | Không audit mọi seed license hoặc upstream history |
| 240 candidates,109 Tier A | IMPLEMENTED | [manifest](../../dataset/main/manifests/geniac_corpus_manifest.csv), corpus_tier/include_main_evaluation; đếm CSV | H | Corpus manifest | Không gọi cả240 deployable |
| 109 scans,1,706 failed findings | IMPLEMENTED | [run metadata](../../results/security_scans/checkov/geniac_tier_a/run_metadata.json), [normalized CSV](../../dataset/main/findings/geniac_tier_a_checkov.csv), unique finding_id | H | GenIaC Checkov3.3.17 | 107 candidates có failed rows; raw/archive provenance riêng |
| 369 scope features,3,321cells,216unknown | IMPLEMENTED | [features_v1](../../results/main_context_features/features_v1.csv), chín feature columns | H | Main feature accepted checkpoint | 1,031applicable/2,290NA; không đồng nghĩa300 benchmark |
| 300/40/10 benchmark và43columns | IMPLEMENTED | [benchmark CSV](../../results/main_benchmark/benchmark_v1.csv), [manifest](../../results/main_benchmark/benchmark_v1.json), benchmark/join_contract | W | D-020 phase4-benchmark-freeze-v1 | 10families là observed, không mục tiêu kế hoạch lớn hơn |
| Artifact >=3 giữ toàn bộ finding; selection trước labels | IMPLEMENTED | [scope manifest](../../dataset/main/manifests/phase4_tier3_scope_v1.csv), [builder](../../scripts/build_phase4_tier3_scope.py), build_rows | H | D-014 | Không chọn theo metric |
| Một context/artifact,8profiles×5 | IMPLEMENTED | [context CSV](../../dataset/main/context/phase4_scenario_context_v1.csv), [allocator](../../scripts/build_phase4_scenario_context.py), allocate_profiles | W | D-015 | Controlled, không runtime business facts |
| AI-assisted researcher-adjudicated ranks | IMPLEMENTED | [freeze](../../results/main_annotation/phase4_annotation_freeze_v1.json), ground_truth_description/final_global_qa; [workflow](../annotation_workflow_v1.md) | W | D-017/D-018 | Không independent multi-rater consensus |
| Relevance3/2/1/0 và target(N-r)/(N-1) | IMPLEMENTED | [target manifest](../../results/main_annotation/phase4_derived_targets_v1.json), [target CSV](../../results/main_annotation/phase4_derived_targets_v1.csv) | W | D-019 | Labels không predictors; unique ranks có cutoff limitation |
| Family separation,5folds | IMPLEMENTED | [fold CSV](../../results/main_benchmark/family_fold_manifest_v1.csv); [RF](../../scripts/evaluate_random_forest_v1.py), validate_family_partition | W | D-021/D-028 | Không permanent external holdout |
| Applicability/unknown/NA phân biệt | IMPLEMENTED | [matrix](../../dataset/main/context/rule_context_applicability.csv), [extractor](../../scripts/extract_finding_context_features.py), as_bool/enforce_applicability | H | D-003/D-009 | Operational errors không uncertainty |
| IAM statement scope, không whole-policy substitute | IMPLEMENTED | Extractor extract_statement_blocks/analyze_iam_statement; [tests](../../scripts/test_extract_finding_context_features_iam_statement.py) | H | D-007 | Unsupported selection→unknown theo contract |
| Privilege potential capability, không resource breadth | IMPLEMENTED | [taxonomy](../../dataset/main/context/iam_action_capability_taxonomy.yaml), classify_privilege_impact | H | D-008 d008-v1 | Không effective runtime permissions |
| Resource role exact mapping | IMPLEMENTED | [taxonomy](../../dataset/main/context/resource_role_taxonomy.yaml), infer_resource_role | H | D-010 d010-v1 | Không implicit other/prefix/business purpose |
| Evidence source/scope/conclusion/reasons | IMPLEMENTED | [contract](../../dataset/main/context/feature_evidence_contract.yaml), [builder](../../scripts/context_evidence.py), build_evidence | H | D-009 d009-v1 | Shared implementation không independent semantic oracle |
| Network direction và resource-specific controls | IMPLEMENTED | context_evidence subnet_internet_route/inline_egress_decision/s3_kms_control_decision/vpc_flow_log_decision/eks_public_endpoint_decision; tests ở [code map](05_SOURCE_CODE_MAP.md) | H | D-011, accepted implementation checkpoints | Static supported constructs, không provider/runtime defaults |
| Missing S3 PAB không tự public | IMPLEMENTED | [definitions](../../dataset/main/context/feature_definitions.yaml), context_evidence s3_public_access_decision | H | D-012 | Access evidence khác missing preventive control |
| M1 study-defined severity, raw severity trống | IMPLEMENTED | [severity mapping](../../results/main_benchmark/severity_mapping_v1.csv), benchmark scanner_severity_raw | W | D-022 | Không native Checkov severity |
| M2 formula .45/.30/.25 | IMPLEMENTED | [policy](../../results/main_benchmark/contextual_baseline_policy_v1.json), [score_vector](../../scripts/evaluate_contextual_baseline_v1.py) | W | D-025 | Sensitivity variants secondary |
| M3/M4 inputs,params,OOF | IMPLEMENTED | [RF protocol](../../results/main_benchmark/random_forest_protocol_v1.json), make_pipeline/fit_predict_fold; [OOF CSV](../../results/main_ml/random_forest_v1_oof_scores.csv) | W | D-028/D-030 | M4 ablation, không promotion |
| Metrics đúng bảng chương03 | IMPLEMENTED | [M1 summary](../../results/main_baselines/severity_baseline_v1_summary.json) metrics; [M2](../../results/main_baselines/contextual_baseline_v1_summary.json) variants.primary; [RF](../../results/main_ml/random_forest_v1_summary.json) configurations | W | D-024/D-027/D-030 | Source-specific full precision, last-bit differences được nêu |
| Không CORE significant sau Holm | IMPLEMENTED | [stats summary](../../results/main_analysis/cross_method_comparison_v1_summary.json) comparisons; [acceptance](../../results/main_analysis/cross_method_comparison_v1_acceptance.json) | W | D-033 | Không equivalence proof; formal analysis post-result |
| CI family bootstrap descriptive,10k/seed20261007 | IMPLEMENTED | [comparison code](../../scripts/compare_phase4_methods_v1.py), cluster_bootstrap; [protocol](../../results/main_benchmark/cross_method_comparison_protocol_v1.json) | W | D-031/D-033 | CI không thay Holm decision |
| Diagnostics39harmful/1identical;12case scenarios | IMPLEMENTED | [D-036 acceptance](../../results/main_analysis/phase7_error_analysis_v1_acceptance.json), accepted_descriptive_summaries | W | D-036 | Definition-specific, không universal causal effect |
| Finding4cbd8fac… trace end-to-end | IMPLEMENTED | [source](../../dataset/main/corpus/geniac_tier_a/simple__gpt-5__aws-tf-005/main.tf)47–56; [raw JSON](../../results/security_scans/checkov/geniac_tier_a/raw/simple__gpt-5__aws-tf-005.json); benchmark/annotation/OOF cùng finding_id | H/W | P4V1-S001 / CKV2_AWS_11 | Scenario metric khác row prediction |
| D-038 full-data model300,not scientific evaluation | IMPLEMENTED | [metadata](../../results/prototype/model_v1/deployment_model_v1_metadata.json), deployment_model_scientifically_evaluated; [acceptance](../../results/prototype/model_v1/deployment_model_v1_acceptance.json) | W | D-038 | Không generalization claim mới |
| Trust trước joblib load | IMPLEMENTED | [trust.py](../../scripts/prototype_v1/trust.py), _verified_snapshots/load_accepted_model | W | D-039 | Task này kiểm bytes/metadata, không deserialize/predict |
| Actual CLI flags, không context JSON input | IMPLEMENTED | [runner](../../scripts/run_prototype_gate_v1.py), parser; `--help` exit0 | W | D-039 | Không bịa --context-json/--force |
| Gate presence-based0/10/20,không score threshold | IMPLEMENTED | [ranking_gate_schema](../../scripts/prototype_v1/ranking_gate_schema.py), gate_status/EXIT_CODES | W | D-039 | PASS không security guarantee |
| D-039176+36 tests PASS lịch sử | IMPLEMENTED | [acceptance](../../results/prototype/gate_v1/security_gate_v1_acceptance.json), acceptance_test_results | W | D-039 | Không rerun; không cộng bounded checks thành test cases |
| D-0407failed/4scored/3unsupported/0unscorable | IMPLEMENTED | [dev](../../results/prototype/gate_v1/demo_v1/context_dev.json), [prod](../../results/prototype/gate_v1/demo_v1/context_prod.json), counts | W | D-040D–F | Cùng fixture, không independent validation dataset |
| D-040 actual tools/model, ranks giữ nguyên | IMPLEMENTED | [execution A](../../results/prototype/gate_v1/d040_demo_evidence_v1/context-a-execution.json), [B](../../results/prototype/gate_v1/d040_demo_evidence_v1/context-b-execution.json), [acceptance](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json) contexts | W | D-040D–F | Không monotonic score hoặc causal claim |
| Raw demo Checkov stdout archive chưa đủ | KNOWN_LIMITATION | [evidence manifest](../../results/prototype/gate_v1/d040_demo_evidence_v1_manifest.json), [inventory](../../results/prototype/gate_v1/d040_demo_evidence_v1/evidence_inventory.json) | W | D-040 provenance limits | 15selected logs không thay raw scan JSON |
| Official demo source chỉ2.tf, không source lockfile | IMPLEMENTED | [main.tf](../../demo/terraform_v1/main.tf), [versions.tf](../../demo/terraform_v1/versions.tf), [fixture acceptance](../../results/prototype/gate_v1/d040_demo_fixture_v1_acceptance.json) accepted_candidate_artifacts_sha256 | W | D-040B-F | Temporary init lockfile không phải tracked fixture |
| Benchmark reconstruction một-command | NOT_VERIFIED | [benchmark manifest](../../results/main_benchmark/benchmark_v1.json) sources/join_contract; scripts inventory | W | D-019/D-020 | Không tìm đủ dedicated safe entrypoint; không tưởng tượng tên script |
| Operational JSON là full research Evidence v1 | NOT_VERIFIED | [runner](../../scripts/run_prototype_gate_v1.py), _supported/run_pipeline; [adapter](../../scripts/prototype_v1/feature_adapter.py) | W | D-039 payload | Không persist full builder trace; chỉ claim schema thực tế |
| Broader B2, XGBoost, production enforcement | DESIGNED_ONLY / NOT_VERIFIED | [THESIS](../THESIS_CONTEXT.md) các phần optional; [versions.lock](../../versions.lock) | H/W | Research plan | Dependency/fixture hiện hữu không chứng minh experiment đã chạy |
| Fresh clone HEAD đủ toàn pipeline accepted | PARTIAL / NOT_VERIFIED | `git status --short`, acceptance/model/output paths hiện tại | W | Snapshot audit | Critical artifacts untracked; local mirror/source/raw archives có dependency ngoài Git |

## Hash anchors được đọc lại

Các hashes sau được tính từ current bytes trong audit, không chép label “verified” chỉ vì có `.sha256`:

| Artifact | SHA-256 |
|---|---|
| [Saved pilot](../../results/context_feature_pilot/finding_context_features_pilot.csv) | `7c88f02ad28648e8ff434ebc5cfe59f35be67781cbca8d53225076e332278cc8` |
| [Main features](../../results/main_context_features/features_v1.csv) | `67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164` |
| [Model](../../results/prototype/model_v1/deployment_model_v1.joblib) | `5ed8eb2bb44af178a748c1d6902917f5459a4361ba8171a5181960a06c6eb4c1` |
| [Dev JSON](../../results/prototype/gate_v1/demo_v1/context_dev.json) | `a4a3e98f21bde2592f5baeae31527f06903d7275825311a9697a9caf0e290b65` |
| [Prod JSON](../../results/prototype/gate_v1/demo_v1/context_prod.json) | `8b1a3a23cf0e964b360e3863e889270a0b6f97002b74bbfedec0e1b2574430df` |

## Lệnh/kiểm tra của task documentation

Thực thi từ WSL root project, Python dùng `.venv/bin/python -B` để không tạo bytecode. Windows-native Git ban đầu báo dubious ownership; không sửa safe.directory/global config. WSL invocation không elevated ban đầu báo access denied; dùng công cụ WSL được cấp quyền để tiếp tục read-only. Đây là environment access issue, không sửa repository để giải quyết.

| Kiểm tra | Kết quả / side effects |
|---|---|
| `pwd`; `git rev-parse HEAD`; `git status --short` qua WSL | Exit0; snapshot current dirty state; không reset/clean |
| `Get-Content`/`rg`/Python AST, CSV/JSON reads | Đọc code/docs/config/output; không chạy entrypoints có write. Một inventory query nhầm `dataset/contrastive` trả missing path; sửa hướng đọc thành `dataset/main/contrastive`, không tạo path đó |
| `git -C dataset/main/sources/geniac-secbench rev-parse HEAD` và `remote get-url origin` | Exit0; exact dataset revision/URL khớp provenance |
| `.venv/bin/python -B -m scripts.run_prototype_gate_v1 --help` | Exit0; không scan/train/predict |
| Python CSV/JSON count/join/hash audit | Exit0; xác minh counts, traced finding, score/metric tables, model/pilot hashes |
| `_verify_bundle(REPO, ANCHORS)` | Exit0; D-038 fixed bytes/metadata PASS; không model deserialize |
| `verify_output_package` + `validate_output` cho2demo JSON | Exit0; checksum/schema PASS; không rerun demo |
| Recursive accepted path/hash pairs trong D-040 acceptance | 9local file checks,0missing,0mismatch; không claim kiểm mọi nested provenance record ngoài phép duyệt này |
| Markdown links / symbols / CSV-column audit | 371 local links resolve,55 function symbols tồn tại;25 feature columns/43 benchmark columns đối chiếu headers;9 benchmark resource types,300 raw severity blanks xác nhận; exit0 |
| `git diff --no-index --check /dev/null <new-doc>` cho8files | Không có whitespace diagnostics; exit1 do no-index thấy file mới khác empty source, không phải lỗi nghiên cứu. Không stage để biến untracked thành tracked |
| Snapshot bảo toàn | 214 pre-existing files đã băm trước/sau:0 thay đổi. Git status chỉ thêm `?? docs/project_guide/`; toàn bộ dirty state cũ giữ nguyên. Saved pilot SHA không đổi |

Không rerun full tests, statistical scripts, scanner, model fit hoặc model predictions. Kết quả tests/experiments đã accepted được dẫn đúng artifact lịch sử; đọc file không đồng nghĩa tái thực thi.

## Mismatches và câu hỏi còn mở

1. **Chronology:** CURRENT_STATE phần đầu và một số freeze manifest còn trạng thái “chưa chạy”; final decisions/acceptance sau đó đã hoàn tất. Không sửa docs gốc trong task này.
2. **Design→as-built:** filenames/scope dự kiến và Wilcoxon option trong planning không phải implementation cuối. Actual inference là exact family sign permutation; actual benchmark10families, không tự claim đạt planned larger population.
3. **Precision:** last-bit summary/reaggregation differences được giữ theo source; không rewrite frozen metric.
4. **Reconstruction:** cần một checkpoint riêng nếu muốn đóng gói fresh-clone reproduction của các untracked accepted artifacts và external provider mirror. Task này không stage hoặc chọn tracking policy.
5. **Semantic coverage:** shared validators không chứng minh mọi Terraform runtime/network/IAM behavior; broader external validity cần nghiên cứu riêng, không sửa contract cho documentation.
6. **Provenance:** raw demo stdout thiếu; source/seed license và archive gap xem provenance; không fabricate completeness.
