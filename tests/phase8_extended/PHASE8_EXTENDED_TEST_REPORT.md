# Extended P8 — báo cáo engineering thực tế

**Hoàn thành toàn bộ criteria: PASS**. Không thay expectations sau kết quả.

Latest verified revisions — không xóa failed executions. Cases trong matrix: 33; executions có record: 33. Statuses: `{'PASS': 33, 'FAIL': 0, 'BLOCKED': 0, 'NOT_RUN': 0}`. New synthetic fixtures theo manifest: 19; D-040 reference giữ nguyên.

Rule coverage end-to-end: 10/10; raw detection: 10/10. Context profiles quan sát: 8/8; identity/technical invariance: True. Gate states: ['ERROR', 'PASS', 'REVIEW']. Unscorable observed: True.

| Case | Groups | Expected gate | Actual gate | Process exit | Test status | Problems |
|---|---|---|---|---:|---|---|
| REG-A | [1] | REVIEW | REVIEW | 10 | PASS |  |
| REG-B | [1] | REVIEW | REVIEW | 10 | PASS |  |
| NET-ROUTE | [2] | REVIEW | REVIEW | 10 | PASS |  |
| NET-UNKNOWN | [2] | REVIEW | REVIEW | 10 | PASS |  |
| NET-CONTROLS | [2] | REVIEW | REVIEW | 10 | PASS |  |
| IAM-STAR | [3] | REVIEW | REVIEW | 10 | PASS |  |
| IAM-MULTI | [3] | REVIEW | REVIEW | 10 | PASS |  |
| IAM-REFERENCE | [3] | REVIEW | REVIEW | 10 | PASS |  |
| IAM-RESTRICTED | [3] | REVIEW | REVIEW | 10 | PASS |  |
| S3-ABSENT | [4] | REVIEW | REVIEW | 10 | PASS |  |
| S3-PUBLIC | [4] | REVIEW | REVIEW | 10 | PASS |  |
| S3-CONTROLS | [4] | REVIEW | REVIEW | 10 | PASS |  |
| LAMBDA | [5] | REVIEW | REVIEW | 10 | PASS |  |
| CTX-01 | [5, 6] | REVIEW | REVIEW | 10 | PASS |  |
| CTX-02 | [5, 6] | REVIEW | REVIEW | 10 | PASS |  |
| CTX-03 | [5, 6] | REVIEW | REVIEW | 10 | PASS |  |
| CTX-04 | [5, 6] | REVIEW | REVIEW | 10 | PASS |  |
| CTX-05 | [5, 6] | REVIEW | REVIEW | 10 | PASS |  |
| CTX-06 | [5, 6] | REVIEW | REVIEW | 10 | PASS |  |
| CTX-07 | [5, 6] | REVIEW | REVIEW | 10 | PASS |  |
| CTX-08 | [5, 6] | REVIEW | REVIEW | 10 | PASS |  |
| MODULE-STATIC | [7] | REVIEW | REVIEW | 10 | PASS |  |
| MODULE-INDEXED | [7] | REVIEW | REVIEW | 10 | PASS |  |
| IAM-UNSCORABLE | [7] | REVIEW | REVIEW | 10 | PASS |  |
| GATE-PASS | [8] | PASS | PASS | 0 | PASS |  |
| ERR-SYNTAX | [8] | ERROR | ERROR | 20 | PASS |  |
| ERR-VALIDATE | [8] | ERROR | ERROR | 20 | PASS |  |
| ERR-PROVIDER | [8] | ERROR | ERROR | 20 | PASS |  |
| ERR-CONTEXT | [8] | ERROR | ERROR | 20 | PASS |  |
| ERR-DESTINATION | [8] | ERROR | None | 20 | PASS |  |
| ERR-COLLISION | [8] | ERROR | None | 20 | PASS |  |
| STABLE-MIXED | [9] | REVIEW | REVIEW | 10 | PASS |  |
| STABLE-REG | [9] | REVIEW | REVIEW | 10 | PASS |  |

## Coverage theo nhóm

