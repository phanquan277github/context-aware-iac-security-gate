# Extended P8 — kiểm thử engineering

Assets mới độc lập với dữ liệu khoa học. `test_matrix.json` dùng JSON chuẩn để tránh dependency mới; không dùng YAML chỉ vì cấu trúc gợi ý. Fixture manifest và feature assertions được khóa trước scan đầu tiên.

Runner mặc định output mới trong /tmp; có `--group` và `--case`; không overwrite, không train, không scientific evaluator. Wrapper `observe_cli.py` gọi đúng accepted CLI `main`, chỉ ghi lại kết quả trả về từ tool wrapper `_run` rồi trả nguyên object; không thay đổi argv/result/model/feature semantics. Nhờ observer, raw Checkov stdout của **chính lượt scan** được lưu để kiểm detection/passed controls, khác hạn chế archive D-040. Production files không sửa.

Negative controls có target rule PASSED: chỉ chứng minh scanner/control behavior, không giả tạo failed finding hoặc suy một feature score. Resource taxonomy rộng hơn không đồng nghĩa mọi type được ML hỗ trợ.

Chạy theo runbook được generate trong reports sau QA. Tám context dùng cùng mixed source, không phải tám nguồn độc lập.
