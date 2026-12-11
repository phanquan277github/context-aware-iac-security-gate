# D-039B — Security Gate corrective engineering contract

Đây là tài liệu sửa lỗi triển khai và kiểm thử, không phải acceptance, policy mới,
hay sửa phương pháp nghiên cứu. D-037D/D-038 và kết luận D-030/D-033/D-036
không thay đổi. D-039 chưa được chấp nhận; cần audit độc lập D-039C trước D-040.

## B1 — Snapshot-bound trusted loader

Loader mở các đường dẫn cố định bằng descriptor với `O_NOFOLLOW`, đọc byte một
lần, đối chiếu sáu trust anchor độc lập và nội dung checksum. Metadata/policy/
acceptance được parse từ chính byte đã xác minh. Toàn bộ 61 source hash, target,
preprocessing, predictor order, RF parameters và runtime được kiểm tra trước
`joblib.load(io.BytesIO(model_snapshot))`. Không gọi loader mở lại pathname trong
trainer đóng băng. Sau load chỉ kiểm tra cấu trúc; kiểm thử D-039B không gọi
predict/score/fit của model D-038.

## B2 — Scanner evidence

Checkov 3.3.17 phải cung cấp integer thực, không boolean, không âm cho passed,
failed, skipped, parsing_errors và resource_count. Các danh sách phải tồn tại và
khớp count; parsing error khác 0 bị từ chối. Resource count không được coi là
check count. Summary-only được chấp nhận chỉ khi toàn bộ năm count bằng 0.

Bỏ `--quiet`: Checkov thật với cờ này chỉ trả failed_checks trong results dù
summary có passed > 0. Invocation vẫn scan toàn bộ Terraform framework, giữ
`--soft-fail` và `--download-external-modules false`, không dùng ML allowlist để
lọc scan. Một scan hợp lệ có failed checks vẫn là REVIEW.

## B3 — Một Terraform source snapshot

Copy sang /tmp bằng descriptor không follow symlink; so sánh manifest SHA-256
của tất cả `.tf` trước/sau copy và ở snapshot. Artifact ID giữ nguyên công thức
D-037D, được tính từ snapshot. Init/validate, Checkov, source mapping, inventory,
feature extraction và model vector đều sử dụng cùng working_root. Kiểm tra
manifest trước/sau các ranh giới xử lý và trước khi hoàn tất. File gốc thay đổi
sau copy không đi vào feature extraction.

`.terraform`, `.git`, `.venv`, `__pycache__` không được copy. `.terraform.lock.hcl`
và file phụ trợ thông thường được copy; lock/cache tạo trong /tmp không sửa
source gốc. Nếu bỏ một subtree làm thiếu `.tf` so với artifact manifest đóng
băng, hoặc init sinh thêm/chỉnh `.tf`, run bị PROVENANCE_ERROR. Không âm thầm đổi
artifact formula. Remote modules, symlink source, `.tf.json`, module ngoài root
và source population không ổn định nằm ngoài phạm vi v1. Provider downloads
vẫn có thể cần network. Không có terraform apply.

## B4 — JSON/checksum pair

Policy đóng băng yêu cầu checksum nhưng chưa định nghĩa tên sidecar CLI.
Quy ước triển khai được user D-039B cho phép là `<output>.sha256`; nội dung:

```text
<SHA256 exact UTF-8 JSON bytes>  <JSON basename>
```

Record kết thúc bằng newline, tương thích `sha256sum -c` khi cwd là thư mục output.
JSON được serialize một lần, có newline cuối; không self-hash. Filename chứa
newline, carriage return hoặc backslash bị từ chối để tránh record mơ hồ.

Kiểm tra cả hai destination trước tool execution; final writes dùng cùng parent
descriptor, `O_EXCL|O_NOFOLLOW`, flush/fsync. Không replace/force/cleanup/retry.
Structured ERROR JSON cũng có checksum khi có thể ghi an toàn.