| Group | Cases selected | PASS | FAIL |
|---|---:|---:|---:|
| 1: Baseline regression | 2 | 2 | 0 |
| 2: Network | 3 | 3 | 0 |
| 3: IAM | 4 | 4 | 0 |
| 4: S3/Data protection | 3 | 3 | 0 |
| 5: Compute/mixed | 9 | 9 | 0 |
| 6: 8-context sensitivity | 8 | 8 | 0 |
| 7: Unsupported/unscorable | 3 | 3 | 0 |
| 8: PASS/REVIEW/ERROR | 7 | 7 | 0 |
| 9: Stability | 2 | 2 | 0 |

## Context sensitivity

CSV có mọi scored finding/profile, raw score, expected rank, delta so CTX01, artifact/context/run IDs. Delta chỉ là thay đổi output vận hành; không effect size khoa học. Tám profiles là cùng một source, không tám nguồn độc lập. Không yêu cầu monotonic increase hoặc ranking thay đổi.

| Profile | Scored rows | Findings đổi rank so CTX01 | Gate |
|---|---:|---:|---|
| CTX01 | 10 | 0 | REVIEW |
| CTX02 | 10 | 0 | REVIEW |
| CTX03 | 10 | 5 | REVIEW |
| CTX04 | 10 | 3 | REVIEW |
| CTX05 | 10 | 0 | REVIEW |
| CTX06 | 10 | 2 | REVIEW |
| CTX07 | 10 | 3 | REVIEW |
| CTX08 | 10 | 3 | REVIEW |

## Robustness / boundaries

Expected ERROR đúng mã/exit và schema là test PASS. Invalid output bị từ chối trước tool stages không bắt buộc tạo JSON; sentinel phải giữ nguyên. Unsupported/unscorable không được biến thành score. Passed-rule controls chỉ chứng minh scanner behavior, không tạo fabricated failed-finding features. Genuine ties kiểm trực tiếp saved scores. Stability so operational projection, bỏ timestamp và temporary tool paths; không yêu cầu byte-identical JSON.

Raw Checkov stdout của lượt matrix được observer lưu nguyên văn, kèm stage result/command/stdout/stderr. Observer chỉ trả nguyên result object từ accepted wrapper; không patch model, scanner predicates hoặc features. Đây là instrumented accepted CLI integration, không phải sửa production.

## Scientific interpretation

Chỉ chứng minh functional/integration behavior, output sensitivity và tái lập trong các case đã chạy. Không có independent human ground truth, metric ranking accuracy, p-value, CI, statistical superiority hoặc production generalization. D-030/D-033/D-036 và primary RF identity giữ nguyên. Future work có thể là independent GenAI corpus, expert annotation, source families và nghiên cứu ablation được phê duyệt riêng; không thực hiện ở đây.

## Execution history bắt buộc

33 logical cases; **35 CLI executions**: run01 = 31 PASS + 2 fixture-design FAIL; run02 = 2 corrected-case PASS + 31 NOT_RUN do filter. Latest verified revisions = 33 PASS/0 FAIL/0 BLOCKED/0 NOT_RUN. Không gọi 35/35 executions PASS. New fixtures có 19 logical roots; hai root có revision2, tổng 21 source versions. Aggregate assembly không chạy CLI. Original failures và source v1 nằm trong run01/revision_history. Matrix expectations không đổi.

## Giới hạn coverage

10/10 rule có ít nhất một failed finding được trích feature và score end-to-end trong case QA PASS. Không đồng nghĩa mọi resource type/source form hoặc mọi positive/negative feature state được phủ. CSV tách raw PASSED observations, explicit negative-control assertions, explicit feature/reference checks và observed domains. IAM data-source reference v1 không tạo failed policy rule như dự kiến; khả năng ấy không được tuyên bố covered. JSON heredoc revision2 có legitimate unknown. Zero-resource PASS chỉ kiểm pipeline/gate, không proof of secure AWS.

## QA harness validation

10 synthetic harness unit tests PASS after sentinel/subset/checksum regressions. A checksum self-reference defect in new consolidation harness was detected and fixed without rerunning cases; invalid manifest preserved. See TH-02. Final verification must have zero checksum mismatches.
