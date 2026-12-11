# Phase 8 — Đề cương luận văn dựa trên chứng cứ v1

Đề cương này là công cụ chuẩn bị viết, không phải bản thảo cuối hay thay đổi phương pháp. Tên nghiên cứu được giữ nguyên theo [THESIS_CONTEXT](THESIS_CONTEXT.md): **Context-Aware Machine Learning for Security Risk Prioritization of Generative AI-Generated Terraform**. Mọi ID dưới đây trỏ tới [ma trận chứng cứ](phase8_thesis_evidence_matrix_v1.md). Khi viết, giữ ba tầng chứng cứ tách biệt: D-030 (RF OOF khoa học), D-033 (suy luận thống kê), D-036 (chẩn đoán mô tả); D-038–D-040 là package/prototype/demo vận hành. Cấu trúc chín chương là **đề xuất** vì chưa có mẫu luận văn/citation style chính thức của trường trong repo (E32).

## 1. Giới thiệu và vấn đề nghiên cứu

- **Mục đích/RQ:** Đặt câu hỏi ưu tiên xử lý findings của Checkov trong AWS Terraform sinh bởi GenAI; giới thiệu RQ1–RQ3, đối tượng và phạm vi thực nghiệm.
- **Nội dung:** Scanner phát hiện lỗi tĩnh; ưu tiên remediation trong một deployment context là bước khác. Định nghĩa finding, scenario, family và lý do so sánh M1/M2/M3 (E01, E04, E10).
- **Bảng/hình:** Hình 1: “Terraform AWS sinh bởi GenAI → Checkov findings → ngữ cảnh kỹ thuật/kinh doanh → phương pháp ưu tiên → ranking → đối chiếu ground truth”. Bảng 1: câu hỏi nghiên cứu, metric, nguồn kết luận (E13, E16–E18).
- **Có thể khẳng định:** Nghiên cứu kiểm tra liệu cách biểu diễn/kết hợp context có hỗ trợ ưu tiên trong benchmark được kiểm soát hay không.
- **Không khẳng định:** Context hay RF đương nhiên tốt hơn; kết quả áp dụng cho mọi IaC/cloud/scanner.
- **Còn thiếu:** Literature review độc lập và quy định hình thức luận văn chính thức (E32). Research gap ở THESIS_CONTEXT còn ghi cần xác nhận bằng literature review.

## 2. Nền tảng lý thuyết và công trình liên quan

- **Mục đích/RQ:** Giải thích IaC, scanner rule, severity, ranking, context và vì sao kết quả scanner không đồng nghĩa thứ tự remediation; làm nền cho RQ1–RQ3.
- **Nội dung:** Phân biệt study-defined severity với Checkov-native/CVSS; NDCG@3, NDCG@5, Spearman, score ties; nhóm phụ thuộc theo family; giới thiệu RF như phương pháp học tương tác đã khóa (E01, E09, E11–E13).
- **Bảng/hình:** Bảng 2: scanner metadata so với feature được trích từ Terraform và business context (E08–E09). Hình 2: nguồn của X, y và relevance, với ranh giới leakage (E07, E11).
- **Có thể khẳng định:** Benchmark thiếu raw scanner severity; D-022 tạo mapping theo rule semantics đã frozen (E09).
- **Không khẳng định:** Đã chứng minh scanner severity hoặc CVSS là sai một cách tổng quát; feature importance là causal explanation.
- **Còn thiếu:** Tập bài báo nền, so sánh literature và citation style đã được nhà nghiên cứu xác minh. Không tự tạo citation.

## 3. Phương pháp nghiên cứu, dữ liệu và ground truth

- **Mục đích/RQ:** Xác định chính xác quần thể và đơn vị đánh giá, phục vụ RQ1 và tính hợp lệ của RQ2/RQ3.
- **Nội dung:** Nguồn GenIaC-SecBench là seed, tiêu chí admission, scan Tier A, chọn 40 artifact/10 family/300 findings; gán CTX01–CTX08 có kiểm soát; annotation mù với output phương pháp, researcher adjudication; `human_rank`, relevance và target được dẫn xuất; GroupKFold 5 folds theo family (E02–E07, E12).
- **Bảng/hình:** Bảng 3: phễu corpus → benchmark, nêu rõ 109/1.706 là tầng nguồn, 40/300 là quần thể nghiên cứu (E03–E04). Bảng 4: số scenario/findings từng family từ [benchmark statistics](benchmark_statistics_v1.md). Hình 3: 5 outer folds và ranh giới family, caption “Không có finding-level random split” (E12).
- **Có thể khẳng định:** 300 findings/40 scenarios/10 families; OOF mỗi finding một test prediction trên mỗi cấu hình; ground truth là ưu tiên tương đối theo rubric (E04, E06–E07, E12).
- **Không khẳng định:** Nguồn public tự cung cấp ground truth; business context là deployment thật; một annotator tạo nhãn khách quan phổ quát.
- **Còn thiếu:** Kiểm chứng độc lập giấy phép từng seed và archive raw Checkov lịch sử bất biến (E02–E03); mô tả adjudication chi tiết phải dẫn protocol và freeze, không tái diễn giải.

