# 05 — Bản đồ code theo call/data flow

[Trước](04_PROTOTYPE_GATE_AND_REPRODUCTION.md) · [Tiếp](06_DEFENSE_AND_SELF_STUDY.md) · [Evidence index](EVIDENCE_INDEX.md)

## Tree rút gọn đã đối chiếu

Không liệt kê cache, `.venv`, `.terraform`, toàn bộ vendor corpus hoặc mọi output con. Đây là các nhánh hiện tồn tại, không phải đề xuất kiến trúc mới.

```text
AGENTS.md / PROJECT_RULES.md / versions.lock
docs/
  THESIS_CONTEXT.md / DECISIONS.md / CURRENT_STATE.md
  dataset_source_provenance.md
  annotation_protocol_v1.md / annotation_workflow_v1.md
  phase4_* / phase7_error_analysis_v1.md / phase8_*
  project_guide/                         # bộ hướng dẫn này
dataset/main/
  sources/ / candidates/ / corpus/       # source lineage, không phải labels
  manifests/                            # corpus, provider, selection
  findings/geniac_tier_a_checkov.csv
  research_scope/                        # approved rules + findings
  context/                              # schema, definitions, taxonomies, evidence, context assignment
  contrastive/                          # fixtures lịch sử
results/
  security_scans/checkov/geniac_tier_a/
  context_feature_pilot/
  main_context_features/features_v1.csv
  main_annotation/ / main_benchmark/
  main_baselines/ / main_ml/ / main_analysis/
  prototype/model_v1/ / prototype/gate_v1/
demo/terraform_v1/
scripts/
  extract_finding_context_features.py / context_evidence.py
  validate_* / build_phase4_* / evaluate_* / compare_phase4_methods_v1.py
  analyze_phase7_errors_v1.py / train_deployment_model_v1.py
  run_prototype_gate_v1.py / prototype_v1/ / test_*.py
```

## Đọc research path trước

`IMPLEMENTED` cho các modules dưới đây nghĩa code/artifact hiện có đã inspect. Các tests được dẫn là coverage để đọc, không claim đã rerun trong task tài liệu.

