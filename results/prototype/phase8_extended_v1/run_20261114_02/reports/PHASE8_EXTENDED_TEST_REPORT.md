# Extended P8 — báo cáo engineering thực tế

**Hoàn thành toàn bộ criteria: CHƯA ĐẠT**. Không thay expectations sau kết quả.

Cases trong matrix: 33; executions có record: 2. Statuses: `{'PASS': 2, 'FAIL': 0, 'BLOCKED': 0, 'NOT_RUN': 31}`. New synthetic fixtures theo manifest: 19; D-040 reference giữ nguyên.

Rule coverage end-to-end: 4/10; raw detection: 4/10. Context profiles quan sát: 0/8; identity/technical invariance: False. Gate states: ['REVIEW']. Unscorable observed: False.

| Case | Groups | Expected gate | Actual gate | Process exit | Test status | Problems |
|---|---|---|---|---:|---|---|
| REG-A |  |  |  |  | NOT_RUN |  |
| REG-B |  |  |  |  | NOT_RUN |  |
| NET-ROUTE |  |  |  |  | NOT_RUN |  |
| NET-UNKNOWN |  |  |  |  | NOT_RUN |  |
| NET-CONTROLS |  |  |  |  | NOT_RUN |  |
| IAM-STAR |  |  |  |  | NOT_RUN |  |
| IAM-MULTI |  |  |  |  | NOT_RUN |  |
| IAM-REFERENCE | [3] | REVIEW | REVIEW | 10 | PASS |  |
| IAM-RESTRICTED | [3] | REVIEW | REVIEW | 10 | PASS |  |
| S3-ABSENT |  |  |  |  | NOT_RUN |  |
| S3-PUBLIC |  |  |  |  | NOT_RUN |  |
| S3-CONTROLS |  |  |  |  | NOT_RUN |  |
| LAMBDA |  |  |  |  | NOT_RUN |  |
| CTX-01 |  |  |  |  | NOT_RUN |  |
| CTX-02 |  |  |  |  | NOT_RUN |  |
| CTX-03 |  |  |  |  | NOT_RUN |  |
| CTX-04 |  |  |  |  | NOT_RUN |  |
| CTX-05 |  |  |  |  | NOT_RUN |  |
| CTX-06 |  |  |  |  | NOT_RUN |  |
| CTX-07 |  |  |  |  | NOT_RUN |  |
| CTX-08 |  |  |  |  | NOT_RUN |  |
| MODULE-STATIC |  |  |  |  | NOT_RUN |  |
| MODULE-INDEXED |  |  |  |  | NOT_RUN |  |
| IAM-UNSCORABLE |  |  |  |  | NOT_RUN |  |
| GATE-PASS |  |  |  |  | NOT_RUN |  |
| ERR-SYNTAX |  |  |  |  | NOT_RUN |  |
| ERR-VALIDATE |  |  |  |  | NOT_RUN |  |
| ERR-PROVIDER |  |  |  |  | NOT_RUN |  |
| ERR-CONTEXT |  |  |  |  | NOT_RUN |  |
| ERR-DESTINATION |  |  |  |  | NOT_RUN |  |
| ERR-COLLISION |  |  |  |  | NOT_RUN |  |
| STABLE-MIXED |  |  |  |  | NOT_RUN |  |
| STABLE-REG |  |  |  |  | NOT_RUN |  |

## Coverage theo nhóm

| Group | Cases selected | PASS | FAIL |
|---|---:|---:|---:|
| 1: Baseline regression | 0 | 0 | 0 |
| 2: Network | 0 | 0 | 0 |
| 3: IAM | 2 | 2 | 0 |
| 4: S3/Data protection | 0 | 0 | 0 |
| 5: Compute/mixed | 0 | 0 | 0 |
| 6: 8-context sensitivity | 0 | 0 | 0 |
| 7: Unsupported/unscorable | 0 | 0 | 0 |
| 8: PASS/REVIEW/ERROR | 0 | 0 | 0 |
| 9: Stability | 0 | 0 | 0 |

## Context sensitivity

CSV có mọi scored finding/profile, raw score, expected rank, delta so CTX01, artifact/context/run IDs. Delta chỉ là thay đổi output vận hành; không effect size khoa học. Tám profiles là cùng một source, không tám nguồn độc lập. Không yêu cầu monotonic increase hoặc ranking thay đổi.


## Robustness / boundaries

Expected ERROR đúng mã/exit và schema là test PASS. Invalid output bị từ chối trước tool stages không bắt buộc tạo JSON; sentinel phải giữ nguyên. Unsupported/unscorable không được biến thành score. Passed-rule controls chỉ chứng minh scanner behavior, không tạo fabricated failed-finding features. Genuine ties kiểm trực tiếp saved scores. Stability so operational projection, bỏ timestamp và temporary tool paths; không yêu cầu byte-identical JSON.

Raw Checkov stdout của lượt matrix được observer lưu nguyên văn, kèm stage result/command/stdout/stderr. Observer chỉ trả nguyên result object từ accepted wrapper; không patch model, scanner predicates hoặc features. Đây là instrumented accepted CLI integration, không phải sửa production.

## Scientific interpretation

Chỉ chứng minh functional/integration behavior, output sensitivity và tái lập trong các case đã chạy. Không có independent human ground truth, metric ranking accuracy, p-value, CI, statistical superiority hoặc production generalization. D-030/D-033/D-036 và primary RF identity giữ nguyên. Future work có thể là independent GenAI corpus, expert annotation, source families và nghiên cứu ablation được phê duyệt riêng; không thực hiện ở đây.
