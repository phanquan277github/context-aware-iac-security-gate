# Source audit trước Extended P8 execution

Nguồn controlling: AGENTS hierarchy, THESIS_CONTEXT/DECISIONS checkpoint D-040D-F, D-037D policy, D-038 package và D-039 accepted implementation. Phần planning “chưa chạy” cũ không thay thế acceptance mới. Task này chỉ thêm assets engineering và execution mới; không tạo acceptance checkpoint khoa học.

## Contract đã đọc trước khi tạo fixture

| Rule | Scanner hiện cài | Evidence/expected feature liên quan | New fixture/case design |
|---|---|---|---|
| CKV_AWS_260 | SecurityGroupUnrestrictedIngress80.py | Ingress public TCP80; exposure=yes, reachability=internet, public_access=yes; network role | D-040 regression và mixed/security |
| CKV_AWS_382 | SecurityGroupUnrestrictedEgressAny.py | Outbound Internet path; chỉ reachability applicable, exposure/public_access phải NA | D-040 và mixed/security |
| CKV_AWS_130 | SubnetPublicIP.py | map_public_ip_on_launch true là failed; frozen route proof có thể đưa reachability=internet, exposure/public_access giữ unknown | network/public_routed và indeterminate; negative control map=false |
| CKV_AWS_38 | EKSPublicAccessCIDR.py | Explicit endpoint_public_access=true + world CIDR chứng minh public; thiếu literal không suy provider default, giữ unknown | network/public_routed, indeterminate, controls endpoint=false |
| CKV2_AWS_11 | VPCHasFlowLog.json | Match đúng VPC trong complete local inventory; absence → logging_missing=yes; linked flow-log nhưng FAILED là contradiction hard-fail | network/public_routed, controls linked flow log |
| CKV_AWS_290 | IAMWriteAccess.py, BaseTerraformCloudsplainingResourceIAMCheck | Cloudsplaining unconstrained write; evaluated_keys chọn statement; capability 0..3 theo Action/Effect taxonomy, không dựa resource breadth | iam/wildcard, multistatement, restricted, reference |
| CKV_AWS_355 | IAMStarResourcePolicyDocument.py | Restrictable action + unconstrained resource; wildcard_action không applicable, không được xuất yes/no thay NA | iam fixtures và D-040 |
| CKV2_AWS_6 | S3BucketHasPublicAccessBlock.json | Graph PAB controls; missing PAB không tự public. Public ACL + explicit unblocked PAB → public_access=yes; all4 flags true → no khi xét source semantics, nhưng scanner control PASSED không có failed-finding vector | s3/absent, public_aes, controls |
| CKV_AWS_145 | S3KMSEncryptedByDefault.json | KMS-specific control: no SSE hoặc AES256 → gap yes; không gọi AES256 là plaintext. Linked aws:kms control PASSED; nếu giả FAILED extractor hard-fails contradiction | s3/absent, public_aes, controls |
| CKV_AWS_117 | LambdaInVPC.py | VPC config presence; frozen feature applicability chỉ resource_role=compute, các technical fields khác NA; không tự suy exposure từ thiếu VPC | compute/lambda và mixed/security |

Scanner source root: `.venv/lib/python3.12/site-packages/checkov/terraform/checks/`. Đây là source runtime cài sẵn, không tải tài liệu hoặc dependencies mới. Phần rule/resource checks và graph checks có paths khác nhau; tên trên là basename thực tế đã đọc.

## Applicability chính xác

- 260/130/38: exposure, reachability, role, public_access.
- 382: reachability, role.
- 290: privilege, role, wildcard_action, wildcard_resource.
- 355: privilege, role, wildcard_resource.
- 2_AWS_6: role, public_access.
- 145: role, encryption_missing.
- 117: role.
- 2_AWS_11: role, logging_missing.

Mọi feature False trong CSV phải là literal `not_applicable`. Unknown là applicable nhưng evidence chưa đủ; no là explicit negative fact, không là fallback. Privilege giữ các strings 0/1/2/3/unknown/NA. Business fields explicit dev/prod, low/high; context_profile chỉ provenance.

## Runtime boundaries và unsupported structures

- `run_prototype_gate_v1.run_pipeline`: snapshot → tool versions → init/validate → whole-root Checkov → strict parser → trusted model → feature extraction → model.predict → ties/gate/schema.
- `feature_adapter._root_inventory`: module directory đúng source_path.parent, không recursive mixing sibling modules.
- `_resolve_local_finding`: static local module ./ hoặc ../ bên trong root được xét; indexed/count/for_each module address bị bảo thủ unscorable. Resource indices ngoài CKV_AWS_130 helper scope cũng không tự rewrite.
- Taxonomy exact mapping mới là source resource_role. Checkov hỗ trợ nhiều resource types hơn frozen taxonomy; `aws_iam_user_policy` là case in-scope check nhưng absent role mapping → unscorable, không ép role=identity.
- IAM reference/data-source: nếu scanner graph xác lập violation nhưng frozen statement literal selection không đủ thì legitimate unknown theo contract, không tự gộp whole policy.
- Dynamic/ambiguous evidence không được blanket gọi safe; parse/source software failure không là unknown. Symlink/.tf.json/source mutation có thể là provenance ERROR.
- Supported = allowlist + mapping/applicability + source evidence + valid domains. Unsupported rule/unscorable finding đều giữ output/null score; systemic error là ERROR, không REVIEW giả.

## Operational policy và safety

D-038 model fixed SHA, metadata/checksum/policy/acceptance và runtime được kiểm trước load; no model-path override. OHE categories cố định, severity passthrough, 13 logical predictors, no refit/no score clipping. Gate 0/10/20 dựa completeness và failed findings, không threshold.

Fixture lỗi provider cố ý yêu cầu 5.100.1 không có trong packed mirror; isolated network không thể download. Đây là expected initialization failure trong test asset mới, không thay mirror/version của accepted model.

## Evidence observer

`observe_cli.py` là test-only entrypoint gọi accepted `main(args)`. Nó bọc `_run` chỉ để persist result và raw scanner stdout; trả nguyên object, không thay kwargs/argv/result, không bắt nuốt lỗi hoặc thay predictor/model. Command exact được lưu cho mỗi execution. Báo cáo phải gọi đây là instrumented CLI integration, không nhầm với một bản production CLI mới.

Expected assertions và matrix JSON đã được tạo trước real matrix execution. Một case không đạt không tự đổi thành PASS sau khi xem score. Positive/negative controls có thể không có cùng loại artifact: rule PASSED không có failed-finding feature/scoring, phải báo detection-only.

## Explicit test-design revisions after first execution

See TEST_DESIGN_REVISIONS.json. Original data-source IAM violation was not detected on the policy resource; it is not proven to yield an ML unknown vector. Revision2 uses a valid JSON heredoc policy to test that state. Restricted IAM correctly returned PASS/0; a separate S3 resource now supplies REVIEW while preserving the negative IAM control. Initial failures and original sources are retained; no expected gate/features or scientific criteria were changed. New QA aggregation sentinel bug corrected separately.