| Thứ tự / file | Entrypoint hoặc symbol quan trọng | I/O và dependency | Test / decision |
|---|---|---|---|
| [scan_geniac_tier_a_checkov.py](../../scripts/scan_geniac_tier_a_checkov.py) | Scan loop/command assembly | Tier A Terraform → raw JSON, summary, metadata; Checkov3.3.17 | [run metadata](../../results/security_scans/checkov/geniac_tier_a/run_metadata.json); source provenance |
| [normalize_geniac_checkov_findings.py](../../scripts/normalize_geniac_checkov_findings.py) | `stable_hash`; top-level transform/write | findings_raw + manifest → normalized CSV; pandas | D-013 identity; **top-level I/O**, không import để inspect |
| [build_research_scope_findings.py](../../scripts/build_research_scope_findings.py) | Top-level rule filter/merge | normalized + scope rules → scope CSV | Approved rule scope; không có safe generic help assumption |
| [extract_finding_context_features.py](../../scripts/extract_finding_context_features.py) | `main`, `extract_features`, `enforce_applicability` | Input CSV + candidate source + schema/matrix/taxonomies → feature CSV; pandas/yaml | D-003/D-007–D-012; [general tests](../../scripts/test_validate_finding_context_features.py) |
| Cùng extractor | `as_bool`, `initialize_features` | Canonical applicability parse, defined states | [Boolean tests](../../scripts/test_extract_finding_context_features_bool.py) |
| Cùng extractor | `extract_statement_blocks`, `statement_index_from_evaluated_keys`, `analyze_iam_statement` | Selected IAM statement, không whole-policy fallback | D-007; [statement tests](../../scripts/test_extract_finding_context_features_iam_statement.py), [Resource tests](../../scripts/test_extract_finding_context_features_iam_resource.py) |
| Cùng extractor | `resolved_iam_actions`, `classify_privilege_impact`, `infer_resource_role` | Explicit versioned taxonomies; no unknown→level1/other fallback | D-008/D-010; [privilege tests](../../scripts/test_extract_finding_context_features_privilege.py), [role tests](../../scripts/test_extract_finding_context_features_resource_role.py) |
| [context_evidence.py](../../scripts/context_evidence.py) | `source_inventory`, `resource_blocks`, `build_evidence` | Source facts + value → d009-v1 JSON | D-009; [evidence tests](../../scripts/test_context_evidence.py) |
| Cùng builder | `s3_public_access_decision` | Bucket relation/PAB/ACL/policy static proof | D-012; [S3 tests](../../scripts/test_s3_public_access_d012.py) |
| Cùng builder | `subnet_internet_route`, `inline_egress_decision` | Subnet association/route/IGW, hoặc đúng egress block | D-011; [route tests](../../scripts/test_subnet_standalone_route.py), [indexed tests](../../scripts/test_subnet_count_index_association.py), [egress tests](../../scripts/test_inline_egress_d011.py) |
| Cùng builder | `s3_kms_control_decision`, `vpc_flow_log_decision`, `eks_public_endpoint_decision` | Affected-resource control evidence; absence khác operational failure | [KMS](../../scripts/test_s3_kms_control.py), [flow log](../../scripts/test_vpc_flow_log.py), [EKS](../../scripts/test_eks_public_endpoint.py) |
| [validate_finding_context_features.py](../../scripts/validate_finding_context_features.py) | `validate_file` | Columns/domains/unique IDs/matrix/unknown counts/JSON/references → grouped errors | [validator tests](../../scripts/test_validate_finding_context_features.py) |
| [validate_context_evidence.py](../../scripts/validate_context_evidence.py) | `validate_file` | d009-v1 fields/hash/source/facts/conclusions → contract/semantic errors | [mutation tests](../../scripts/test_context_evidence.py) và feature-specific tests |
| [validate_context_schema.py](../../scripts/validate_context_schema.py) | Script entrypoint | Registry/schema/matrix compatibility | Schema consistency, không chứng minh mọi Terraform feature conclusion |
| [validate_context_pilot_semantics.py](../../scripts/validate_context_pilot_semantics.py) | Script entrypoint | Saved 20-row pilot regression expectations | Pilot-only; không đổi tên thành general acceptance validator |
| [build_phase4_tier3_scope.py](../../scripts/build_phase4_tier3_scope.py) | `read_frozen_features`, `build_rows` | >=3 findings/artifact selection → manifest | D-014; [tests](../../scripts/test_phase4_tier3_scope.py) |
| [build_phase4_scenario_context.py](../../scripts/build_phase4_scenario_context.py) | `allocate_profiles`, `build_rows` | Selection → controlled context assignment | D-015; [tests](../../scripts/test_phase4_scenario_context.py) |
| [build_phase4_annotation_packet.py](../../scripts/build_phase4_annotation_packet.py), [template](../../scripts/build_phase4_annotation_template.py) | Packet/template generation | Findings/context → blind packet + annotation scaffold | D-016; [packet tests](../../scripts/test_phase4_annotation_packet.py), [annotation tests](../../scripts/test_phase4_annotation.py) |
| [validate_phase4_annotation.py](../../scripts/validate_phase4_annotation.py) | `validate_rows`, `validate`, `main` | Rank/rationale/completeness validation | D-017/D-018; CLI `--state empty/completed` |
| [evaluate_severity_baseline_v1.py](../../scripts/evaluate_severity_baseline_v1.py) | `verify_frozen_sources`, `scenario_metrics`, `tie_aware_ndcg_at_k`, `spearman_priority` | Benchmark/mapping → scores/metrics/summary; shared metrics | D-022–D-024; [tests](../../scripts/test_evaluate_severity_baseline_v1.py) |
| [evaluate_contextual_baseline_v1.py](../../scripts/evaluate_contextual_baseline_v1.py) | `score_vector`, `summarize_variant`, `execute_real_benchmark` | Frozen M2 policy → primary/sensitivity outputs | D-025–D-027; [policy tests](../../scripts/test_contextual_baseline_policy_v1.py), [evaluation tests](../../scripts/test_evaluate_contextual_baseline_v1.py) |
| [evaluate_random_forest_v1.py](../../scripts/evaluate_random_forest_v1.py) | `predictor_frame`, `make_pipeline`, `fit_predict_fold`, `execute_real` | Frozen benchmark/folds → OOF scores and metrics | D-028–D-030; [RF tests](../../scripts/test_evaluate_random_forest_v1.py) |
| [compare_phase4_methods_v1.py](../../scripts/compare_phase4_methods_v1.py) | `validate_method_alignment`, `pair_rows`, `exact_family_permutation`, `holm_adjust`, `cluster_bootstrap` | Paired metrics → statistics/CI | D-031–D-033; [tests](../../scripts/test_compare_phase4_methods_v1.py) |
| [analyze_phase7_errors_v1.py](../../scripts/analyze_phase7_errors_v1.py) | `rank_positions`, `compare_orders`, `reconstruct_d025`, `select_cases`, `build_real_diagnostics` | Frozen outputs → descriptive diagnostics/case review | D-034–D-036; [tests](../../scripts/test_analyze_phase7_errors_v1.py) |

## Sau đó đọc operational path