Cặp file không phải giao dịch atomic. I/O failure giữa hai writes trả ERROR/20,
báo partial package, giữ file đã tạo. Chỉ kết quả có **cả hai file và checksum
khớp** mới được xem là complete; nội dung PASS trong một JSON đơn lẻ không đủ.
JSON/chksum race không được ghi đè file concurrent. `verify_output_package`
kiểm tra cặp output; nó không phải model trust anchor.

## M1 — JSON invariants

Giữ nguyên required field names/schema_version của policy. Bổ sung annotation
`model_provenance.trust_status` = `not_verified|verified` để validator từ chối
PASS/REVIEW nếu mandatory loader gate chưa hoàn tất. Đây không phải đổi model
identity/scoring policy. Gate/exit phải khớp 0/10/20; PASS/REVIEW đòi các stage
success theo thứ tự, không errors, đủ artifact/context/run/model/tool provenance.
Counts là integer không âm, reconcile mọi category; supported có finite score,
feature domains và tie metadata đúng; unsupported có reason hợp lệ và null
score/rank. ERROR phải có error evidence, cho phép stage/provenance chưa hoàn tất.

Nếu xử lý thất bại sau parse scan, ERROR giữ observed_failed_findings_total
trong error evidence; finding arrays/counts reset về số row validated được xuất
(hiện tại 0). Chúng không được hiểu là scan hoàn tất không có findings. Nếu cleanup
thất bại sau xử lý hoàn tất, ERROR có thể giữ các row validated đã có cùng counts.
Research labels không được xuất như operational truth.

## M2 — Module ownership

Giữ full Checkov resource address trong identity/output. Chỉ helper-facing copy
được bỏ module prefix sau khi xác minh chuỗi module declaration, literal local
source trong snapshot, module directory, resource declaration duy nhất và line
range. Inventory chỉ lấy các `.tf` trực tiếp trong module directory, không gom
root/child/sibling evidence. Các helper D-007–D-012, applicability và taxonomy
đóng băng được gọi lại, không sửa feature definitions.

Đã kiểm thử root/child trùng tên, sibling trùng tên, nested literal local module,
S3 control cùng file/cross-file và IAM inline statement trong child module;
route cross-file được kiểm tra với chính helper frozen. IAM reference không
được helper frozen phân giải vẫn giữ legitimate unknown theo applicability,
không bổ sung resolver hay đoán feature. Module count/for_each, module index,
remote source, source ngoài root, resource ownership mơ hồ hoặc mismatch location
được giữ là UNSCORABLE_FEATURE_EXTRACTION, detail module_scope_unresolved. Indexed
subnet chỉ sử dụng semantics count-index đã đóng băng D-011; không mở rộng indexed
resource khác. Không tuyên bố hỗ trợ mọi module/biểu thức Terraform.

## M3 — Stage provenance

ToolError mang stage snapshots. Init success được giữ cùng command/stdout/stderr/
returncode nếu validate failure hoặc timeout; validate không chạy nếu init failed;
Checkov không chạy sau validation error. Gate luôn ERROR/20 cho lỗi pipeline.

## Regression maintenance

Giữ nguyên 32 test method ban đầu. Hai hiệu chỉnh hợp lệ:

- `scan_json` fixture trước đây thiếu required summary counts và skipped_checks;
  nay mô tả đầy đủ scanner contract để không hợp thức hóa parser lỗi.
- `test_root_inventory_includes_multiple_files` trước đây kỳ vọng root inventory
  chứa child-module file; nay kỳ vọng root/child tách scope. Kiểm thử mới bổ sung
  root multiple files và cross-file controls đúng module.

Kiểm thử adversarial dùng /tmp và mock prediction. Bộ regression semantic frozen
không được sửa. Mọi kết quả này là engineering validation, không scientific
performance/generalization evidence. Không cập nhật governance/acceptance.
