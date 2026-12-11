# Research Evaluation Viewer

Mở trực tiếp [index.html](index.html) trong trình duyệt. File chứa toàn bộ dữ liệu, CSS và JavaScript cần cho buổi bảo vệ. Liên kết tới artifact cục bộ dùng vị trí gốc trong repo. Liên kết báo cáo hosted dùng mạng khi mở. Phần P8 trong viewer đã nhúng dữ liệu đối chiếu để trình bày offline.

Từ root của repository trong WSL, mở viewer đã dựng bằng lệnh sau.

```bash
explorer.exe "$(wslpath -w "$PWD/results/defense_evaluation_viewer/index.html")"
```

Dựng lại snapshot từ các file frozen và chạy kiểm thử.

```bash
.venv/bin/python -B results/defense_evaluation_viewer/build_viewer.py
.venv/bin/python -B results/defense_evaluation_viewer/build_viewer.py --check-only
.venv/bin/python -B -m unittest discover -s results/defense_evaluation_viewer -p 'test_*.py' -v
```

Builder lấy trực tiếp benchmark, nhãn freeze, 5-fold manifest, M1–M5, A1–A3, các bảng thống kê và P8 hosted evidence. Các metric được tính lại bằng evaluator đã freeze. HTML giữ kết quả đối chiếu tại thời điểm dựng. `--check-only` kiểm các file hiện tại và không ghi HTML. Mismatch tích lũy trong bảng Provenance và trả exit 1. File cấu hình sai hoặc thiếu dữ liệu thiết yếu có thể chặn dựng snapshot.

## Luồng trình bày

1. **Tổng quan.** Đọc số findings, scenarios và families. Chọn NDCG@3. Chỉ NDCG@5 có coverage theo điều kiện tối thiểu năm findings. Spearman có thể không xác định nếu mọi điểm bằng nhau.
2. **Dữ liệu & nhãn → Cross-validation.** Chọn một finding để đọc rationale gốc, phân biệt human rank, relevance grade và target. Chỉ một fold để giải thích việc giữ nguyên toàn bộ family trong tập test và xem coverage OOF.
3. **Mô phỏng xếp hạng.** Bấm **Ca đồng hạng** để mở `P4V1-S002` với M1. Nhóm điểm bằng nhau kéo qua vị trí 3. Dùng mean gain của toàn nhóm và chỉ chiết khấu những vị trí trong cutoff. Bấm **Ca dưới 5 findings** để mở `P4V1-S001`, nơi NDCG@5 không áp dụng.
4. **Thống kê → Thí nghiệm context.** Chọn D-033 CORE-03 để đọc cùng lúc delta mô tả, CI và Holm p. Kết thúc bằng P8 Mixed CTX01 → CTX03 và Top-1 đổi hạng. Trình bày đây là độ nhạy vận hành D-038. Độ chính xác xếp hạng được đánh giá trên OOF có human labels.
5. **Provenance.** Lọc theo `random_forest` hoặc `hosted_p8` để mở artifact nguồn trước hội đồng.

## Phạm vi xác minh

Viewer kiểm nhất quán của frozen output và split được ghi lại. Kiểm tra này dùng prediction đã lưu. Mọi label, metric, p-value và bằng chứng hosted được đọc từ artifact nguồn, với path trong từng phần. Chương trình không fit hoặc nạp deployment model.