## 4. Kỹ thuật biểu diễn ngữ cảnh và phương pháp ML

- **Mục đích/RQ:** Trả lời RQ1 ở mức thiết kế và mô tả; trình bày phương pháp so sánh RQ2/RQ3.
- **Nội dung:** Chín feature kỹ thuật/finding-level, ba context fields, applicability, `unknown`/ `not_applicable`/ `no`, chứng cứ Terraform, D-022 severity; M1 severity-only; M2 D-025 S/T/M với trọng số 0.45/0.30/0.25; M3 13 predictors và OHE domain cố định, RF frozen; M4 ablation điều khiển; y = `priority_target_norm` (E05, E07–E11).
- **Bảng/hình:** Bảng 5: 13 predictors M3, nguồn và domain; đánh dấu `check_id` chỉ lookup, không vào X. Hình 4: đường tạo S/T/M và M2, chú thích `max` ngăn đếm trùng evidence (E10).
- **Có thể khẳng định:** Các feature/weights/hyperparameters được frozen trước real RF evaluation; model primary không được chọn lại từ kết quả (E08, E10–E11).
- **Không khẳng định:** Trọng số D-025 được tối ưu từ dữ liệu; M4 thay M3; unknown nghĩa là no/safe.
- **Còn thiếu:** Kiểm tra cuối bảng domain theo frozen [schema](../dataset/main/context/context_schema.yaml) trước khi xuất bản hình vẽ.

## 5. Thiết kế đánh giá và kết quả khoa học

- **Mục đích/RQ:** Trả lời RQ2 và RQ3 theo thẩm quyền D-033; nêu OOF RF từ D-030 và chẩn đoán D-036 mà không nâng secondary thành confirmatory.
- **Nội dung:** Metric tie-aware, macro theo scenario, 5 grouped folds; ba CORE NDCG@3, exact family sign-swap, Holm trong gia đình ba phép thử, CI bootstrap chỉ mô tả; 12 secondary exploratory; OOF M3/M4; RQ2 effect âm và chưa hỗ trợ giả thuyết, RQ3 mô tả tăng nhưng inference inconclusive, M3−M1 không được hỗ trợ (E12–E22).
- **Bảng/hình:** Bảng 6: mean NDCG@3 M1–M4 trên 40 scenarios, ghi D-036 exact values và note D-024 M1 có chữ số cuối khác (E15). Bảng 7: CORE-01/02/03 với method contrast, n=40, K=10, Δmacro và raw/Holm p **nguyên văn** từ D-033 (E16–E18). Bảng 8: secondary status chỉ exploratory, không liệt kê raw p như phát hiện confirmatory (E19). Hình 5: sơ đồ OOF-family và phép hoán đổi dấu một dấu/family; hình chú thích đây là phân tích hình thức frozen sau khi aggregate đã nhìn thấy (E12, E19).
- **Có thể khẳng định:** CORE-01 Δ=`-0.11932179794829716`, Holm=`0.17578125`; CORE-02 Δ=`0.15856826852138456`, Holm=`0.24609375`; CORE-03 Δ=`0.03924647057308738`, Holm=`0.57421875` (E16–E18).
- **Không khẳng định:** RF thắng có ý nghĩa thống kê, severity phổ quát tốt hơn, null được chứng minh, hay D-031/D-032 fully preregistered. CI CORE-01 loại 0 không thay thế Holm.
- **Còn thiếu:** Kiểm tra yêu cầu trình bày độ chính xác thập phân/APA/IEEE của trường; không tự làm tròn nếu làm sai nguồn.

## 6. Thiết kế và hiện thực Security Gate vận hành

- **Mục đích/RQ:** Mô tả đóng góp kỹ thuật ứng dụng, **không** thêm một RQ khoa học.
- **Nội dung:** D-038 fit full-data 300 rows cho vận hành, metadata/checksum/trust; D-039 snapshot Terraform, init/validate, full Checkov, normalize, feature adapter, trusted model load, raw score, expected tie rank, JSON/checksum, supported/unsupported/unscorable, PASS/REVIEW/ERROR và exit code (E24–E26).
- **Bảng/hình:** Hình 6: “Terraform root → snapshot → validate → Checkov → findings → feature adapter → D-038 RF → ranking → gate → JSON”, caption “model triển khai không có independent holdout”. Bảng 9: ba trạng thái gate và exit code (E26). Bảng 10: tính provenance của package và trust anchors (E24–E25).
- **Có thể khẳng định:** D-039 là implementation accepted/frozen; score dùng xếp hạng trong scan, gate dựa trên việc có failed Checkov finding (E25–E26).
- **Không khẳng định:** PASS chứng minh an toàn; score là CVSS/xác suất khai thác; D-038 được OOF/holdout đánh giá độc lập.
- **Còn thiếu:** Tài liệu hướng dẫn tái lập cuối cùng cho người đọc ngoài repo và lưu ý provider/network.