| File | Symbols/call flow | Boundary và tests |
|---|---|---|
| [train_deployment_model_v1.py](../../scripts/train_deployment_model_v1.py) | `validate_population` → `predictor_frame` → `make_pipeline` → `execute_real` → `build_metadata` | D-038 full fit, không scientific evaluation; [trainer tests](../../scripts/test_train_deployment_model_v1.py). Không chạy để viết docs |
| [run_prototype_gate_v1.py](../../scripts/run_prototype_gate_v1.py) | `parser` → `main` → `run_pipeline` → `_score` → `write_exclusive` | D-039 orchestration; real required flags ở chương04 |
| [trust.py](../../scripts/prototype_v1/trust.py) | `_read_snapshot` → `_verified_snapshots` → `_validate_bundle` → `load_accepted_model` | SHA anchors trước deserialization, no-follow/open-bytes |
| [terraform_checkov.py](../../scripts/prototype_v1/terraform_checkov.py) | `isolated_copy`, `validate_terraform`, `scan_checkov` | Tool timeout, checked exit/stdout; không deploy |
| [normalization_identity.py](../../scripts/prototype_v1/normalization_identity.py) | `source_manifest`, `artifact_id`, `context_id`, `run_id`, `parse_failed_findings`, `assign_finding_ids` | Relative source identity/provenance; fail on ambiguous duplicate |
| [feature_adapter.py](../../scripts/prototype_v1/feature_adapter.py) | `_root_inventory`, `_module_declarations`, `_resolve_local_finding`, `extract_features_for_finding` | Reuse extractor contracts, module scope conservative; không nhập research labels |
| [ranking_gate_schema.py](../../scripts/prototype_v1/ranking_gate_schema.py) | `rank_supported`, `gate_status`, `validate_output` | Tie ranks; failed-presence gate; strict payload contract |
| [test_prototype_gate_v1.py](../../scripts/test_prototype_gate_v1.py) | Mocked/real boundary tests, trust tampering, filesystem race/output tests | D-039 accepted176 tests; số checks/subtests trong audit độc lập không cộng thành unittest count |

Hiện có27 file `scripts/test_*.py` được kiểm kê. Đây là số modules, không phải số test cases hay số đã pass trong task tài liệu.

## Bugfix nào là implementation, quyết định nào đổi contract?

| Vấn đề | As-built behavior | Cách diễn giải |
|---|---|---|
| Boolean `yes`/`1` bị parse khác giữa các bước | `as_bool` dùng một đường parse strict; invalid bị reject | Implementation fix giữ Boolean contract; [test_actual_pandas_csv_boolean_scalars](../../scripts/test_extract_finding_context_features_bool.py) |
| Feature ngoài applicability còn value | `enforce_applicability` final guard, unknown counters chỉ applicable | Implementation enforcement, không định nghĩa scope mới |
| IAM `Statement=[{` parser/fallback | Parse statement index; unresolved selection→unknown, không aggregate toàn policy | Parser fix thực thi **D-007**, không tự coi fallback cũ là methodology |
| Privilege theo resource breadth/prefix ngầm | D-008 taxonomy/Effect/Action; resource scope không nâng/hạ level | **Research contract D-008 đã được duyệt**, không chỉ “sửa để test pass” |
| Resource_role implicit other | D-010 exact taxonomy, unknown type failure | Approved taxonomy, không name/prefix inference |
| CKV2_AWS_11 thấy bất kỳ flow log | `vpc_flow_log_decision` match affected VPC; flow log VPC khác không chứng minh control | Implementation relation fix; linked log mâu thuẫn FAILED phải explicit error |
| CKV_AWS_145 chỉ hỗ trợ standalone | Linked/inline/complete candidate inventory; AES256 không gọi unencrypted | Implementation coverage trong KMS-control semantics |
| Subnet/SG/EKS evidence | Standalone route, correct inline egress, absent EKS literal→approved uncertainty | D-011 semantics giữ direction/no fabricated defaults |
| S3 PAB thiếu bị coi public | Source access proof theo D-012 | Research clarification đã approved, không blanket inference |

## Những thứ validator không tự chứng minh

`KNOWN_LIMITATION`: structural pass không đồng nghĩa source đủ chứng minh mọi network relationship. Static supported constructs không bao trùm Terraform evaluation/provider defaults/module semantics nói chung. IAM classifier mô tả potential capability, không tính effective permissions tổng hợp SCP/boundary/Condition/runtime identity. Candidate inventory absence không phải deployed absence. Taxonomy versioned giúp auditable, không bảo đảm mọi AWS Action tương lai được classify. General/evidence validators có shared code với extractor nên còn common-mode defect risk.

`DESIGNED_ONLY/NOT_VERIFIED`: production CI enforcement, calibrated real-world risk, universal module handling, broader-source independent evaluation hoặc XGBoost experiment không được suy từ tên đề tài, dependencies hay diagram thiết kế. Prototype policy chỉ chứng minh operational contracts và bounded demo đã accepted.
