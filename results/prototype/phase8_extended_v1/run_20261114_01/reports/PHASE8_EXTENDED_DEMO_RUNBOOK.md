# Runbook Extended P8 trước hội đồng

Không training, không plan/apply. Không sửa fixture dựa trên scores. Thư mục evidence phải mới; CLI no-overwrite. Dùng accepted packed mirror, namespace và clean env do runner thực hiện.

```bash
cd ~/projects/context-aware-iac-security-gate
export PYTHONDONTWRITEBYTECODE=1
.venv/bin/python -B tests/phase8_extended/run_matrix.py --group 1
.venv/bin/python -B tests/phase8_extended/run_matrix.py --case NET-ROUTE --case IAM-STAR --case S3-PUBLIC --case LAMBDA
.venv/bin/python -B tests/phase8_extended/run_matrix.py --group 6
.venv/bin/python -B tests/phase8_extended/run_matrix.py --group 7 --group 8
```

Runner in exact evidence directory. Copy đường dẫn được in vào biến `EVIDENCE_DIR`, rồi chạy read-only QA: `.venv/bin/python -B tests/phase8_extended/verify_matrix.py "$EVIDENCE_DIR"`. Một subset có NOT_RUN cho case khác nên aggregate không báo full-matrix PASS; đọc từng case.

Để chạy toàn bộ dùng `.venv/bin/python -B tests/phase8_extended/run_matrix.py`. Có thể thêm `--output /tmp/<tên-directory-mới>`; parent được tạo nhưng destination tồn tại bị chặn. Không dùng tên evidence đã có.

Trình bày các case **đã PASS trong bảng báo cáo**: network/IAM/S3/compute để minh họa multiple types; group6 so cùng nguồn dưới tám contexts; group7 giữ unscorable/unsupported; group8 cho thấy expected ERROR là test PASS và PASS không chứng minh AWS an toàn. Không chọn case chỉ vì RF score thuận lợi. Nếu case FAIL, nói rõ và dùng saved evidence thay vì sửa production tại buổi demo.