## 7. Minh họa kiểm soát bằng fixture D-040

- **Mục đích/RQ:** Cho thấy prototype đã chạy ở hai context; không dùng làm thử nghiệm RQ2/RQ3.
- **Nội dung:** Fixture synthetic đã frozen, A `dev/low/low`, B `prod/high/high`; mỗi bên REVIEW/10, 7 failures, 4 scored, 3 unsupported; score thay đổi nhưng rank 1–4 không đổi; đầu ra và 15 log có checksum; raw Checkov stdout JSON không lưu (E27–E31).
- **Bảng/hình:** Bảng 11: bốn `check_id`, raw score ở A/B, expected rank như bảng E29 trong ma trận. Hình 7: ảnh chụp/sơ đồ JSON output chỉ sau khi trích đúng frozen official JSON, caption “một operational demo, không có human ground truth”. Bảng 12: output và log provenance/hash (E30).
- **Có thể khẳng định:** Hai lượt trên cùng fixture cho thấy đường vận hành và bảo toàn unsupported findings; context A/B có score khác nhưng thứ tự tương đối giữ nguyên (E28–E29).
- **Không khẳng định:** Context giúp accuracy, bối cảnh prod rủi ro hơn do score, model tổng quát với unseen Terraform/rules, hay Checkov raw completeness được xác minh độc lập.
- **Còn thiếu:** Raw scanner JSON nguyên bản; sidecar acceptance thực tế là `...acceptance.json.sha256`, không phải tên trong task (E30–E31).

## 8. Đe dọa tới tính hợp lệ, giới hạn và hướng tiếp theo

- **Mục đích/RQ:** Đặt giới hạn trước mọi kết luận RQ1–RQ3.
- **Nội dung:** 10 family không đều, nhiều rule semantics lặp giữa family; context gán kiểm soát; ground truth AI-assisted và forced rank 3/4; thiếu native severity; family sign-symmetry là giả định; phân tích thống kê formal frozen sau khi aggregate thấy; bootstrap descriptive; secondary populations 7 family; feature overlap và taxonomy không causal; demo raw Checkov evidence LIMITED; D-038 không holdout (E02–E03, E19, E21–E24, E30–E32).
- **Bảng/hình:** Bảng 13: threat → nguồn → tác động đến claim → biện pháp hiện có → còn tồn tại. Hình 8: ba tầng “scientific OOF / operational full-data model / demo”, caption giới hạn suy rộng (E14, E24, E27).
- **Có thể khẳng định:** 31-scenario sensitivity mô tả không đảo chiều các hiệu chính nhưng không thay 40-scenario result (E22).
- **Không khẳng định:** Phân tích sensitivity hoặc per-feature/post-hoc chứng minh nguyên nhân; family-safe là unseen-rule-safe.
- **Còn thiếu:** External validation thật sự nếu muốn phát biểu deployment generalization; đây là future work, không được ngầm làm trong luận văn v1.

## 9. Kết luận

- **Mục đích/RQ:** Trả lời RQ1–RQ3 trong phạm vi frozen và tóm tắt đóng góp khoa học/tạo prototype.
- **Nội dung:** RQ1 mô tả các pattern/ngữ cảnh được biểu diễn trong benchmark, không chứng minh utility độc lập của từng feature; RQ2 giả thuyết M2 cải thiện M1 không được hỗ trợ và hướng effect âm; RQ3 M3 có NDCG@3 quan sát cao hơn M2 nhưng Holm-adjusted inference inconclusive; M3 so với M1 cũng không có cải thiện được hỗ trợ; prototype chứng minh luồng vận hành hạn chế trong fixture (E08, E16–E18, E23–E30).
- **Bảng/hình:** Bảng 14: RQ → câu trả lời có giới hạn → evidence IDs; không cần hình mới.
- **Có thể khẳng định:** Giá trị của context phụ thuộc biểu diễn và cách kết hợp; kết quả âm là đóng góp nghiên cứu hợp lệ (E19, E23).
- **Không khẳng định:** Thực nghiệm thất bại vì không chứng minh ML hơn severity; RF có superiority thực tiễn; demo tạo thêm chứng cứ khoa học.
- **Còn thiếu:** Sự phê duyệt cuối cùng của nhà nghiên cứu đối với cách diễn đạt luận văn và mẫu của trường.

