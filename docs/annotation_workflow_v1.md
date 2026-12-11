# Phase-4 Annotation Recording Workflow v1

Hướng dẫn vận hành theo `docs/annotation_protocol_v1.md` (`annotation-v1.0`)
và D-016; không bổ sung methodology.

## Hai artifact

- `results/main_annotation/annotation_packet_v1.csv`: context/evidence input
  chỉ đọc. Dùng `scenario_id`, `finding_id` để đối chiếu.
- `results/main_annotation/annotation_v1.csv`: nơi con người ghi annotation.
  Giữ nguyên `scenario_id`, `finding_id`, `finding_display_order`,
  `rubric_version` và toàn bộ 300 dòng.

`finding_display_order` chỉ là thứ tự trình bày, không phải gợi ý thứ hạng.
Không dùng builder để reset annotation đã nhập; builder từ chối ghi đè
artifact có nội dung khác empty template.

## Làm việc từng scenario

1. Mở một scenario trong packet và đọc business context trước.
2. Đọc toàn bộ N findings của scenario trước khi quyết định rank.
3. Kiểm tra Terraform excerpt và source references bổ sung khi cần.
   Khi cần source đầy đủ, yêu cầu người quản lý dữ liệu cung cấp source
   tương ứng scenario, giữ việc che generator identity theo D-016.
4. So sánh relative remediation priority trong scenario theo protocol.
5. Con người điền `human_rank`, `rationale`, `confidence`, `annotator_id`,
   `annotation_timestamp` vào các dòng tương ứng trong recording artifact.
6. Kiểm tra ranks dùng đúng mỗi số `1..N` một lần; rank 1 là ưu tiên cao nhất.
   Không để final ties. Mỗi finding phải có rationale riêng, confidence thuộc
   `high`, `medium`, `low` và reviewer metadata thực tế.
7. Timestamp dùng ISO-8601 có ngày và giờ:
   `YYYY-MM-DDTHH:MM:SS`, có thể thêm fraction, `Z` hoặc offset `+HH:MM`.
   Validator kiểm ngày/giờ hợp lệ và không tự điền timestamp hay annotator ID.
8. Kiểm tra scenario đã đầy đủ trước khi chuyển sang scenario kế tiếp.

## Validation

Chỉ trước khi bắt đầu annotation:

```bash
.venv/bin/python -B scripts/validate_phase4_annotation.py \
  --input results/main_annotation/annotation_v1.csv --state empty
```

Kiểm tra completion toàn bộ artifact:

```bash
.venv/bin/python -B scripts/validate_phase4_annotation.py \
  --input results/main_annotation/annotation_v1.csv --state completed
```

Có thể chạy `completed` khi đang nhập để xem lỗi theo scenario/finding;
chế độ này kiểm toàn bộ 300 dòng và sẽ FAIL khi còn scenario chưa hoàn thành.
Không dùng `empty` để kiểm artifact đã bắt đầu nhập. Validator không sửa file.

PASS `completed` xác nhận structural completion theo protocol, không tự
chứng nhận chất lượng rationale, freeze ground truth hay hoàn thành Phase 4.
Không đưa severity, feature vector, baseline/ML/evaluation hoặc relevance
vào recording artifact. Task tạo template không bắt đầu human annotation.


---

## Executed Workflow Addendum — D-017

The executed Phase-4 annotation workflow consisted of the following
stages.

### Stage A — Blind scenario review

For each Phase-4 scenario:

1. the approved D-016 annotation packet was reviewed;
2. all findings belonging to that scenario were considered
   together;
3. AI assistance was used to support security reasoning;
4. candidate relative priority ordering was produced;
5. the researcher accepted the final ordering written to
   `annotation_v1.csv`;
6. rationale and confidence were recorded.

The initial review did not use downstream baseline, ML or
evaluation results.

### Stage B — Completed-state validation

After all 40 scenarios were populated:

- 300 findings were present;
- every scenario contained a unique rank set `1..N`;
- rationale and confidence were complete;
- the completed-state validator passed.

### Stage C — Difficult-scenario cross-review

Six scenarios were selected for deeper review because of their
larger or more ambiguous security-finding sets:

- P4V1-S002
- P4V1-S009
- P4V1-S014
- P4V1-S019
- P4V1-S032
- P4V1-S038

Multiple AI assistants provided alternative security assessments.

The current annotation ranking/rationale could be inspected during
this stage because the purpose was to critique and adjudicate the
existing annotation.

The researcher reviewed the competing assessments and accepted the
v2 ranking.

The pre-v2 state was preserved as:

`results/main_annotation/annotation_v1.before_adjudication_v2_20261005_223816.csv`

The adjudication changed 99 rank cells across the six scenarios.

### Stage D — Rationale consistency audit

A separate read-only audit compared the adjudicated ranking with
ranking-sensitive language in rationale text.

Three rationale entries required wording correction:

- P4V1-S002 / display order 21;
- P4V1-S014 / display order 9;
- P4V1-S019 / display order 3.

Only rationale text and annotation timestamp were updated.

No `human_rank` was changed during this correction.

### Stage E — Current checkpoint

The annotation currently contains:

- 300 records;
- 300 unique findings;
- 40 contextual scenarios;
- complete `human_rank`;
- complete rationale;
- complete confidence;
- valid annotator provenance;
- valid rubric version.

`validate_phase4_annotation.py --state completed` passes with zero
errors.

The annotation is considered ranking-complete but not yet final
benchmark ground truth.

The next step is final global QA before relevance derivation and
annotation freeze.

## Executed Workflow Addendum — D-018

### Stage F — Final global annotation QA

After D-017 adjudication provenance was recorded, the complete
40-scenario annotation was subjected to read-only final QA.

The audit confirmed:

- completed-state structural validation PASS;
- zero rank-sensitive rationale conflicts;
- zero exact duplicated-rationale groups;
- 13 rank-3/rank-4 cutoff cases requiring manual review.

The cutoff review resulted in:

- four defensible semantic rank distinctions;
- nine weak or required total-order tie-breaks;
- zero ranking defects requiring another annotation change.

### Stage G — Ground-truth freeze

The accepted `annotation_v1.csv` is frozen by SHA-256 and recorded in
the Phase-4 freeze manifest.

No derived relevance was generated before this freeze.

The next workflow stage is post-freeze deterministic target derivation.

Baseline and ML evaluation remain downstream activities and must not
modify the frozen annotation.

## Executed Workflow Addendum — D-019

### Stage H — Deterministic post-freeze target derivation

The D-018 frozen annotation is used as the sole label source.

For each finding:

1. scenario size `N` is calculated from the frozen annotation;
2. `relevance_grade` is derived using the fixed 3/2/1/0 mapping;
3. `priority_target_norm` is derived from the complete human rank;
4. source annotation freeze ID and SHA-256 are retained;
5. the derived artifact is validated and checksummed.

The frozen annotation itself is not modified.

No severity baseline, contextual baseline, train/test split, model
prediction or final evaluation result participates in this process.

Baseline and ML execution remain downstream.
