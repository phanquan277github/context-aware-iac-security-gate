# Defect/test-design correction report

Không phát hiện defect production trong assertions đã chạy; không sửa production runtime. Ba vấn đề bên dưới thuộc assets mới, đã giữ evidence và correction history.

| ID | Severity / scope | Reproduction | Expected | Actual | Root cause / correction |
|---|---|---|---|---|---|
| TD-01 | MAJOR / fixture design | run01 IAM-REFERENCE execution.json exact argv | CKV_AWS_355/aws_iam_policy.p, privilege unknown | Chỉ bốn unsupported data-source findings; policy-resource target không detected | Không được giả định Checkov resolve policy reference. Giữ raw evidence; revision2 dùng valid JSON heredoc để kiểm cùng expected unknown contract. Không thay expected fields. |
| TD-02 | MAJOR / fixture design | run01 IAM-RESTRICTED execution.json | REVIEW và hai IAM target rules PASSED | Genuine PASS/0, zero findings; IAM controls PASSED | Expected REVIEW cần finding khác. Giữ restricted IAM policy, thêm independent S3 review marker; assertions/gate không đổi. V1 PASS output vẫn được bảo toàn như bằng chứng scanner behavior, case v1 vẫn FAIL theo expected ban đầu. |
| TH-01 | MAJOR / new aggregate QA | verify_run trên run01 sau khi ERR-COLLISION đã PASS | Không parse sentinel file đã có sẵn như output | JSONDecodeError khi aggregate; mọi 33 case đã thực thi và case QA đã lưu | verify_run đọc path tồn tại dù actual_gate=None. Sửa chỉ new harness để bỏ non-result output; bổ sung unit regression. Không rerun 33 cases để sửa reporting. |

## Reproduction commands (không overwrite)

Exact commands/environment/start-end/returncode ở original run01/cases/<ID>/execution.json. Muốn replay source v1 dùng bản giữ trong run01/revision_history/fixtures_v1/, fresh evidence directory và observer wrapper; không dùng current revision2 rồi gọi đó là v1 reproduction. TH-01 source v1 ở run01/revision_history/harness_v1/. Full file hashes ở revision provenance/checksum manifests.

## Operational limitations (không gán sai thành bug)

Indexed modules và aws_iam_user_policy không có role taxonomy được giữ UNSCORABLE_FEATURE_EXTRACTION/null score như contract; các failed rules ngoài10 IDs vẫn visible. Rule PASSED không có vector của failed finding. Provider missing version negative chỉ chạy trong network namespace, không thay mirror. Checkov optional guideline DNS warning có thể nằm ở stage stderr. Không kết luận unseen-source accuracy/statistical superiority.

## TH-02 — checksum manifest self-reference, new consolidation harness only

Read-only final verifier detected one mismatch: SHA256SUMS included its own empty-file hash because it was opened before directory enumeration. No result JSON or production artifact was changed. Invalid manifest retained as SHA256SUMS.invalid-self-reference.txt; helper now lists inputs before exclusive creation and excludes target. Added regression proving no self-entry and no overwrite. Regenerated checksum manifest only; no CLI/prediction rerun. Severity: MAJOR for evidence packaging, corrected before final verification.