## Input → Method → Output → Research Object

- **Input:** AWS Terraform artifacts sinh bởi GenAI trong scope benchmark, findings Checkov, bằng chứng kỹ thuật tĩnh và ba biến business context gán có kiểm soát (E01–E05, E08).
- **Method:** Human rank/adjudication tạo study target; D-022 severity và feature semantics frozen; M1/M2/M3 được so sánh bằng OOF GroupKFold theo family, tie-aware ranking metrics và D-033 formal paired comparison (E06–E13, E16–E19).
- **Output:** Khoa học: OOF scores, scenario ranking metrics và kết luận RQ2/RQ3 có giới hạn. Kỹ thuật: D-038+D-039 tạo raw continuous `priority_score`, expected rank và gate JSON cho scan mới trong 10-rule ML scope (E14–E18, E24–E26).
- **Research Object:** 40 contextual scenarios, 300 findings, 10 source families của AWS Terraform/Checkov; demo D-040 nằm ngoài quần thể đánh giá khoa học (E04, E27–E30).

## Trả lời ngắn cho hội đồng

| Câu hỏi | Câu trả lời có chứng cứ |
|---|---|
| Vì sao context-aware? | Severity theo rule có thể bỏ qua exposure, privilege và business context, nên thiết kế kiểm tra context là hợp lý; kết quả không chứng minh context tự động cải thiện ranking (E01, E08–E10, E16). |
| Vì sao ưu tiên thay vì xem mọi finding như nhau? | Mục tiêu nghiên cứu là thứ tự remediation trong từng scenario, có human rank và NDCG@3 cho top findings; không nói findings dưới thấp là vô hại (E06–E07, E13). |
| Vì sao ML? | RF frozen được dùng để học tương tác giữa tín hiệu, so với hai baseline; quan sát M3 cao hơn M2 nhưng suy luận chưa kết luận (E10–E11, E17). |
| Vì sao không dùng CVSS/Checkov severity trực tiếp? | Raw scanner severity trống ở 300 benchmark rows; D-022 dùng mapping study-defined cho đối chứng, không tự nhận CVSS/native severity (E09). |
| Ground truth là gì? | `human_rank` unique 1..N theo scenario, AI-assisted và researcher-adjudicated; relevance và target dẫn xuất, không phải true risk tuyệt đối (E06–E07). |
| Mới gì so với scanner thông thường? | Nghiên cứu là tầng ưu tiên có context, benchmark/adjudication và family-aware evaluation; scanner vẫn cung cấp findings, prototype chỉ áp dụng kết quả theo scope hẹp (E01, E08, E12, E25). |
| Vì sao demo đổi score nhưng rank không đổi? | D-040 ghi bốn raw scores thay đổi, song quan hệ thứ tự của bốn scored findings giữ 1–4; score không phải xác suất hay metric khoa học (E29). |
| Demo chứng minh gì, không chứng minh gì? | Chứng minh pipeline accepted chạy trên một fixture frozen và giữ unsupported findings; không đo accuracy, causal effect, unseen-rule generalization hay raw Checkov completeness độc lập (E27–E30). |
| Vì sao chỉ 10 Checkov rules? | Applicability, feature semantics và severity mapping chỉ frozen cho 10 IDs; rule khác vẫn hiện nhưng không nhận fabricated RF score (E08–E09, E26). |
| Threats chính là gì? | 10 family, context thực nghiệm, ground truth adjudicated, rule lặp, cutoff rank 3/4, post-result formal mechanism và giới hạn provenance scanner/demo (E19, E22–E23, E30). |

## Điều kiện trước khi viết bản chính thức

1. Nhà nghiên cứu cung cấp mẫu luận văn, citation style và danh mục tài liệu related work đã kiểm chứng; E32 vẫn MISSING.
2. Mọi bảng số liệu phải copy nguyên từ JSON/CSV accepted theo E14–E22; không tính lại, chọn biến thể đẹp nhất hoặc rút ra p mới.
3. Khi trích demo, lấy [official JSON A](../results/prototype/gate_v1/demo_v1/context_dev.json) và [official JSON B](../results/prototype/gate_v1/demo_v1/context_prod.json), ghi chú raw Checkov JSON không lưu và checksum sidecar path đúng (E28–E31).
4. Kiểm tra câu chữ theo [D-033 acceptance](../results/main_analysis/cross_method_comparison_v1_acceptance.json) và [D-036 acceptance](../results/main_analysis/phase7_error_analysis_v1_acceptance.json) trước khi công bố hoặc bảo vệ.
