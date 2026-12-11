# Research and Implementation Decisions

This file records accepted decisions that affect implementation.

This file does not replace the full research specification in
`docs/THESIS_CONTEXT.md`.

---

## D-001 — Authoritative Research Specification

Status: Accepted

Decision:

`docs/THESIS_CONTEXT.md` is the primary source of truth for the
current research design and methodology.

Older research protocol documents remain historical/supporting
references.

If they conflict with THESIS_CONTEXT.md, the latter takes
precedence.

---

## D-002 — Research Design vs Existing Code

Status: Accepted

Decision:

Existing implementation does not automatically define the research
methodology.

If implementation conflicts with the approved research design,
the conflict must be reported.

The methodology must not be silently changed simply to preserve
existing code behavior.

---

## D-003 — Applicability Is Not Unknown

Status: Accepted

Decision:

A contextual feature that is not applicable to a finding/rule is
semantically different from an unknown feature value.

Non-applicable:
the feature does not belong to the semantics of that rule/finding.

Unknown:
the feature is applicable, but its value cannot be reliably
determined from available evidence.

These states must not be collapsed.

---

## D-004 — Context Evidence

Status: Accepted

Decision:

Contextual feature extraction should retain sufficient evidence to
trace important extracted values back to the Terraform source.

No fabricated evidence or silent default evidence is permitted.

---

## D-005 — Research Integrity

Status: Accepted

Implementation must not introduce undocumented heuristics simply
to improve downstream metrics.

In particular, avoid:

- target leakage
- data leakage
- silent fallback labels
- fabricated context
- evaluation contamination
- methodology changes made only to make tests pass

---

## D-006 — Current Phase Boundary

Status: Accepted

Do not advance to final ML training/evaluation until the
finding-level contextual feature dataset and semantic validation
are considered stable.

---

## D-007 — IAM Statement-Level Context Scope

Status: Accepted

Decision:

IAM contextual features defined at statement level must be derived
from the Checkov-relevant IAM policy statement, not from an
aggregation of unrelated statements in the surrounding policy.

A statement may be used when it can be identified deterministically
from approved evidence, such as a valid Checkov `evaluated_keys`
statement index combined with a successfully parsed corresponding
statement block.

If the Checkov-relevant statement cannot be identified reliably:

- do not aggregate all `Action` or `Resource` values from the policy
  as a substitute;
- do not infer a negative or positive value from unrelated
  statements;
- applicable statement-dependent contextual features must use
  `unknown`;
- non-applicable features remain `not_applicable` according to the
  applicability matrix.

This applies at minimum to statement-dependent IAM features such as:

- `wildcard_action`
- `wildcard_resource`
- `privilege_impact`

A parser failure caused only by supported Terraform/HCL syntax is an
implementation defect and should be fixed rather than treated as
research uncertainty.

This decision does NOT yet define or modify the exact mapping of
`privilege_impact` values `0`–`3`. That mapping remains a separate
research-semantic issue.

---

## D-008 — Privilege Impact Measures Potential IAM Capability

Status: Accepted

Decision:

`privilege_impact` is an ordinal contextual feature describing the
potential authorization capability granted by the Checkov-relevant
IAM policy statement.

It does NOT represent:

- final security risk;
- scanner severity;
- effective runtime authorization;
- human priority;
- resource exposure or resource breadth.

Resource breadth is represented separately by contextual features
such as `wildcard_resource`.

The approved values are:

### `0` — No granted privilege capability

Use `0` only when available evidence establishes that the relevant
statement does not grant an authorization capability.

A deterministically identified `Effect = "Deny"` statement is the
primary supported case.

### `1` — Read / observation capability

Use `1` for resolved actions whose capability is limited to reading,
listing, describing, querying, or otherwise observing resources
without modifying their state or authorization configuration.

### `2` — Operational mutation / resource-control capability

Use `2` for resolved non-privilege-administration actions capable of
creating, modifying, deleting, starting, stopping, updating, or
otherwise changing resource or service state.

Resource wildcard/scoping does not independently change this level.

### `3` — Privilege administration / delegation / unrestricted control

Use `3` when resolved actions establish direct capability to manage,
delegate, assume, alter, or escalate identity, role, policy,
permission, or equivalent authorization control.

Explicit unrestricted actions such as:

- `Action = "*"`
- `iam:*`

also belong to level `3`.

A non-IAM service wildcard such as `s3:*` is not automatically
level `3` solely because it contains `*`; it must be classified
according to the capability taxonomy unless the action represents
unrestricted cross-service or privilege-administration capability.

### `unknown`

Use `unknown` when `privilege_impact` is applicable but the available
static evidence is insufficient to determine the level reliably.

This includes, as applicable:

- unresolved statement selection;
- unresolved `Effect`;
- unresolved `Action`;
- partially resolved Action expressions where the unresolved portion
  could change the resulting level;
- actions not covered by the approved capability taxonomy.

Unknown or unresolved `Resource` scope does not by itself make
`privilege_impact` unknown because resource breadth is modeled
separately.

### `not_applicable`

Use `not_applicable` only when the applicability matrix establishes
that `privilege_impact` is not meaningful for the finding/rule.

## Multiple Actions

For a statement containing multiple fully resolved Actions:

- classify each Action independently;
- use the maximum resulting privilege level.

If one or more Actions are unresolved and could increase or otherwise
change the resulting level, return `unknown`.

If an already resolved Action establishes level `3`, additional
unresolved Actions cannot increase the ordinal level and do not
invalidate that level solely for this reason.

## Effect

`Effect = "Deny"` produces level `0` because the statement does not
grant the represented capability.

If `Effect` cannot be determined reliably, use `unknown`.

## Condition

`privilege_impact` measures potential capability rather than fully
evaluated effective authorization.

Therefore the presence of `Condition` does not automatically reduce
the privilege level.

The Condition must remain traceable in evidence when available.

This decision does not claim that the capability is exercisable in
every runtime context.

## Resource Scope

`privilege_impact` must not encode resource breadth.

The following must therefore not independently raise or lower the
privilege level:

- wildcard Resource;
- explicitly scoped Resource;
- unresolved Resource expression.

Resource breadth is represented by the appropriate resource-scope
context feature such as `wildcard_resource`.

## Research Integrity

The mapping must be derived only from objective IAM statement
evidence.

It must not be inferred from:

- human priority labels;
- final risk scores;
- model predictions;
- desired experimental results.

The Action capability taxonomy used to operationalize levels `1`,
`2`, and `3` must be explicit, deterministic, version-controlled,
and auditable.

Unknown Actions must not silently default to level `1`.

---

## D-009 — Finding-Level Context Feature Evidence Contract

Status: Accepted

Decision:

Every contextual feature value used by the research dataset must be
supported by deterministic, auditable static evidence.

The approved evidence representation uses:

- one shared provenance object for the finding/source context; and
- one decision-basis object for each applicable contextual feature.

This avoids duplicating common provenance while preserving
feature-level traceability.

## Evidence States

A determined feature value requires evidence that identifies:

- the relevant object and analysis scope;
- source references or deterministic derived references;
- the extraction/inference method and version;
- observed facts;
- the conclusion derived from those facts.

Absence of positive evidence must NOT be treated as evidence for a
negative state.

Negative states such as `no` or `internal` require evidence that the
relevant analysis scope was examined sufficiently to support the
negative conclusion.

## Unknown

`unknown` represents research-relevant static uncertainty.

It may be used when:

- the feature is applicable;
- extraction/selection was successfully attempted;
- available static evidence is insufficient to determine the value;
- the reason for uncertainty is recorded.

Examples include:

- unresolved Terraform references;
- partially resolved expressions;
- incomplete static relationship/path resolution;
- supported constructs whose value cannot be determined statically.

Operational failures must NOT be converted into `unknown`.

Examples of operational failures include:

- missing required source artifact;
- parser failure on a construct that should be supported;
- extractor exception;
- corrupted evidence input.

Such cases are extraction/validation failures and must not be
accepted as valid contextual observations.

## Not Applicable

`not_applicable` is determined only by the approved applicability
contract.

It does not require fabricated Terraform/source evidence.

Evidence for `not_applicable` must identify at minimum:

- rule/check identifier;
- feature identifier;
- applicability-matrix provenance/version.

## Scanner Evidence

A Checkov `FAILED` result establishes the scanner finding and its
rule context.

A scanner failure alone is not sufficient evidence for a contextual
feature value when that feature claims a property of the Terraform
configuration or infrastructure context.

Scanner evidence must be combined with deterministic source/config
evidence appropriate to the feature.

## Source Scope

Evidence may use:

- explicit Terraform configuration;
- deterministic references between resources within the candidate
  artifact;
- Checkov finding metadata and evaluated keys;
- approved versioned taxonomies or deterministic mappings.

Evidence v1 must not silently materialize provider/runtime defaults
as if they were explicit Terraform literals.

If a provider default is later used as research evidence, that
behavior requires explicit versioned documentation.

## Network Evidence

Network-related conclusions must preserve direction and the
deterministic relationship/path used to support the value.

For positive exposure/reachability conclusions, evidence must record
the explicit configuration and relevant path elements.

For negative/internal conclusions, the relevant static scope must be
sufficiently resolved to support the absence of the exposure/path.

If required network relationships cannot be resolved statically,
the applicable feature must be `unknown`.

Literal network facts that do not appear in explicit or otherwise
approved evidence must not be fabricated.

## IAM Evidence

IAM evidence must conform to D-007 and D-008.

For statement-dependent IAM features, evidence must preserve as
applicable:

- statement-selection provenance;
- evaluated-keys relationship;
- selected statement index;
- source location;
- Effect;
- raw and resolved Actions;
- unresolved Action expressions;
- raw and resolved Resources;
- unresolved Resource expressions;
- wildcard match evidence;
- IAM Action capability taxonomy version;
- Action-to-capability classification;
- Condition when present.

For `privilege_impact`, evidence must make the D-008 classification
reproducible.

## Resource Role

`resource_role` must be derived through an explicit,
version-controlled `resource_type -> resource_role` taxonomy.

A recognized resource type not assigned to a specialized role may
use the approved `other` category.

A missing or unreadable resource type is not equivalent to `other`;
it is an extraction/data-quality failure.

The exact resource-role taxonomy must be audited and versioned
before final feature-dataset acceptance.

## Encryption and Logging

For scanner-aligned control features such as
`encryption_missing` and `logging_missing`, evidence must preserve:

- scanner rule/check provenance; and
- deterministic source/config evidence supporting whether the
  specific control required by that rule is present or absent.

For controls represented by relationships or separate Terraform
resources, the relevant candidate scope must be checked rather than
using absence from a short source snippet as proof.

## Evidence Versioning

Evidence must carry a versioned evidence contract or equivalent
stable identifier.

Versioned supporting artifacts such as:

- applicability matrix;
- IAM Action taxonomy;
- resource-role taxonomy;

must be identifiable through version or reproducible content hash.

## Research Integrity

Evidence must not be derived from:

- human priority labels;
- target values;
- model predictions;
- desired experiment results.

Evidence validation and feature extraction must remain independent
of downstream ranking performance.

---

## D-010 — Versioned Resource Role Taxonomy

Status: Accepted

Decision:

`resource_role` represents the functional security domain of the
Terraform object type.

It is a type-level contextual feature.

It does NOT attempt to infer:

- the actual business purpose of an individual resource;
- data sensitivity;
- workload criticality;
- resource importance;
- runtime usage from resource names or naming conventions.

The approved roles are:

### `identity`

Terraform objects whose primary security function concerns identity,
authorization, trust, IAM policy, role, or permission semantics.

### `primary_data`

Persistent data/storage resources and Terraform objects that directly
configure storage, access, ownership, or lifecycle controls for those
data resources.

The label does not assert that the resource contains the most
important business data.

### `logging`

Terraform objects whose primary function is audit, log, or telemetry
collection/storage.

General security detection services are not automatically classified
as logging.

### `network`

Terraform objects whose primary function concerns connectivity,
routing, addressing, ingress/egress, edge exposure, traffic
distribution, filtering, or network security controls.

### `compute`

Terraform objects whose primary function concerns workload execution,
compute capacity, compute deployment configuration, or workload
orchestration.

### `other`

A recognized Terraform object type that has been explicitly reviewed
and does not belong to the five specialized roles above.

`other` is an explicit taxonomy decision, not a fallback.

## Mapping Rules

The taxonomy must use explicit, version-controlled
`resource_type -> resource_role` entries.

Prefix inference such as:

`aws_iam_* -> identity`

is not sufficient for the accepted taxonomy.

Configuration or attachment objects may be assigned to the security
domain they directly govern, but each such mapping must be explicit
in the taxonomy.

Dynamic role inheritance from another Terraform resource is not part
of taxonomy v1.

## Missing and Unmapped Types

An empty, missing, or unreadable `resource_type` must not be mapped
to `other`.

A non-empty resource type absent from the approved taxonomy must also
not silently fall back to `other`.

For an in-scope research finding, either case is a data-quality /
extraction failure requiring review.

Research-scope filtering occurs before contextual-feature extraction.
A finding outside the approved research rule scope does not require
a `resource_role` observation merely because it exists in the raw
scanner corpus.

## Approved v1 Mappings

### identity

- aws_iam_policy
- aws_iam_role_policy
- aws_iam_role_policy_attachment
- aws_iam_policy_document

### primary_data

- aws_s3_bucket
- aws_db_instance
- aws_rds_cluster
- aws_rds_cluster_instance
- aws_rds_global_cluster
- aws_dynamodb_table
- aws_elasticache_replication_group
- aws_secretsmanager_secret
- aws_ssm_parameter
- aws_s3_bucket_lifecycle_configuration
- aws_s3_bucket_ownership_controls
- aws_s3_bucket_policy
- aws_s3_bucket_public_access_block

### logging

- aws_cloudwatch_log_group
- aws_cloudtrail
- aws_flow_log

### network

- aws_vpc
- aws_subnet
- aws_security_group
- aws_security_group_rule
- aws_vpc_security_group_ingress_rule
- aws_vpc_security_group_egress_rule
- aws_lb
- aws_lb_listener
- aws_lb_target_group
- aws_network_acl
- aws_network_acl_rule
- aws_networkfirewall_firewall
- aws_networkfirewall_firewall_policy
- aws_networkfirewall_rule_group
- aws_eip
- aws_route53_zone
- aws_cloudfront_distribution
- aws_wafv2_web_acl
- aws_api_gateway_method
- aws_api_gateway_method_settings
- aws_api_gateway_rest_api
- aws_api_gateway_stage
- aws_apigatewayv2_route
- aws_apigatewayv2_stage

### compute

- aws_instance
- aws_lambda_function
- aws_eks_cluster
- aws_autoscaling_group
- aws_launch_configuration
- aws_launch_template
- aws_glue_crawler
- aws_glue_job
- aws_sfn_state_machine

### other

- aws_dlm_lifecycle_policy
- aws_guardduty_detector
- aws_kinesis_firehose_delivery_stream
- aws_kms_key
- aws_sns_topic

## Versioning

The operational taxonomy must be stored in a version-controlled
artifact with a stable version identifier.

Evidence for `resource_role` must preserve at minimum:

- input `resource_type`;
- resulting `resource_role`;
- taxonomy version or reproducible content hash;
- mapping entry used.

The taxonomy must be frozen before the final contextual-feature
dataset is frozen.

---

## D-011 — Network Context Semantics and Unknown Reason Codes

Status: Accepted

Decision:

Network contextual features represent deterministic static properties
of the Terraform/network object directly associated with the finding.

They do not require proof that a production workload is currently
using the configured network path unless the feature itself requires
such an attachment to establish its value.

## Reachability

`reachability` represents the statically configured network
reachability scope of the relevant resource or network control.

`reachability=internet` may be concluded when explicit Terraform
configuration establishes an Internet-directed path or destination
for the relevant network object.

Examples include:

- a subnet deterministically associated with a route table containing
  a default route to an Internet Gateway;
- an applicable egress security-group rule whose destination is an
  Internet-wide CIDR such as `0.0.0.0/0`.

For a security-group rule, this classification describes the
configured reachability scope of the rule. It does not assert that a
specific runtime workload is currently attached to that security
group.

`reachability=internal` requires static evidence that the relevant
network scope is limited to internal/private destinations.

If the route, destination, association, or other relationship
required to determine the configured scope cannot be resolved
statically, the value is `unknown`.

## Internet Exposure

`internet_exposure` represents direct inbound exposure from the
Internet.

An Internet route, public subnet, public-IP assignment capability,
or outbound rule alone does not prove `internet_exposure=yes`.

A positive value requires deterministic evidence of the inbound
exposure semantics relevant to the affected resource, such as:

- an Internet-facing endpoint; or
- an inbound network control/path explicitly permitting Internet
  origin traffic.

If the static evidence establishes Internet routing capability but
does not establish the required inbound relationship,
`internet_exposure` remains `unknown` when applicable.

## Public Access

`public_access` represents whether the affected resource is
statically demonstrated to be publicly accessible.

Missing a preventive security control alone is not evidence that a
resource is public.

For S3-related public-access findings, a missing Public Access Block
does not by itself establish public access.

The analysis must record candidate-specific evidence concerning the
relevant explicit controls available in the Terraform candidate,
including as applicable:

- Public Access Block;
- bucket policy;
- ACL or equivalent explicit access configuration.

Provider/runtime defaults must not be silently materialized as
Terraform evidence.

If the explicit static configuration does not establish either
public or non-public access, the value is `unknown`.

## CKV_AWS_130 Subnet Semantics

For a subnet finding:

- deterministic route-table association plus a default route to an
  Internet Gateway is sufficient evidence for
  `reachability=internet`;

- `map_public_ip_on_launch=true` records public-IP assignment
  capability but does not alone establish
  `internet_exposure=yes` or `public_access=yes`;

- without sufficient endpoint/workload/inbound-access evidence,
  applicable `internet_exposure` and `public_access` remain
  `unknown`.

Therefore subnet reachability and workload/public exposure must not
be collapsed into the same concept.

## CKV_AWS_382 Egress Semantics

For an applicable egress-rule finding, an explicit egress
destination of `0.0.0.0/0` or equivalent Internet-wide destination
is sufficient to establish configured
`reachability=internet`.

This does not assert runtime workload attachment and does not imply
inbound Internet exposure.

## Approved Unknown Reason Codes

Evidence v1 must use a deterministic reason code when an applicable
feature is `unknown`.

Approved D-009 v1 reason codes are:

- `unresolved_reference`
- `partially_resolved_expression`
- `insufficient_static_relationship`
- `insufficient_static_path`
- `insufficient_access_control_evidence`
- `unresolved_statement`
- `unresolved_effect`
- `unresolved_action`
- `unresolved_resource`
- `unclassified_action`
- `unsupported_static_construct`

A human-readable reason detail may accompany the code.

These reason codes describe research-relevant static uncertainty.

Operational failures such as missing required source files, parser
defects on supported syntax, extractor exceptions, corrupted inputs,
or invalid taxonomy/configuration must not be represented using these
codes and must not be converted into research `unknown`.

## Evidence Requirements

Evidence for network features must distinguish:

- facts that were successfully resolved;
- relationships or path elements that remain unresolved;
- the final feature conclusion.

An `unknown` explanation must not claim that a path element is
missing when that element was actually found and resolved.

This decision does not change the applicability matrix.

---

## D-012 — S3 Static Public-Access Evidence Contract

Status: Accepted

Decision:

For S3 findings, `public_access` represents public-access state that
can be demonstrated statically from the Terraform candidate.

It does NOT claim effective deployed/runtime accessibility and does
not infer account-level or organization-level state that is absent
from the candidate.

For an applicable S3 finding:

### `yes`

`public_access=yes` requires at least one deterministically resolved
public-access mechanism for the affected bucket and explicit
candidate-level evidence that the corresponding bucket-level Public
Access Block controls do not neutralize that mechanism.

An ACL-based public-access proof requires:

- a deterministically resolved public ACL such as `public-read` or
  `public-read-write`, or another explicitly approved equivalent;
- the ACL to apply to the affected bucket;
- `block_public_acls = false`;
- `ignore_public_acls = false`.

A bucket-policy-based public-access proof requires:

- a deterministically resolved `Allow` statement;
- a public principal such as `"*"` or an explicitly approved
  equivalent;
- resources corresponding to the affected bucket or its objects;
- no unresolved or unsupported `Condition` that can change the public
  nature of the grant;
- `block_public_policy = false`;
- `restrict_public_buckets = false`.

If multiple mechanisms exist, one fully demonstrated and unblocked
public mechanism is sufficient for `yes`.

### `no`

`public_access=no` requires positive preventive evidence.

For Evidence v1, a sufficient S3 negative proof is an explicitly
resolved bucket-level Public Access Block for the affected bucket
with all four controls set to `true`:

- `block_public_acls`
- `ignore_public_acls`
- `block_public_policy`
- `restrict_public_buckets`

Absence of a public ACL, bucket policy, or Public Access Block is not
sufficient negative evidence.

### `unknown`

Use `unknown` when the feature is applicable but the static candidate
does not provide enough deterministic evidence for either `yes` or
`no`.

This includes, at minimum:

- missing or only partially specified Public Access Block state;
- unresolved ACL, policy, principal, resource, or cross-resource
  reference;
- public-policy `Condition` whose effect is not covered by the
  approved static contract;
- conflicting or incomplete public-grant and blocking controls;
- reliance on provider, account, organization, or runtime state that
  is not represented in the candidate.

Missing configuration must not be interpreted as a default value.

### Scope boundary

This contract measures candidate-level static IaC evidence.

AWS account-level, organization-level, runtime, or externally managed
controls are outside the value inference unless they are explicitly
represented by approved evidence.

Therefore `public_access=yes` means that the candidate statically
demonstrates public access under this contract; it must not be
described as proof that a deployed bucket is publicly reachable at
runtime.

`not_applicable` remains controlled exclusively by the approved
applicability matrix.

---

## D-013 — Phase-4 Benchmark Identity and Scope

Status: Accepted

Decision:

The main Phase-4 prioritization benchmark MUST be constructed from
the frozen Feature Spec v1.0 population represented by:

- `results/main_context_features/features_v1.csv`

The frozen Phase-3 feature population remains the authoritative
finding-level input population for Phase 4.

Historical contrastive CTX annotation artifacts MUST NOT be merged
into the main Phase-4 benchmark because they belong to a separate
historical/contrastive pipeline and do not share the frozen
Feature Spec v1.0 finding identifiers.

They may only be reused later as a separately identified secondary
contrastive-context analysis dataset if explicitly approved.

### Identity hierarchy

Phase-4 benchmark records SHALL use the following conceptual
identity hierarchy:

`source_id`
→ `source_task_id`
→ `family_id`
→ `artifact_id`
→ `scenario_id`
→ `finding_id`

For the current GenIaC research population:

- `source_id` = `geniac-secbench`;
- `source_task_id` = the upstream GenIaC infrastructure
  task/scenario identifier;
- `artifact_id` = the frozen `candidate_id`;
- `finding_id` = the frozen Feature Spec v1.0 `finding_id`.

`family_id` MUST conservatively group artifacts that originate from
the same upstream infrastructure intent, task, controlled base
artifact, or sufficiently close lineage such that separating them
across evaluation partitions could cause leakage.

All contextual variants derived from the same technical artifact or
lineage MUST remain in the same `family_id`.

### Scenario definition

For Phase 4, an annotation/evaluation scenario represents:

one selected technical artifact
+
one explicit approved business-context assignment
+
all in-scope frozen findings belonging to that artifact.

The upstream GenIaC `scenario_id` / task identifier MUST NOT be
automatically treated as the final evaluation `scenario_id`.

The final benchmark `scenario_id` will be assigned only after the
artifact scope and explicit business context have been approved.

### Benchmark sampling

Tier-3 Prioritization Benchmark selection MUST occur at the
family/artifact level.

Individual findings MUST NOT be independently sampled to construct
the benchmark.

When an artifact/scenario is selected, all of its in-scope frozen
findings MUST be retained.

Findings MUST NOT be truncated merely to reduce annotation effort or
to force a desired scenario size.

Benchmark selection MUST use predefined criteria established before
human annotation or model evaluation.

Preferred benchmark scenarios:

- contain at least 3 in-scope findings;
- preferably contain at least 5 in-scope findings;
- provide useful security-rule and resource diversity;
- avoid domination by near-duplicate artifacts.

Scenario-size preference is an eligibility/sampling consideration,
not permission to truncate findings from a selected scenario.

### Business context

Business context MUST be represented using explicit scenario
metadata.

At minimum, the approved context design may use fields such as:

- `environment`
- `asset_criticality`
- `data_sensitivity`

Business context MUST NOT be inferred from:

- Terraform resource names;
- filenames;
- generation model names;
- scanner finding names;
- human priority ranks;
- baseline outputs;
- ML predictions;
- final experiment results.

The exact context values for individual Phase-4 scenarios are NOT
defined by this decision and require a separate approved assignment
protocol before annotation begins.

### Main versus contrastive benchmark

The main Phase-4 benchmark uses one approved explicit business
context assignment for each selected artifact/scenario.

Controlled Context A/B variants are reserved for the secondary
contrastive-context experiment unless separately approved for the
main benchmark.

Context variants MUST NOT automatically generate or imply a human
priority label. Each scenario that is annotated requires independent
human ranking according to the frozen annotation protocol.

### Leakage boundary

Train/test or cross-validation partitioning MUST operate at
`family_id` level.

Artifacts or contextual variants belonging to the same family MUST
NOT appear across different evaluation partitions.

### Not decided by D-013

D-013 does NOT yet define:

- the exact families/artifacts selected for Tier-3;
- the final number of benchmark scenarios;
- the exact business-context values assigned to each scenario;
- whether scanner severity is visible to the annotator;
- human ranks or rationales;
- the Random Forest numeric training target;
- final train/test or GroupKFold configuration.

Those remain separate Phase-4 research decisions and MUST be frozen
before the corresponding downstream step.

---

## D-014 — Tier-3 Benchmark Selection and Family Boundary

Status: Accepted

Decision:

The main Phase-4 Tier-3 Prioritization Benchmark SHALL use a
predefined artifact-level selection rule over the frozen Feature
Spec v1.0 population.

### Family boundary

For the current GenIaC-SecBench population, artifacts sharing the
same exact upstream `source_task_id` belong to the same leakage
family.

The exact upstream task identifier is authoritative for this rule.
For example, `aws-tf-001` and `complex-aws-tf-001` are different
tasks and MUST NOT be grouped merely because their numeric suffixes
match.

All generated artifacts originating from the same upstream task
MUST remain in the same family for later train/validation/test
partitioning.

No cross-task family merge is currently required because the
Phase-4 lineage audit did not identify sufficient reproducible
evidence of shared controlled-base lineage or near-duplicate
structure across different upstream tasks.

If such evidence is discovered later, the family boundary MUST NOT
be changed silently. A separate explicit research decision is
required before experimental splitting.

### Tier-3 selection rule

The main Tier-3 benchmark SHALL select every frozen artifact having
at least three in-scope frozen findings:

`artifact_finding_count >= 3`

Selection is performed at artifact level, never at individual
finding level.

When an artifact is selected, ALL of its in-scope frozen findings
MUST be retained.

No finding may be removed to reduce annotation effort or to force a
desired scenario size.

Under Feature Spec v1.0, this rule selects:

- 40 artifacts;
- 300 frozen findings;
- 10 upstream-task families under the accepted family rule;
- all 10 research-scope Checkov rules;
- all 9 observed research-scope resource types.

All 40 selected artifacts satisfy the size requirement for
NDCG@3-oriented ranking analysis.

Twenty selected artifacts additionally contain at least five
findings and are size-eligible for NDCG@5 analysis.

These counts are frozen against the current Feature Spec v1.0
population and MUST be reproduced by the official Tier-3 manifest
builder.

### Excluded low-density artifacts

The remaining 41 frozen artifacts contain only one or two in-scope
findings each.

They remain part of the accepted Phase-3 frozen feature population
and MUST NOT be deleted or reclassified as invalid data.

They are excluded only from the MAIN Tier-3 human-ranking benchmark
because they do not meet the predefined minimum ranking-density
criterion.

They may still be used for descriptive corpus analysis or another
explicitly approved secondary analysis, but they MUST NOT be added
post hoc to improve model or metric results.

### Scenario construction

This decision selects technical artifacts only.

It does NOT yet assign final evaluation `scenario_id` values.

Under D-013, each selected artifact becomes an annotation/evaluation
scenario only after receiving one explicit approved business-context
assignment.

Therefore the next Phase-4 steps are:

selected artifact
→ family metadata
→ explicit business-context assignment
→ final scenario_id
→ human annotation

Business context MUST NOT be inferred from Terraform names, model
names, scanner outputs, severity, baseline outputs, human rankings,
or ML results.

### Historical CTX artifacts

Historical CTX annotation artifacts remain excluded from the main
Feature Spec v1.0 Tier-3 benchmark under D-013.

They are not used to increase the selected scenario count or finding
count.

### Anti-leakage rule

Later experimental partitions MUST operate at `family_id` level.

Artifacts sharing the same accepted family MUST NOT appear across
different evaluation partitions.

Individual findings MUST NEVER be independently randomized across
partitions.

### Independence from experimental results

The Tier-3 selection rule is frozen before:

- human priority annotation;
- severity-baseline evaluation;
- contextual-baseline evaluation;
- Random Forest training;
- final ranking metrics.

The selection MUST NOT be changed because of model performance,
baseline performance, NDCG, Spearman, or statistical results.

### Scope of this decision

D-014 freezes:

- the family-boundary rule for the current GenIaC population;
- the main Tier-3 artifact-density selection criterion;
- the expected benchmark artifact/finding counts.

D-014 does NOT yet freeze:

- business-context values;
- final scenario IDs;
- annotation packet visibility;
- human ranks;
- relevance labels;
- ML target encoding;
- family-based train/test validation strategy.

Those remain separate Phase-4 / experimental decisions.

---

## D-015 — Controlled Business Context Assignment

Status: Accepted

Decision:

The main Phase-4 Tier-3 benchmark SHALL use controlled,
predefined experimental business-context assignments.

The assigned context represents an experimental deployment
condition for prioritization research. It MUST NOT be interpreted
as a claim about the actual production/business state of the
upstream GenIaC artifact.

### Context domains

The Phase-4 main benchmark freezes the current scenario-context
domains as:

- `environment`: `dev` or `prod`
- `asset_criticality`: `low` or `high`
- `data_sensitivity`: `low` or `high`

No `unknown`, `medium`, `critical`, `staging`, or other additional
value is introduced in Phase-4 context assignment v1.

The eight allowed controlled profiles are the full factorial of
the three binary context variables:

- `CTX01`: dev / low / low
- `CTX02`: dev / low / high
- `CTX03`: dev / high / low
- `CTX04`: dev / high / high
- `CTX05`: prod / low / low
- `CTX06`: prod / low / high
- `CTX07`: prod / high / low
- `CTX08`: prod / high / high

### One assignment per main-benchmark artifact

Each of the 40 artifacts selected by D-014 MUST receive exactly
one approved context profile in the MAIN Phase-4 benchmark.

A selected artifact MUST NOT be duplicated under multiple context
profiles in the main benchmark.

Therefore the main benchmark remains:

- 40 selected technical artifacts;
- 40 final contextual scenarios after assignment;
- 300 frozen findings.

Controlled A/B or multi-context variants of the same technical
artifact are reserved for a separately identified secondary
contrastive-context experiment unless a later explicit research
decision changes that scope.

### Assignment independence

Context assignment MUST be performed before human annotation,
baseline evaluation, or ML experiments.

Assignment MUST NOT depend on:

- scanner severity;
- Checkov rule distribution;
- frozen contextual feature values;
- security-finding count beyond the already frozen D-014 scope;
- resource names;
- filenames;
- generation model or model mode;
- human priority ranks;
- deterministic baseline outputs;
- ML predictions;
- final evaluation results.

Terraform and upstream generation metadata may be used only for
identity/provenance validation, not to infer business context.

### Deterministic balanced allocation

The official Phase-4 context-assignment builder MUST use a
versioned deterministic allocation procedure.

For the current 40-artifact Tier-3 scope:

- all eight context profiles MUST be represented;
- each profile MUST be assigned to exactly five artifacts;
- the procedure SHOULD maximize context-profile diversity within
  each family where feasible;
- deterministic tie-breaking MUST use a frozen algorithm/version
  and stable seed or content-derived ordering;
- no security finding, severity, annotation, baseline, or ML value
  may participate in the allocation.

The exact deterministic implementation MUST be documented and
validated before the assignment artifact is frozen.

### Family and leakage boundary

D-014 family semantics remain unchanged.

All artifacts with the same accepted `family_id` remain in the
same family for later experimental splitting regardless of their
assigned context profile.

Context assignment does not create a new family boundary.

### Scenario identity

A selected artifact becomes a final Phase-4 scenario only after
its controlled context assignment has been materialized and
validated.

Final scenario identifiers MUST be opaque, versioned identifiers
such as:

`P4V1-S001` ... `P4V1-S040`

The authoritative mapping MUST preserve at minimum:

- `scenario_id`
- `artifact_id`
- `family_id`
- `source_task_id`
- `context_profile_id`
- `environment`
- `asset_criticality`
- `data_sensitivity`
- assignment protocol/version
- Tier-3 scope manifest provenance.

The upstream task ID, artifact ID, model name, or context values
MUST NOT be silently reused as the final scenario identifier.

Once context assignment v1 is frozen, modifications require an
explicit versioned research decision or replacement artifact;
the assignment MUST NOT be silently edited.

### Annotation ordering

Human annotation MUST NOT begin until:

1. the context-assignment protocol is frozen;
2. the annotation protocol and packet-visibility policy are frozen;
3. the official scenario-context assignment has been built and
   validated.

D-015 freezes the context-assignment semantics only.

It does NOT yet create the 40 assignments, human ranks,
relevance grades, benchmark_v1, experimental splits, baselines,
or ML results.

---

## D-016 — Blind Human Annotation Protocol and Packet Visibility

Status: Accepted

Decision:

The Phase-4 human prioritization ground truth SHALL be produced
through blind, scenario-level human annotation.

The annotation target is relative remediation priority among all
in-scope frozen findings belonging to one approved contextual
scenario.

### Ground-truth unit

For each final Phase-4 scenario:

- all in-scope frozen findings MUST be reviewed together;
- every finding MUST receive exactly one final `human_rank`;
- valid final ranks are the complete integer set `1..N`;
- rank `1` means highest remediation priority;
- final ties are NOT permitted.

The original human ground truth is `human_rank`.

`relevance_grade` MUST NOT be entered by the annotator.

It is derived automatically after annotation using:

- rank 1 -> relevance 3
- rank 2 -> relevance 2
- rank 3 -> relevance 1
- rank 4+ -> relevance 0

### Annotation independence

Human ranking MUST be completed before:

- severity-baseline evaluation;
- deterministic contextual-baseline evaluation;
- ML training;
- ML prediction;
- final NDCG/Spearman/statistical evaluation.

Annotators MUST NOT use or see model/baseline results when
creating ground truth.

### Visible scenario information

The annotation packet SHALL expose the explicit approved
business-context assignment:

- `scenario_id`
- `context_profile_id`
- `environment`
- `asset_criticality`
- `data_sensitivity`

The context values are experimental scenario metadata frozen under
D-015.

### Visible finding information

For every finding in the scenario, the packet MAY expose only
information needed for independent security judgment, including:

- opaque `finding_id`;
- Checkov rule/check identifier;
- human-readable rule/check description where available;
- affected resource type and resource address;
- relevant Terraform source excerpt;
- source line/span references;
- objective source/evidence facts required to understand the
  security issue;
- links/references to additional Terraform evidence within the
  same artifact when necessary.

The annotator MAY inspect additional Terraform source belonging to
the same scenario when the provided excerpt is insufficient.

### Hidden information

The annotation packet MUST NOT expose:

- scanner severity;
- mapped severity class or numeric severity;
- severity-baseline score or rank;
- deterministic contextual-baseline score or rank;
- contextual-baseline formula output;
- Random Forest or any other ML prediction;
- ML score, rank, probability or feature importance;
- NDCG, Spearman or other evaluation results;
- derived `relevance_grade`;
- derived ML training target;
- experimental split/fold assignment;
- generation model name or model mode;
- upstream artifact ordering that could reveal generation source;
- human rankings from another annotator or previous annotation
  pass.

The frozen machine-learning feature vector MUST NOT be presented as
a ready-made scoring table to the annotator.

Objective technical facts may be shown through their underlying
Terraform/evidence representation, but the packet MUST NOT instruct
the annotator to mechanically reproduce feature levels or a
deterministic scoring formula.

### Annotation procedure

For each scenario, the annotator MUST:

1. read the explicit scenario context;
2. inspect ALL findings before assigning final ranks;
3. inspect relevant technical evidence and Terraform when needed;
4. compare findings by relative remediation urgency within the
   same scenario;
5. assign unique ranks `1..N`;
6. record a concise security rationale for every finding;
7. record annotation confidence;
8. submit the complete scenario only after rank completeness and
   uniqueness have been checked.

Ranking MUST be based on security judgment under the explicit
scenario context.

Context differences do NOT require rankings to differ unless the
annotator's security rationale supports a different priority.

### Required annotation record

The Phase-4 annotation artifact MUST preserve at minimum:

- `scenario_id`
- `finding_id`
- `human_rank`
- `rationale`
- `confidence`
- `annotator_id`
- `annotation_timestamp`
- `rubric_version`

Optional QA fields MAY include:

- `primary_driver`
- `secondary_driver`
- `evidence_refs`
- temporary `tie_group`

A temporary tie may be recorded during review, but final submitted
`human_rank` values MUST be unique.

### Confidence

The v1 annotation protocol uses:

- `high`
- `medium`
- `low`

Confidence describes annotator certainty.

It MUST NOT modify the human rank automatically.

### Rationale

Every final rank MUST contain a non-empty rationale explaining why
the finding has that relative remediation priority under the
scenario context.

Rationale is retained for QA and research audit.

Rationale MUST NOT be converted automatically into the target
label or a hidden deterministic score.

### Packet ordering

Findings MUST NOT be presented in:

- severity order;
- baseline-score order;
- model-score order;
- previous-human-rank order.

The packet builder MUST use a deterministic presentation order
that is independent of priority signals.

The presentation-order algorithm/version MUST be recorded.

### Historical annotation artifacts

Historical CTX annotations and earlier incomplete annotation
templates MUST NOT supply ranks to the main Feature Spec v1.0
benchmark.

They may be used only for separate methodological calibration or
secondary analysis when explicitly identified as such.

### Freeze boundary

D-016 freezes:

- annotation unit;
- rank semantics;
- blind-annotation rule;
- packet visibility policy;
- minimum annotation fields;
- rationale requirement;
- confidence domain;
- rank-to-relevance derivation rule.

D-016 does NOT yet create:

- the 40 scenario-context assignments;
- final annotation packets;
- human ranks;
- relevance records;
- benchmark_v1;
- dataset splits;
- baseline outputs;
- ML outputs.

Human annotation MUST NOT start until the official D-015 context
assignment has been materialized and the annotation packet has
passed protocol validation.


---

## D-017 — AI-Assisted Human-Adjudicated Ground-Truth Provenance

Status: Accepted

Decision date: 2026-10-05

Decision:

The Phase-4 main ground truth SHALL be described as
AI-assisted, researcher-adjudicated remediation-priority ground
truth.

The final authoritative label remains `human_rank` in the approved
Phase-4 annotation artifact.

The labels MUST NOT be described as independently produced by a
human security expert without AI assistance.

### Researcher responsibility

AI systems were used as reasoning and review assistants.

They were not autonomous ground-truth authorities.

The researcher retained final responsibility for:

- accepting or rejecting proposed rankings;
- resolving disagreements;
- approving final scenario-level ordering;
- reviewing rationale consistency;
- freezing the final annotation artifact.

AI-generated recommendations did not become ground truth merely by
being generated.

Only researcher-approved values written to the authoritative
annotation artifact became Phase-4 ground truth.

### Initial blind annotation assistance

During initial scenario ranking, the ranking assistant was provided
the D-016 blind annotation packet containing approved scenario
context and technical/Terraform evidence.

The initial ranking process did not intentionally expose:

- scanner severity;
- mapped severity;
- severity-baseline output;
- deterministic contextual-baseline output;
- frozen ML-ready scoring vectors as ranking hints;
- relevance labels or ML targets;
- ML predictions;
- split/fold assignments;
- NDCG, Spearman or other final evaluation results.

Therefore the initial ranking stage preserves the principal
anti-leakage boundary established by D-016.

### Post-annotation cross-review and adjudication

After the first complete ranking pass, selected difficult scenarios
were subjected to explicit post-annotation cross-review.

The adjudication set consisted of:

- `P4V1-S002`
- `P4V1-S009`
- `P4V1-S014`
- `P4V1-S019`
- `P4V1-S032`
- `P4V1-S038`

During this adjudication stage, the existing ranking and rationale
could be inspected because those values were the direct subject of
the consistency review.

This stage MUST NOT be represented as an independent blind
annotation pass.

It is a post-annotation QA/adjudication process.

Multiple AI assistants were used to provide alternative security
reasoning and cross-review opinions. The researcher compared those
opinions and approved the final adjudicated ordering.

### Adjudication provenance

Before adjudication v2, the prior annotation state was preserved as:

`results/main_annotation/annotation_v1.before_adjudication_v2_20261005_223816.csv`

The v2 adjudication changed 99 `human_rank` cells across the six
reviewed scenarios.

A subsequent rationale-consistency audit identified three
rank/rationale wording conflicts and corrected only the rationale
text for:

- `P4V1-S002`, finding display order 21;
- `P4V1-S014`, finding display order 9;
- `P4V1-S019`, finding display order 3.

That rationale patch changed zero `human_rank` values.

The completed annotation validator passed after adjudication and
rationale consistency correction with:

- 300 rows;
- 300 unique findings;
- 40 scenarios;
- 1500 populated human annotation fields;
- 0 validation errors.

### Leakage boundary during adjudication

Post-annotation adjudication MAY inspect existing human ranks and
rationales because they are the object being reviewed.

However adjudication MUST remain independent of downstream
experimental results.

The following information MUST NOT influence adjudication:

- scanner severity or mapped severity;
- severity-baseline ranking;
- deterministic contextual-baseline ranking;
- ML predictions or scores;
- relevance labels generated from rank;
- train/validation/test or fold assignment;
- NDCG, Spearman or other evaluation metrics.

No final baseline or ML evaluation SHALL be run and then used to
retroactively change the ground-truth ranking.

### Terminology for thesis/reporting

The preferred description is:

"AI-assisted, researcher-adjudicated ground truth."

Acceptable expanded wording is:

"The Phase-4 remediation-priority ground truth was produced through
AI-assisted human adjudication. AI assistants supported security
reasoning and cross-review, while the researcher retained final
responsibility for accepting and freezing the scenario-level
ranking decisions."

The methodology MUST NOT claim that the labels were produced by an
independent human security expert if no such expert annotation was
performed.

### Relationship to D-016

D-017 does not replace the D-016 blind packet contract.

D-016 remains authoritative for the information available during
the initial ranking stage.

D-017 records the actual provenance of AI assistance and the later
post-annotation adjudication process.

The post-annotation review is treated as QA/adjudication rather than
as a second independent blind annotator.

### Freeze boundary

At this checkpoint:

- all 40 scenarios have complete ranks;
- all 300 findings have annotation records;
- the six difficult scenarios have undergone adjudication v2;
- rationale consistency corrections have been applied;
- completed-state validation passes.

The annotation SHALL NOT yet be considered final benchmark ground
truth until the final global QA checkpoint is completed.

Relevance generation, benchmark freeze, baseline evaluation and ML
experiments remain downstream tasks.

## D-018 — Final Annotation QA Acceptance and Ground-Truth Freeze

Status: Accepted

Decision date: 2026-10-05

Decision:

The Phase-4 annotation artifact is accepted after final global QA
and is frozen as the authoritative researcher-adjudicated ranking
ground truth.

Authoritative artifact:

`results/main_annotation/annotation_v1.csv`

Frozen SHA-256:

`ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d`

The corresponding D-016 blind annotation packet is:

`results/main_annotation/annotation_packet_v1.csv`

Packet SHA-256:

`3894be3e5817cef31da5cb7034048f9070dd4cd7c093b4249c8afcf6359d77b8`

### Frozen population

The accepted artifact contains:

- 300 annotation rows;
- 300 unique findings;
- 40 contextual scenarios;
- complete unique `human_rank = 1..N` within every scenario;
- complete rationale;
- complete confidence;
- valid annotator provenance;
- valid rubric version;
- zero completed-state validation errors.

### Final global QA

Final QA included:

- structural validation;
- rank-sensitive rationale consistency review;
- top-priority confidence inspection;
- same-resource rank-separation inspection;
- same-check rank-spread inspection;
- duplicated-rationale inspection;
- explicit rank-3/rank-4 cutoff review.

The rank-3/rank-4 audit flagged 13 scenarios for manual inspection.

Four were retained because the rank boundary represented a meaningful
security distinction:

- P4V1-S002
- P4V1-S015
- P4V1-S035
- P4V1-S038

Nine were retained as weak or required unique-rank tie-break cases:

- P4V1-S009
- P4V1-S011
- P4V1-S019
- P4V1-S025
- P4V1-S028
- P4V1-S030
- P4V1-S031
- P4V1-S032
- P4V1-S039

No ranking defect requiring another `human_rank` change was identified.

### Relevance-cutoff limitation

The frozen NDCG relevance mapping remains:

- rank 1 -> 3;
- rank 2 -> 2;
- rank 3 -> 1;
- rank 4+ -> 0.

Some substantively similar findings therefore fall on opposite sides
of the rank-3/rank-4 relevance cutoff because the annotation protocol
requires a unique total ordering.

This is recorded as a methodological limitation.

It SHALL NOT be corrected by post-hoc modification of the relevance
mapping after annotation inspection.

### Freeze rule

After D-018, `annotation_v1.csv` SHALL NOT be modified silently.

Any future correction to the frozen annotation requires:

1. an explicit versioned re-opening decision;
2. documentation of the reason;
3. preservation of the D-018 artifact/checksum;
4. a new annotation version and checksum;
5. re-validation of all downstream derived artifacts.

Derived relevance and deterministic ML targets may be generated only
from the frozen human ranking after this checkpoint.

D-018 does not authorize baseline or ML evaluation by itself.

Freeze metadata is recorded in:

`results/main_annotation/phase4_annotation_freeze_v1.json`

Checksum record:

`results/main_annotation/phase4_annotation_freeze_v1.sha256`

## D-019 — Deterministic Derived Targets from Frozen Human Rank

Status: Accepted

Decision date: 2026-10-05

Decision:

The D-018 frozen `human_rank` SHALL remain the authoritative
researcher-adjudicated ground-truth ordering.

Two downstream values are deterministically derived from it.

### NDCG relevance

The previously frozen mapping remains:

- rank 1 -> 3;
- rank 2 -> 2;
- rank 3 -> 1;
- rank 4+ -> 0.

The resulting field is named:

`relevance_grade`

Its role is evaluation utility for ranking metrics such as NDCG.

### Continuous ML target

The Random Forest regression target is:

`priority_target_norm = (N - human_rank) / (N - 1)`

for a scenario containing `N > 1` findings.

For the defensive `N = 1` case, the target is defined as `1.0`.

This transformation maps:

- the highest-priority finding to 1.0;
- the lowest-priority finding to 0.0;
- intermediate unique ranks to distinct intermediate values.

Therefore the complete human ordering is retained instead of
collapsing every rank 4+ to the same regression target.

### Separation of roles

The study SHALL distinguish:

- `human_rank`: authoritative annotation;
- `relevance_grade`: NDCG evaluation relevance;
- `priority_target_norm`: continuous regression target.

`relevance_grade` SHALL NOT be used as the Random Forest regression
target.

### Provenance

Source annotation freeze:

`phase4-annotation-freeze-v1`

Source annotation SHA-256:

`ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d`

Derived artifact:

`results/main_annotation/phase4_derived_targets_v1.csv`

Derived artifact SHA-256:

`74204c64b2cf4fbda2c130d6afa5ae76248cc6740b075c1ba51f658374c9fbde`

Target specification:

`docs/phase4_target_derivation_v1.md`

Specification SHA-256:

`90b78fb357e20b136f5722843e32692d6dfd9f4903e564a9db4258fa42aa3005`

The derivation uses no baseline result, model prediction, data split
assignment or final evaluation metric.

No value in the frozen `annotation_v1.csv` is modified by D-019.


## D-020 — Phase-4 Prioritization Benchmark Assembly and Freeze

Status: Accepted

Decision date: 2026-10-05

Decision:

The Phase-4 research benchmark is assembled from frozen
ground truth, pre-annotation contextual features, scenario
context and canonical research-scope finding metadata.

Frozen benchmark:

`results/main_benchmark/benchmark_v1.csv`

Benchmark SHA-256:

`17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`

Population:

- 300 findings;
- 40 contextual scenarios;
- 10 families;
- 300 unique finding IDs.

### Join contract

The benchmark uses:

- `finding_id` for frozen-target -> finding-feature joins;
- `scenario_id` for Phase-4 target -> scenario-context joins;
- `finding_id` for target -> research-scope metadata joins;
- `family_id` as the grouping key for later leakage-safe
  evaluation.

The `scenario_id` field in the pre-annotation finding-feature
artifact is not interpreted as the Phase-4 contextual scenario
identifier.

It is preserved in benchmark v1 as:

`source_scenario_id`

The authoritative Phase-4 scenario identifier originates from
the D-019 target/context artifacts.

### Canonical finding metadata

`dataset/main/research_scope/research_scope_findings.csv`

is used as the canonical finding-metadata source for benchmark
assembly.

Raw `scanner_severity` is preserved as:

`scanner_severity_raw`

for future severity-baseline construction only.

It is not part of the core Random Forest feature set.

### Core ML candidate feature set

The benchmark freezes the following raw candidate features
before preprocessing:

- environment;
- asset_criticality;
- data_sensitivity;
- internet_exposure;
- reachability;
- privilege_impact;
- resource_role;
- public_access;
- wildcard_action;
- wildcard_resource;
- encryption_missing;
- logging_missing.

`check_id` remains traceability/analysis metadata and is not a
core ML feature because of identifier-memorization risk.

Human labels and derived targets are never model input
features.

### Leakage readiness

Every benchmark row has a non-empty `family_id`.

The benchmark contains 10 unique families.

D-020 does not create train/test partitions or CV folds.

Any subsequent split MUST keep each family entirely within one
evaluation partition/fold assignment.

### Experiment boundary

D-020 performs no:

- severity-baseline evaluation;
- deterministic contextual-baseline evaluation;
- model training;
- model prediction;
- final metric evaluation.

The next methodology checkpoint is to freeze the family-based
validation/split strategy before any experiment is run.

Frozen-source and join metadata are recorded in:

`results/main_benchmark/benchmark_v1.json`


## D-021 — Family-Based Validation and Split Strategy Freeze

Status: Accepted

Decision date: 2026-10-05

Decision:

The primary Phase-4 evaluation protocol SHALL use five-fold
GroupKFold with `family_id` as the grouping key.

The source benchmark is:

`results/main_benchmark/benchmark_v1.csv`

Benchmark SHA-256:

`17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`

The benchmark contains 10 independent families.

No permanent final holdout is created because reserving approximately
20 percent of the families would leave only about two families in a
fixed test set and would make evaluation highly dependent on that
small selection.

### Leakage boundary

A `family_id` SHALL NOT appear in both training and test partitions
of the same fold.

All contextual scenarios and findings belonging to the same family
remain together.

Finding-level random splitting is prohibited.

### Primary evaluation semantics

Five outer folds are used.

Across the complete evaluation:

- every family appears as test data exactly once;
- every benchmark finding therefore receives exactly one out-of-fold
  evaluation assignment;
- all prioritization methods use the same test-fold scenarios.

Random Forest training may use only the families outside the current
test fold.

The outer test fold SHALL NOT be used for feature selection,
hyperparameter selection, baseline-weight tuning, rubric changes or
other methodology decisions.

### Assignment independence

The frozen fold assignment was generated without using:

- `human_rank`;
- `relevance_grade`;
- `priority_target_norm`;
- baseline scores;
- ML predictions;
- final evaluation metrics.

GroupKFold was executed without shuffling.

A random seed is therefore not applicable to this split version.

### Frozen artifact

Family/fold manifest:

`results/main_benchmark/family_fold_manifest_v1.csv`

SHA-256:

`b426135b519add4ec80b339cab77ce191c5506d39e7932b043b9dddaf1b9788a`

Split freeze ID:

`phase4-family-groupkfold-v1`

D-021 does not execute any baseline or ML experiment.

## D-022 — Study-Defined Severity-Only Baseline Mapping Freeze

Status: Accepted

Decision date: 2026-10-05

Decision:

The Phase-4 severity-only comparator SHALL use a frozen
study-defined check-semantics severity mapping.

Raw native scanner severity is unavailable for all 300 findings in
the frozen benchmark.

Therefore the severity comparator MUST NOT be represented as native
Checkov scanner severity.

The authoritative Phase-4 severity mapping is:

`results/main_benchmark/severity_mapping_v1.csv`

Mapping SHA-256:

`6d765ab79b58c11ea1d65eef85f3429d74fef5f7a2ebcec3ff3fcaca160e4b9f`

Specification:

`docs/phase4_severity_baseline_v1.md`

Specification SHA-256:

`4b3b1b7ab3d60fb3c03d02c5e02f6ebe9f5ad52c61872b5596dd5c8bc1565c88`

The mapping covers all 10 Checkov rules in benchmark v1.

Frozen severity assignments:

- CKV2_AWS_11 -> MEDIUM / 2
- CKV2_AWS_6 -> MEDIUM / 2
- CKV_AWS_117 -> MEDIUM / 2
- CKV_AWS_130 -> MEDIUM / 2
- CKV_AWS_145 -> MEDIUM / 2
- CKV_AWS_260 -> HIGH / 3
- CKV_AWS_290 -> HIGH / 3
- CKV_AWS_355 -> HIGH / 3
- CKV_AWS_38 -> HIGH / 3
- CKV_AWS_382 -> MEDIUM / 2

Severity assignment is intrinsic and context-independent.

It does not use human rank, derived targets, context values,
family/fold assignment, baseline results, machine-learning predictions
or final evaluation metrics.

The earlier pilot mapping in
`results/main_normalization/main_severity_mapping.csv`
is retained only as historical provenance.

Equal-severity findings receive equal baseline scores.

No contextual or ground-truth tie-break is permitted.

D-022 freezes only the severity mapping and tie policy.

No severity baseline evaluation, contextual baseline evaluation or
machine-learning experiment is executed by this decision.

## D-023 — Severity Baseline Evaluation Protocol Freeze

Status: Accepted

Decision date: 2026-10-05

Decision:

The evaluation protocol for the D-022 study-defined severity-only
baseline is frozen before observing real baseline performance.

Primary metric:

`NDCG@3`

Secondary metrics:

- `NDCG@5`
- Spearman priority correlation

NDCG ground truth is the frozen D-019 `relevance_grade`.

Spearman compares severity score ordering with the canonical
`human_rank` priority ordering.

Severity ties remain genuine ties.

No finding identifier, row order, context, human label, derived target
or model output may be used to break severity ties.

NDCG uses expected DCG across all permutations within equal-score
groups.

NDCG@3 eligibility is `scenario_size >= 3`.

NDCG@5 eligibility is `scenario_size >= 5`.

Scenario-level metrics are aggregated using an unweighted macro mean
over eligible scenarios.

Outer-fold means are diagnostic and SHALL NOT be averaged without
scenario weighting to obtain the overall result.

If a scenario has constant predicted severity score, Spearman is
undefined/NA and SHALL NOT be imputed to zero.

Frozen specification:

`docs/phase4_severity_evaluation_v1.md`

Specification SHA-256:

`8c84e6cd0aab705deffb585221627e9a71623a8151f57486d063e73e40e6926a`

Frozen evaluator:

`scripts/evaluate_severity_baseline_v1.py`

Evaluator SHA-256:

`27577a413833c679f92c8592bc28b75c9debedd90d939150aac540d0822a5b9f`

D-023 freezes protocol and implementation only.

No real severity-baseline evaluation, contextual-baseline evaluation
or machine-learning experiment is executed by D-023.

## D-024 — First Real Severity-Only Baseline Result Acceptance

Status: Accepted

Acceptance date: 2026-10-06

Researcher review: the first real execution of the frozen D-023 evaluator
and its post-run QA result are approved for acceptance. Execution command:

`python -B scripts/evaluate_severity_baseline_v1.py`

Exit code: `0`. This comparator MUST be called the
`study-defined severity-only baseline`: native scanner severity is
unavailable for all 300 benchmark findings.

Frozen evaluator SHA-256:
`27577a413833c679f92c8592bc28b75c9debedd90d939150aac540d0822a5b9f`.
Frozen severity mapping SHA-256:
`6d765ab79b58c11ea1d65eef85f3429d74fef5f7a2ebcec3ff3fcaca160e4b9f`.
Frozen benchmark SHA-256:
`17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`.

Result artifacts and SHA-256:

- `results/main_baselines/severity_baseline_v1_scores.csv`:
  `46accf0cba87af9b352c00d03581ba38659ddb2c6b27128b18523e91432cb2f1`
- `results/main_baselines/severity_baseline_v1_scenario_metrics.csv`:
  `939f9bf79741ea4b65ff954e2ea925c7ad2a76a62df52f84591c6208b33d5db7`
- `results/main_baselines/severity_baseline_v1_summary.json`:
  `bfe825b903cb0531679f04735f3abd98a4fc548b865f508b52213f80d4139586`
- `results/main_baselines/severity_baseline_v1.sha256`:
  `45e031adb8e707121b3a04ff4538c2a061bdea473ac6de3dd2805b632aadd955`

Accepted overall scenario-macro metrics:

- NDCG@3: `0.6868145556231458`; coverage `40/40` scenarios.
- NDCG@5: `0.7119061638257226`; coverage `20/40` scenarios.
- Spearman priority correlation: `0.5987812719294657` over
  `24/40` defined scenarios; `16/40` undefined.

| Outer fold | Scenarios | NDCG@3 | NDCG@5 | Spearman |
|---|---:|---:|---:|---:|
| 1 | 4 | 0.3275416648158468 | 0.45320274252148685 | 0.6620688883972984 |
| 2 | 4 | 0.49920562398338497 | 0.6115201331635399 | 0.2686161279277494 |
| 3 | 9 | 0.7640015546482486 | 0.8368265114535546 | 0.6486646888495187 |
| 4 | 14 | 0.7130158689868773 | NA | NA |
| 5 | 9 | 0.8119285457864867 | 0.8242892387198927 | 0.6785952932289282 |

Fold means are diagnostic only. Overall metrics are unweighted means
of eligible scenario-level metrics, not unweighted means of folds.

The prediction score is exclusively the frozen `severity_numeric`.
Equal severity retains equal score. No context, human rank, relevance,
normalized target, fold identity, identifier or ML prediction breaks
ties. NDCG uses frozen tie-aware expected DCG. Constant-score Spearman
is undefined/NA rather than zero. The accepted D-018 rank-3/rank-4
relevance-cutoff limitation remains applicable when interpreting NDCG.

The D-018–D-023 frozen sources and four D-024 result artifacts passed
post-run checksum and semantic QA. Severity mapping SHALL NOT be tuned
in response to this observed result. This acceptance does not approve
or execute a contextual baseline or ML experiment.

Immutable acceptance record:
`results/main_baselines/severity_baseline_v1_acceptance.json`,
SHA-256 `1c1571c4f107ed08f01b3417620c2b95f2235d56fedce14ef955fd8a7af0eb00`.
Checksum record:
`results/main_baselines/severity_baseline_v1_acceptance.sha256`.

Next methodology task: define and freeze the deterministic
context-aware baseline independently of the observed D-024 result and
human labels, before executing that baseline. Random Forest work is
not the next task.

## D-025 — Deterministic Context-Aware Baseline Scoring Policy (D-025B)

Status: Accepted / Frozen

The researcher-adjudicated primary deterministic contextual baseline is
specified in `docs/phase4_contextual_baseline_v1.md` and recorded in
`results/main_benchmark/contextual_baseline_policy_v1.json`.
Policy version: `contextual-baseline-v1`. The policy JSON SHA-256 is
`b604f4d7dd2293b99adf4a903aec0f21968b54ded8ac03f074eea8757d137091`.
The specification SHA-256 is
`b78bb2fc8e4f28a3ab51c398c5f2d4b165b41355880b73aa5ce3060c3a0ca050`.

The score uses only frozen D-022 **study-defined severity**,
frozen objective finding-context features, and explicit D-015 business
context. `S = severity_numeric / 4` with LOW=0.25, MEDIUM=0.50,
HIGH=0.75, CRITICAL=1.00. It is not native Checkov severity.

Technical channels are `direct_public` (OR of two positive public
facts), `internet_path` (Internet reachability only when not already
direct-public), `iam_strength` (maximum of ordinal privilege capability
and wildcard Action/Resource flags), and positive encryption/logging
control gaps. `T` is the maximum of direct-public, half-weighted
Internet path, IAM strength, encryption gap, and logging gap.
`resource_role` is excluded: its nominal categories have no frozen
risk ordering.

Business context `E/A/D` encodes prod/high/high as 1 and the
corresponding dev/low/low as 0. It contributes only through the
specified technical × business interactions; `M` is their maximum.
The full channel and interaction expressions in the versioned
specification and JSON are normative. They must not be silently
replaced by an additive sum.

Primary score: `0.45*S + 0.30*T + 0.25*M`.
Pre-frozen, secondary robustness checks only:
`0.50*S + 0.25*T + 0.25*M` and
`0.40*S + 0.30*T + 0.30*M`.
The primary formula stays primary regardless of later results.

`unknown` and `not_applicable` retain distinct semantics. Neither
supplies positive evidence without the required established state;
neither means `no` or safe. No safety bonus or uncertainty penalty is
introduced. Equal complete input vectors have equal raw scores.
Identifier, display-order, label, target, fold, baseline-result, or ML
tie-breaks are prohibited.

The policy and weights were frozen without using human labels,
derived targets, D-024 performance, contextual-baseline performance,
or ML results. The accepted severity-only baseline exists, but its
performance was not used to select this policy. REAL CONTEXTUAL
BASELINE EVALUATION NOT RUN. ML NOT RUN.

## D-026 — Contextual Baseline Evaluation Protocol Freeze

Status: Accepted / Frozen

D-025's deterministic scorer is implemented unchanged in
`scripts/evaluate_contextual_baseline_v1.py`, SHA-256
`504440690ee310db6d3ae5fc8cb686671d1ce24a57d928fc0639263076789d93`.
The complete execution and evaluation contract is
`docs/phase4_contextual_evaluation_v1.md`, SHA-256
`05e8e14eab18c8cc1b9fb36aec41491ae15ec308fe9072255418a5177ea64371`,
and `results/main_benchmark/contextual_evaluation_protocol_v1.json`,
SHA-256
`c95f85896af7123865394dd85ad6c4a9b7d409dd1d4aff3faa5bfd745b162f95`.
Synthetic-only regression tests are
`scripts/test_evaluate_contextual_baseline_v1.py`, SHA-256
`b02fc723a272c0037539963707f16318fe9b4b0e789f9f83e63d1a358064de6d`.

The **primary** contextual score remains exactly
`0.45*S + 0.30*T + 0.25*M`. The D-025 sensitivity A and B formulas
remain secondary robustness checks only and cannot replace the primary
result after performance is observed. Unknown and not-applicable retain
distinct semantics; invalid scoring domains are hard errors. Raw equal
scores remain tied without identifier, order, fold, label, target,
severity-result or ML tie-breaking.

D-023's frozen metric functions are reused unchanged. NDCG@3 is
primary; NDCG@5 and Spearman priority correlation are secondary.
NDCG uses expected DCG over complete equal-score groups, including
groups crossing the cutoff. Eligibility is scenario size >=3 and >=5,
respectively. Spearman compares scores with `-human_rank`, uses
average ranks for ties and remains NA for constant predictions.
Overall metrics are unweighted means of eligible/defined scenario
metrics; D-021 fold means are diagnostic only. Folds do not influence
scores. Real execution requires an explicit `--run-real` gate and is
reserved for D-027.

CONTEXTUAL EVALUATION PROTOCOL FROZEN. REAL CONTEXTUAL BASELINE NOT
RUN. ML NOT RUN. The D-024 severity-only baseline exists and is
accepted; its performance did not set D-026.

## D-027 — Contextual Baseline Execution and Result Acceptance

Status: Accepted

The researcher reviewed and accepted the first real execution of the
frozen D-026 contextual evaluator. The command
`.venv/bin/python -B scripts/evaluate_contextual_baseline_v1.py --run-real`
was executed exactly once and exited `0`; independent post-run QA passed.
D-025 policy and D-026 protocol remained frozen. The authoritative
primary score is still `0.45*S + 0.30*T + 0.25*M`; `sensitivity_a` and
`sensitivity_b` remain secondary robustness diagnostics only.

Accepted primary scenario-macro metrics: NDCG@3
`0.5674927576748485` (40/40 scenarios), NDCG@5
`0.6276728003899732` (20/40 eligible scenarios), and Spearman
priority correlation `-0.21578478505322668` (40/40 defined).
The pre-frozen sensitivity diagnostics are: A, NDCG@3
`0.5674927576748485`, NDCG@5 `0.6276728003899732`, Spearman
`-0.2154375828835223`; B, NDCG@3 `0.553656477879727`, NDCG@5
`0.6062626324300642`, Spearman `-0.22475413829816399`.
No variant is selected on observed performance.

Result artifacts and SHA-256:

- `results/main_baselines/contextual_baseline_v1_scores.csv`:
  `e56bbee3d0c62a18948a515289f1b881f1e95d57731a3e916782f8f501dcd37d`.
- `results/main_baselines/contextual_baseline_v1_scenario_metrics.csv`:
  `9b36dee0b36173b85323a2088bc4ae7ec3d238351c5abc1e8629a84668006d5e`.
- `results/main_baselines/contextual_baseline_v1_summary.json`:
  `d2ea2f56179889959d19ad90b242c4013faa728664c4f3c6e2801982ceda98e0`.
- `results/main_baselines/contextual_baseline_v1.sha256`:
  `a4bc408843237e209a88608a8112d4e6e3502a2b3728f58df3ab343f01835992`.

D-026 tie-aware expected-DCG NDCG, unweighted scenario-level macro
aggregation over eligible/defined scenarios, and unchanged raw-score
ties remain authoritative. Fold results are diagnostics only. The
D-018 rank-3/rank-4 relevance-cutoff limitation remains applicable.
Observed results do not authorize post-hoc D-025 formula or weight
changes. Frozen sources and all D-024/D-027 result artifacts retained
their accepted hashes; no evaluator rerun occurred during acceptance.
Immutable acceptance metadata:
`results/main_baselines/contextual_baseline_v1_acceptance.json`,
SHA-256 `c37c6ad6edec02ebaa6ef0d21cb608b119b4d56fdc288cdc05a1ea3a2817ab51`,
with `results/main_baselines/contextual_baseline_v1_acceptance.sha256`.
No ML training or evaluation has occurred.

Next methodology task: D-028, define and freeze the Random Forest
experimental protocol before any ML training or evaluation.

## D-028 — Random Forest Experimental Protocol Freeze (D-028B)

Status: Accepted / Frozen

The researcher adjudicated the **primary** RF configuration as
`rf_severity_context_v1`: twelve frozen D-020 contextual/business
fields plus D-022 study-defined `severity_numeric`. The pre-specified
secondary controlled ablation is `rf_context_only_v1`: the same
twelve fields without severity. The primary choice supports
matched-input methodological comparison; it was not selected using
D-024/D-027 performance. The ablation cannot replace primary after
results are observed.

`resource_role` is included as a nominal one-hot field in both
configurations. `check_id` is excluded from both predictor matrices
and is used only as a lookup key for frozen severity in the primary.
All twelve contextual fields, including `privilege_impact`, use
explicit frozen-schema one-hot category arrays. Literal `unknown`,
`not_applicable`, and `no` remain distinct; unexpected or blank
values are errors. The preprocessor is fit only within the outer
train partition.

The only regression label is D-019 `priority_target_norm`.
The exact D-021 five-fold family GroupKFold manifest supplies outer
test assignments; family overlap is forbidden. Each finding must
receive exactly one out-of-family OOF prediction per configuration.
Human rank/relevance, targets, identifiers, folds, and baseline
results are excluded from predictors. The two RF configurations use
identical fixed hyperparameters and seed:
`RandomForestRegressor(n_estimators=300, criterion="squared_error",
max_depth=6, min_samples_split=10, min_samples_leaf=5,
max_features=1.0, bootstrap=True, random_state=20261006, n_jobs=1)`.
No tuning or post-result configuration selection is authorized.

Raw prediction ties remain tied. D-023/D-026 expected-DCG NDCG@3,
NDCG@5, Spearman against `-human_rank`, scenario-macro aggregation,
and fold-diagnostic-only reporting remain authoritative. The
future evaluator requires `--run-real` and refuses to overwrite any
existing RF result artifact. D-028B conducted only synthetic tests;
no real RF training, OOF prediction, or RF metric was produced.

Frozen artifacts and SHA-256:

- `docs/phase4_random_forest_protocol_v1.md`:
  `cfb5c2ef1aba6704d432be21b8b95632168cd26f7dd7536ca5c36b614512f1bb`.
- `scripts/evaluate_random_forest_v1.py`:
  `d5b3aec5bab0e4dd8a3470f9e24e996b7f055d2f2b6928483ba8ecfc0d9588c4`.
- `scripts/test_evaluate_random_forest_v1.py`:
  `5ca3cbd2e55bdc9cec91a910eec8e4c87ec753f3a97713a978d81d30f5f04bf4`.
- `results/main_benchmark/random_forest_protocol_v1.json`:
  `b2c040ed47c61b5edf75cddb65abbbfb2ab718094dfb9dbc21a9f162093c0707`.
- Checksum record:
  `results/main_benchmark/random_forest_protocol_v1.sha256`.

Ground Truth/Benchmark construction (Phase 4) and deterministic
baseline execution (Phase 5) are complete. Phase 6 has begun only
at protocol-freeze level. The next task is an independent read-only
pre-run audit, not immediate real RF execution.

## D-030 — Random Forest OOF Result Acceptance and Freeze

Status: Accepted

The researcher reviewed the D-029 first real execution of the frozen
D-028 evaluator and accepted its execution integrity and post-run QA.
`.venv/bin/python -B scripts/evaluate_random_forest_v1.py --run-real`
was invoked exactly once and exited `0`. Its OOF result artifacts are
accepted and frozen; D-030 did not rerun either RF configuration or
either accepted baseline.

The pre-specified **primary** remains `rf_severity_context_v1`.
The pre-specified **secondary controlled ablation** remains
`rf_context_only_v1`. The ablation had numerically higher aggregate
metrics in D-029, but this does not promote it to primary or authorize
changing features, severity inclusion, target, folds, parameters, seed,
or the research hypothesis. No post-hoc model selection occurred.

Accepted unweighted scenario-macro metrics:

| Configuration | NDCG@3 (coverage) | NDCG@5 (coverage) | Spearman (defined coverage) |
|---|---:|---:|---:|
| Primary `rf_severity_context_v1` | `0.726061026196233` (40/40) | `0.6737746053377667` (20/40) | `0.5479347835356129` (40/40) |
| Ablation `rf_context_only_v1` | `0.7568859420745636` (40/40) | `0.7052402127279682` (20/40) | `0.5811435909397475` (40/40) |

Frozen result artifacts and SHA-256:

- `results/main_ml/random_forest_v1_oof_scores.csv`:
  `cf858d6c44a391805da7fbbd47f8ab1fb37c0d64daa9cf7c3bdf5608db69226c`.
- `results/main_ml/random_forest_v1_scenario_metrics.csv`:
  `38c1b9a6596c5f58cae7444356190a88f2a085a1d4fd0abc7b4be2f3d0b8ff24`.
- `results/main_ml/random_forest_v1_summary.json`:
  `622a6cc3ea025960a7edd70c6f236b43d21c3b43a0142b335fd9ae8414e44e6c`.
- `results/main_ml/random_forest_v1.sha256`:
  `463c06e55b6487e3eec949c90f3ca70d422c18a95714b7182f71c42bfdeb02dd`.

QA accepted: 300 OOF finding rows and 300 unique findings, 40
scenarios, 10 families, five frozen outer folds, one OOF prediction
per finding/configuration, no family leakage, finite scores, and 80
scenario-metric rows. Independent recomputation found zero
scenario-metric, overall-summary, fold-diagnostic, or row-order
invariance mismatches. Fold means are diagnostics only; overall
metrics remain unweighted scenario-level macro means.

The exact approved fold diagnostics for both configurations are
recorded in `results/main_ml/random_forest_v1_acceptance.json`.
The approved D-029 report expresses primary Spearman as
`0.5479347835356129`; the frozen summary JSON serializes it as
`0.547934783535613`, a final-decimal difference of `1e-16`.
Both refer to the same accepted result. Neither artifact nor metric
semantics was changed.

Acceptance metadata:
`results/main_ml/random_forest_v1_acceptance.json`, SHA-256
`00b8fafba330d67105302fd6c19fe0585e980bd7a32289b6cb571d6dfa8b73da`,
with `results/main_ml/random_forest_v1_acceptance.sha256`.

D-030 freezes RF results but does **not** establish statistical
significance, paired scenario improvement, family-level stability,
effect sizes, win/tie/loss counts, robustness of method ordering, or
a final RF-versus-baseline conclusion. Formal comparison belongs to
D-031. No result-driven revision of the frozen D-028 protocol is
authorized.

## D-031 — Formal Cross-Method Comparison Protocol Freeze

Status: Accepted/Frozen at protocol level. **Real D-031 analysis has not run.**

The four accepted method identities remain `severity_only` (D-024),
`contextual_rule` using only D-027 `primary`, `rf_primary` using
`rf_severity_context_v1`, and `rf_context_only` using the D-030 controlled
ablation. D-027 sensitivity variants are not competing methods.

The core NDCG@3 inferential family is exactly: `CORE-01` contextual
rule versus severity-only (RQ2), `CORE-02` RF primary versus contextual
rule (RQ3), and `CORE-03` RF primary versus severity-only (end-to-end).
No single one is promoted after result visibility. The 12 secondary
exploratory tests comprise NDCG@5 and Spearman for those three pairs,
plus NDCG@3/NDCG@5/Spearman for context-only RF versus severity-only
and RF primary versus context-only RF. Each family has its own frozen
Holm correction, across exactly 3 or exactly 12 raw two-sided p-values;
the alpha reference is 0.05.

All tests use accepted machine-readable scenario-metric CSV values and
pairwise-defined scenarios. The paired effect is `value_A - value_B`,
averaged across eligible scenarios with equal scenario weight. Exact
family-cluster label-swap enumeration applies one common sign per family,
uses the two-sided absolute statistic and `1e-12` numerical comparison
tolerance. It is exact conditional on family-level exchangeability/sign
symmetry, not a design-based randomization test. Win/tie/loss uses its
own `1e-12` descriptive tolerance. Descriptive 95% percentile cluster
bootstrap uses NumPy `default_rng(20261007)`, 10,000 replicates, and
whole-family resampling; it is not the primary test. NDCG@3 expects
40 scenarios/10 families; NDCG@5 expects 20/7; Spearman pairs with
severity expect 24/7 and the two non-severity pairs expect 40/10.
Missing metrics are never imputed or converted to zero.

Aggregate D-024/D-027/D-029 results were visible before these formal
statistical mechanics were frozen. The correct provenance wording is
**pre-specified experimental components with post-result family-aware
formal paired analysis**. An adjusted value below 0.05 may be described
only as family-aware statistical evidence under the frozen assumptions,
not universal superiority. Frozen model/baseline identities, metrics,
scenario inclusion, family units, and test/CI settings may not be
revised based on real D-031 results. Interpretation remains bounded by
the controlled business context, AI-assisted adjudicated ground truth,
D-018 relevance cutoff, and small number of source families.

Specification: `docs/phase4_cross_method_comparison_v1.md`.
Evaluator: `scripts/compare_phase4_methods_v1.py`, with explicit
`--run-real` guard and exclusive output creation. Synthetic tests:
`scripts/test_compare_phase4_methods_v1.py`. Frozen machine-readable
protocol/checksum: `results/main_benchmark/cross_method_comparison_protocol_v1.json`
and `.sha256`. SHA-256 respectively: specification
`b84d62a287e69f88ad77a7a0af172de129b2f0bf02d2ad7ea9e6986de04630e1`,
evaluator `965f31c82bb5c48f7d1c03a7703804b10ba58db010ad2d6e502e1e8dc7e292fa`,
synthetic tests `aaf2b4a877e9e0eeb22ad881173ba9de79a4751beb592b6c4d2bb26727a77e3d`,
protocol JSON `829233035788e157008d40606de6a27bfa5902c2e8356bfe8151407d8a7af69f`,
checksum record `355ffa3fc9e288099e3f141cae51769d5800ec83afe898d27b8f081c0093c106`.

Next task: independent read-only pre-run audit of the D-031 specification,
evaluator, synthetic tests, source hashes, statistical assumptions and
guards. Real comparison is separately authorized only after that audit.

## D-033 — Cross-Method Statistical Result Acceptance and Interpretation Freeze

Status: Accepted. Researcher review accepted the D-032 first real formal
cross-method analysis and its post-run QA. D-033 records the result; it did
not rerun D-032, either baseline, or RF. The D-031 protocol, method
identities, and accepted sources remain frozen.

The three core NDCG@3 results (A minus B; 40 scenarios and 10 families
each) are:

| Comparison | Delta_macro | Median delta | W/T/L | Raw p | Holm p | Descriptive bootstrap 95% CI |
| --- | ---: | ---: | --- | ---: | ---: | --- |
| CORE-01 `contextual_rule - severity_only` | -0.11932179794829716 | -0.12336701020408725 | 3/3/34 | 0.05859375 | 0.17578125 | [-0.1889942123978279, -0.028897443673540697] |
| CORE-02 `rf_primary - contextual_rule` | 0.15856826852138456 | 0.13308080968324965 | 25/2/13 | 0.123046875 | 0.24609375 | [-0.00578402697335172, 0.2854041601046839] |
| CORE-03 `rf_primary - severity_only` | 0.03924647057308738 | 0.02500672761833378 | 23/0/17 | 0.57421875 | 0.57421875 | [-0.05061273650931616, 0.12278387438588437] |

RQ2: the hypothesis that the frozen deterministic context-aware rule
improves NDCG@3 over the study-defined severity-only baseline is **not
supported**. Its observed effect is negative; Holm-adjusted p is
`0.17578125`. This neither establishes universal severity superiority
nor proves equality. RQ3: RF primary has a higher observed scenario-macro
NDCG@3 than the deterministic contextual rule, but the family-aware
analysis does not establish a statistically supported improvement
(`0.24609375` Holm p): **descriptive improvement; inferential result
inconclusive**. End-to-end RF primary versus severity-only has a positive
observed effect but no statistically supported improvement (`0.57421875`
Holm p); no equivalence or universal ranking claim follows.

All 12 secondary tests remain **exploratory**; none has Holm-adjusted
p below `0.05`. In particular, CORE-01 Spearman raw/Holm p is
`0.03125`/`0.34375`, CORE-02 Spearman `0.04296875`/`0.4296875`,
and CORE-03 NDCG@5 `0.015625`/`0.1875`. The controlled RF ablation
`rf_context_only - severity_only` has NDCG@3 Delta `0.07007138645141792`
and secondary Holm p `1.0`; `rf_primary - rf_context_only` has Delta
`-0.030824915878330528` and secondary Holm p `1.0`. The context-only
configuration has a numerically higher aggregate NDCG@3 than RF primary,
but these exploratory results do not establish that removing the
study-defined severity channel improves performance. The frozen primary
RF identity remains unchanged.

The bootstrap intervals describe uncertainty and are not
multiplicity-adjusted decision rules. CORE-01's interval excluding zero
does not override its family-aware Holm-adjusted permutation result.
Interpretation remains **pre-specified experimental components with
post-result family-aware formal paired analysis**: aggregate D-024,
D-027 and D-029 results were visible before formal D-031 test mechanics
were frozen. The family label-swap test assumes exchangeability/sign
symmetry; it is not a randomized-experiment test. Ten source families,
unequal family sizes, seven-family NDCG@5 and severity Spearman subsets,
repeated Checkov semantics, controlled business context, AI-assisted
researcher-adjudicated ground truth, the D-018 rank-3/rank-4 relevance
cutoff, and study-defined rather than native Checkov severity limit claims.
Family-safe evaluation does not establish unseen-rule generalization.

This result does not support the claim that simply adding deployment
context improves prioritization. The deterministic contextual rule has
lower observed NDCG@3 than severity-only, while RF recovers much of that
loss and has higher observed NDCG@3 than the deterministic rule. None of
the three core comparisons supplies sufficient Holm-adjusted evidence
at `alpha=0.05`; contextual value depends on representation and
combination of signals, without a causal superiority claim. The thesis
is not considered failed because RF did not significantly exceed
severity-only. Its contribution includes the context-aware formulation,
frozen feature representation, adjudicated ranking ground truth,
family-safe evaluation, frozen baselines and RF pipeline, and empirical
and uncertainty evidence. No redesign or new confirmatory comparison
is authorized from these observed results.

D-032 frozen artifacts and SHA-256:

- `results/main_analysis/cross_method_comparison_v1_paired.csv`:
  `98dd0fb2d280e40349f3f7876f88fd26abb726ab1e39c99dbf3b147b490c54f8`.
- `results/main_analysis/cross_method_comparison_v1_family.csv`:
  `6e55e5c275a8cf14ec6290ef076e4a4c9e474a659af96afdf52465e95b12c9bd`.
- `results/main_analysis/cross_method_comparison_v1_summary.json`:
  `5f29744bb5cca6b9dc998650deb061ae5757affedb1d9bf2ec9177f10022178f`.
- `results/main_analysis/cross_method_comparison_v1.sha256`:
  `1823d7f8da56dab0601db8da9ef18699b65d37ae10375207f967a1aa7c1c332f`.

Acceptance metadata:
`results/main_analysis/cross_method_comparison_v1_acceptance.json`,
with `results/main_analysis/cross_method_comparison_v1_acceptance.sha256`.
Phase 6 empirical evaluation is complete. Next work is Phase 7
robustness, error analysis, and thesis interpretation within the frozen
methodology; no method rerun or post-hoc redesign is authorized.

## D-034 — Phase-7 Descriptive Error/Robustness Protocol Freeze

Status: Accepted/Frozen at protocol level. Phase 6, including D-033,
remains completed and frozen. **Real Phase-7 analysis has not run.**
Phase 7 may explain patterns in accepted results, not redesign methods
to improve them. No new confirmatory hypothesis, p-value, inferential
confidence interval, model selection, baseline/RF rerun, label edit,
or method redesign is authorized.

The frozen method identities are M1 `severity_only`, M2
`contextual_rule` using only D-027 `primary`, M3 `rf_primary`
(`rf_severity_context_v1`), and M4 `rf_context_only`
(`rf_context_only_v1`) as controlled ablation. Contextual
`sensitivity_a/b` remain secondary robustness diagnostics.
The scenario is the primary diagnostic unit; family is the
dependence/heterogeneity unit; finding is trace/error-localization
only. The 300 findings are not independent experimental units.

Score ties remain genuine ties. For a finding with `G` strictly
higher-scored and `M` equally scored findings including itself,
expected rank is `1+G+(M-1)/2`; rank displacement subtracts
`human_rank`. Expected top-k inclusion for k=1 or 3 is 0 if
`G>=k`, 1 if `G+M<=k`, otherwise `(k-G)/M`. Pairwise relations
are strictly concordant, inverted, or predicted-tied; a tie is
neither half a concordance nor half an inversion. No identifier,
display-order, or row-order tie-break is permitted.

Descriptive scenario-size strata are 3–4, 5–9, and >=10 findings.
Business slices are the three frozen scenario context fields and
eight `context_profile_id` profiles. Numeric scenario-group
performance summaries require >=3 scenarios and >=2 families.
Finding-level technical/rule/resource summaries require >=5
findings, >=3 scenarios and >=2 families. Sparse groups retain
counts and flags, with numeric interpretation absent. `check_id`
use is post-hoc descriptive only and cannot establish unseen-rule
generalization. `resource_role` remains nominal.

The D-025 S/T/M channels and primary contextual score are
reconstructed only for diagnosis, using frozen D-022 mapping,
technical features and D-015 business context. Every one of 300
reconstructed primary scores must match the frozen D-027 score within
absolute 1e-12 before output; zero mismatches are required. All
tied positive maximum contributors to T or M are recorded. No
alternative formula or weight search is permitted.

The D-018 rank-3/rank-4 sensitivity has the 40-scenario main set
and a separate 31-scenario descriptive set excluding exactly the
nine pre-flagged weak/required tie-break scenarios. It cannot replace
the D-033 interpretation. Manual review membership is frozen:
`CASE-A` includes all scenarios at/below the fifth-smallest M3
NDCG@3; `CASE-B` all at/below the fifth-smallest accepted CORE-03
NDCG@3 difference; `CASE-C` all at/above its fifth-largest
difference. Boundary ties remain; overlapping tags remain; only
physical scenario rows are deduplicated. No case can be substituted
after reading evidence.

The deterministic multi-label descriptive taxonomy contains
`exposure_reachability`, `iam_privilege`, `protection_control`,
`business_context_interaction`, `tie_feature_resolution`, and
`unclassified`; it does not assert a unique causal root. Phase-7
v1 excludes RF refitting and feature-importance/SHAP/PDP/ICE or
surrogate models, and excludes MAE/MSE/RMSE/R². It generates no
new inferential tests or CIs.

Specification: `docs/phase7_error_analysis_v1.md`. Future
guarded evaluator: `scripts/analyze_phase7_errors_v1.py`; synthetic
tests: `scripts/test_analyze_phase7_errors_v1.py`; machine-readable
protocol and checksum:
`results/main_benchmark/phase7_error_analysis_protocol_v1.json`
and `.sha256`. Their SHA-256 hashes, in that order, are recorded
in the protocol/checksum and D-034 CURRENT_STATE checkpoint.
The six real `phase7_*_v1` outputs are reserved for D-035; D-034
created none. Next task: independent read-only D-034C pre-run audit.

## D-034D — Phase-7 Finding-Schema Correction and Protocol Re-Freeze

Status: **Accepted/Frozen — corrective pre-execution amendment.**

D-034B froze the descriptive Phase-7 protocol. The independent D-034C
audit blocked D-035 because `resource_role` appeared twice in the
finding CSV header: explicitly and through `TECHNICAL_FIELDS`. No real
Phase-7 result existed. D-034D removes only the redundant explicit
header entry and adds a synthetic regression test for unique headers
across all four CSV outputs. `resource_role` remains a technical field
and appears once in the finding schema. Analytical definitions, source
inputs, method identities, output paths, tie/sparse/case/cutoff rules,
and the real-run/overwrite guards are unchanged.

The corrected active frozen hashes, in specification/evaluator/tests/
protocol JSON/checksum order, are:

- `docs/phase7_error_analysis_v1.md`: `8ae7096a67ff4fc0e7e588563e93eb3d2921a36681ae2e9196f395ef0464c714`;
- `scripts/analyze_phase7_errors_v1.py`: `c4a9dc182417cc7944d3754b1a2140b6607fb468e89d373c9d68498806fbb8a2`;
- `scripts/test_analyze_phase7_errors_v1.py`: `3b6fab2b05b636d6e944b11d1b1758b3bd41119de6bb2174d886dc314cfd9393`;
- `results/main_benchmark/phase7_error_analysis_protocol_v1.json`: `84041f6969d2a5de72dc969088f8550e7ff72f0e43ec2223681f24b6a4566243`;
- `results/main_benchmark/phase7_error_analysis_protocol_v1.sha256`: `d6149d294f38a8ca234beb1f4f6cb31dfc6b6878001c3fb023534447594e120e`.

The D-034B hashes recorded above remain historical/superseded; the
protocol JSON also records them as amendment provenance. All upstream
frozen hashes remain unchanged. Real Phase-7 analysis has **not** run.
D-034C must be repeated against the corrected protocol; D-035 remains
unauthorized until that independent re-audit passes.

## D-036 — Phase-7 Error/Robustness Result Acceptance and Research-Interpretation Freeze

Status: **Accepted.** The researcher reviewed the single D-035 real
execution and its independent post-run QA. D-035 produced 40 scenario,
10 family, 300 finding and 141 case-review rows, covering 12 selected
case scenarios. Frozen D-025 reconstruction checked 300 findings with
zero mismatches; source, fold, context and feature identity QA found
zero mismatches. No Phase-6 method or D-032 analysis was rerun, and no
model was refit or new inferential test calculated.

The accepted D-035 artifacts and SHA-256 are:

- `results/main_analysis/phase7_scenario_diagnostics_v1.csv`: `f5020833d094ea3d7cbb857bc1a36118caa34fd7c155c1309cf59197718ae16d`;
- `results/main_analysis/phase7_family_diagnostics_v1.csv`: `874e4ba488f85585bf57aa1ff16122d6429214ad86b5b07c17098eb6f05101d6`;
- `results/main_analysis/phase7_finding_diagnostics_v1.csv`: `f71919ea7c4e267c67b8748fc3033496ec14eabd8f3923f992eb0fbfe45097ae`;
- `results/main_analysis/phase7_case_review_v1.csv`: `ae667f2eaa0c0de897d0a985cfc5507de8833d965c569bd9f58ac70f3acf1ad8`;
- `results/main_analysis/phase7_error_analysis_v1_summary.json`: `b620448f10c0348e58e0cb7211cd6f4cc6143eb2480aa72f2337503bb972757c`;
- `results/main_analysis/phase7_error_analysis_v1.sha256`: `b3e71edb4ab5d4eb7bc023626be909f1d1537f7ee54097d79038ee6b14dd721f`.

M1 is `severity_only`, M2 is D-027 `contextual_rule/primary`, M3 is
the frozen primary `rf_severity_context_v1`, and M4 is the controlled
ablation `rf_context_only_v1`. Accepted descriptive scenario-macro
NDCG@3 values, in that order, are `0.6868145556231456`,
`0.5674927576748485`, `0.726061026196233` and
`0.7568859420745636`. M4's numerically higher value does not promote
it to primary.

Relative to M1, M2 changed within-scenario order in 39/40 scenarios:
39 `ORDER_CHANGED_HARMFUL`, zero `ORDER_CHANGED_HELPFUL`, and one
`ORDER_IDENTICAL`, under the frozen descriptive definition. The fixed
contextual formula did not translate available contextual signals
into ranking improvements on this benchmark. This does not mean
context is useless, always harmful, or causally responsible for worse
security decisions. D-025 weights remain frozen.

Across 40 scenarios, M1/M2/M3/M4 pairwise
concordant/inversion/predicted-tie totals are respectively
`660/89/1060`, `754/528/527`, `1093/446/270`, and `1099/440/270`.
Tie-aware expected top-1/top-3 recovery is respectively
`0.4800297619047619/0.6853075396825397`,
`0.31666666666666665/0.6224999999999999`,
`0.4875/0.7430555555555556`, and `0.5875/0.7291666666666667`.
RF has finer observed ranking resolution than the two deterministic
baselines. M3 has descriptively higher NDCG@3 than M2, but D-033's
family-aware adjusted inference remains inconclusive; no statistically
significant superiority is claimed.

M3/M4 ordering is identical in 24 scenarios and changes in 16;
zero ties were created or removed, while 56 findings changed expected
rank. M4's higher aggregate NDCG@3 does not establish that the
study-defined severity channel is harmful, and D-033's exploratory
ablation inference does not justify changing M3.

For M3, mean rank displacement (expected predicted rank minus human
rank) is `-2.75` for `direct_public`, `-0.21568627450980393` for
`internet_path`, `1.9428571428571428` for `iam_strength`, `-0.2`
for `encryption_gap`, and `0.11627906976744186` for `logging_gap`.
Notable post-hoc `check_id` patterns are `CKV2_AWS_6=7.5`,
`CKV_AWS_355≈3.157895`, `CKV_AWS_260≈-3.714286`, and
`CKV_AWS_130≈-1.473684`; nominal `resource_role` patterns are
`compute=-0.8`, `identity≈1.942857`, `network≈-0.660633`, and
`primary_data≈3.916667`. Positive displacement denotes placement
below human rank, negative denotes placement above it. These
overlapping, rule/type-proxy groups are post-hoc descriptive patterns,
not independent causal effects or unseen-rule generalization.

The structural `tie_feature_resolution` label occurs in 287/300
findings and all 40 scenarios. It indicates limited resolution in
the frozen representation, not a proven root cause and not permission
to redesign features or rerun models. Descriptive NDCG@3 for
small/medium/large scenario strata is M1
`0.756204/0.748733/0.420463`, M2
`0.585209/0.702153/0.321212`, M3
`0.866919/0.701681/0.410486`, and M4
`0.904434/0.733774/0.422683`. All four are descriptively lower
in the large stratum; no causal or significance claim follows.

The authoritative main set remains all 40 scenarios. Excluding only
the nine D-018 pre-identified weak/forced rank-boundary cases yields
a separate 31-scenario descriptive sensitivity with M1/M2/M3/M4
NDCG@3 `0.7224452576949486`, `0.6042945544354805`,
`0.7919365684020907`, `0.8271793186489637`. Its descriptive
differences M2−M1, M3−M2, M3−M1, M4−M1, M3−M4 are
`-0.11815070325946797`, `0.18764201396661012`,
`0.06949131070714214`, `0.1047340609540152`,
`-0.03524275024687306`: magnitudes change, principal descriptive
directions do not. No new p-value is calculated.

The frozen thesis case set is CASE-A=5, CASE-B=6 (boundary tie),
CASE-C=5, union=12: `P4V1-S001` C, `P4V1-S002` C,
`P4V1-S005` C, `P4V1-S009` A+B, `P4V1-S012` C,
`P4V1-S016` C, `P4V1-S019` A, `P4V1-S030` A+B,
`P4V1-S032` A+B, `P4V1-S035` B, `P4V1-S036` B,
`P4V1-S037` A+B. No case may be replaced after reading evidence.

**D-033 remains authoritative for formal inference:** RQ2's
deterministic-context improvement hypothesis is not supported and
has a negative observed primary effect; RQ3 shows descriptive RF
improvement over M2 but inconclusive adjusted family-aware inference;
the end-to-end M3-vs-M1 difference is descriptively positive without
a statistically supported improvement. D-035 diagnostics explain
these patterns and do not change D-033's conclusions. The defensible
thesis contribution is that simply adding context through an arbitrary
fixed formula does not guarantee improved ranking; representation
and combination matter. This is a valid empirical result, not a
failed experiment or a universal superiority claim.

Acceptance metadata is
`results/main_analysis/phase7_error_analysis_v1_acceptance.json`
(SHA-256 `35bebcf8cd7302a470b26977024f09fb68a2f632ed6e9d5bae39ea7575684ccb`)
with checksum
`results/main_analysis/phase7_error_analysis_v1_acceptance.sha256`
(SHA-256 `68f586a5732820a76e39c2bb0060dd7ad666eb904561f4f51e025faa09bbb41c`).
The active D-034D protocol and all upstream/result hashes remain
unchanged. The evidence supports bounded answers to RQ1 (descriptive
patterns in the evaluated corpus/benchmark), RQ2 and RQ3 (under D-033).
**PHASE 7 EXIT CRITERIA: PASS.** Phase 7 is complete; the next
Project Execution Phase is **PHASE 8 — PROTOTYPE + THESIS + DEFENSE**.

## D-037B — Phase-8 Prototype Architecture and Deployment-Model Policy Freeze

Status: **Accepted / Frozen.** Current Project Execution Phase:
**PHASE 8 — PROTOTYPE + THESIS + DEFENSE**. D-037A was read-only and
found the transition ready; no real deployment model has been trained.

The active operational policy is `phase8-prototype-policy-v1` in
`docs/phase8_prototype_architecture_v1.md` and
`results/main_benchmark/phase8_prototype_policy_v1.json`. The guarded
future trainer is `scripts/train_deployment_model_v1.py`; tests are
`scripts/test_train_deployment_model_v1.py`. The checksum record is
`results/main_benchmark/phase8_prototype_policy_v1.sha256`. SHA-256 in
that order: `7d6089c3331fc365cd254cb6661097cca7457f4fa3cf4d141f4c0ec8d2aee6bd`,
`3f6abff80f079f7b2fc425d0204ee220ea42d536e662362acdee56b284bdcd0c`,
`de2929ef34520c63b6c0d1812160c1ce8fce8f646538d822eff274e687007973`,
`ba60b78998c6ebe8eadc388c3e1a86745bfcdbe2c56734975c89de69aa563c8c`,
`695359e3a2c7877a4b2c3205f60458eb9d119ecd5f2f976b4d28c8005c8728ad`.
The protocol verifies 61 frozen source references, including accepted
D-018–D-036 provenance, without changing those sources.

The only future deployment model is `rf_severity_context_deployment_v1`,
whose scientific identity is the frozen primary
`rf_severity_context_v1`. D-038 may fit one pipeline on the 300 frozen
benchmark findings with `priority_target_norm`, the exact D-028 primary
predictors/category domains/preprocessing/RF parameters and D-022
severity lookup. `check_id` is lookup-only, not a predictor. The model
package is fixed under `results/prototype/model_v1/`; it is an
operational prototype, **not** a scientifically evaluated replacement
for D-030 OOF. No in-sample score may be research evidence.

The prototype scans all Checkov rules, scores only the ten supported
IDs with valid frozen features, retains unsupported/unscorable findings
with null ML scores, and uses one explicit business-context tuple per
scan. Valid `unknown`/`not_applicable`/`no` states remain distinct.
Operational score is raw finite RF output; equal scores share
`priority_rank_expected=1+G+(M-1)/2`. The independent gate policy is
`PASS`/`REVIEW`/`ERROR`, exit `0`/`10`/`20`; any failed finding means
REVIEW, while incomplete or erroneous processing means ERROR. No RF
score threshold or HIGH/MEDIUM/LOW band is claimed to be scientific.
The target CLI/JSON contract, deterministic identities, trusted model
load, no-overwrite rules and future synthetic demo policy are frozen
in the specification/JSON. No final CLI or demo output exists yet.

The guarded trainer rejects invocation without `--run-real`; synthetic
tests pass. D-030/D-033/D-036 remain authoritative for scientific
results and interpretation. **REAL DEPLOYMENT MODEL TRAINING NOT YET
RUN.** Next checkpoint: independent pre-D-038 read-only audit; only a
separate D-038 task may authorize the one real deployment fit.

## D-037D — Deployment-Model Metadata Contract Correction & Re-Freeze

Status: **Accepted / Frozen.** D-037C blocked D-038 solely because the
future deployment metadata did not explicitly identify the target
contract, preprocessing specification and policy path. No deployment
model had been trained; the three package outputs were absent. This
amendment makes metadata self-describing. It does not change the
300-row training population, `priority_target_norm` target, 13 ordered
predictors, D-022 severity lookup, D-028 categories/preprocessing/RF
parameters, one-fit real path, or scientific results and conclusions.

The future metadata now requires `target` with D-019 source/hash and
`phase4-derived-targets-v1`, `preprocessing` with the exact frozen
ColumnTransformer/OneHotEncoder domains and severity passthrough, and
`policy` with ID, path and the active D-037D policy hash. The metadata
contains the model hash but never its own hash. The external checksum
record covers the model and metadata bytes; the guarded loader verifies
the new fields before `joblib.load()`.

Active D-037D artifacts and SHA-256:

- `docs/phase8_prototype_architecture_v1.md`: `2ec6a79e3039c2eb68f6e2b56f99bda223db85276cf6beaabdea7a49fd2044c0`.
- `scripts/train_deployment_model_v1.py`: `ef0c4d75337ae3762ae12095ee8a5f43b899ea22d5c4b7049e430a1b0fb7133f`.
- `scripts/test_train_deployment_model_v1.py`: `f144fbb7a04edf4a7a6e234230f5c39fbcc4b3464b3dd2e8c88ffc542c0e6cea`.
- `results/main_benchmark/phase8_prototype_policy_v1.json`: `735bff1ed574c93f9fe320ac27dd07aadbd06988c2c281346efab0b6262cdec5`.
- `results/main_benchmark/phase8_prototype_policy_v1.sha256`: `6c4104aa6ad88b1f82c5ed998881d9e26180a56f4be6010d1b4201da14a4ec96`.

The D-037B hashes above remain historical and are superseded for active
implementation; all 61 frozen upstream references remain unchanged.
The amended synthetic suite passes 27 tests. **D-038 remains blocked
until an independent D-037C-R1 read-only re-audit passes.** This
decision authorizes no real training, scientific re-evaluation or CLI.

## D-038 — Deployment Model Package Acceptance and Freeze

Status: **Accepted / Frozen** after researcher review. D-037C-R1 passed,
then the guarded trainer executed exactly once with exit code 0:
`.venv/bin/python -B scripts/train_deployment_model_v1.py --run-real`.
The training timestamp is `2026-10-07T16:26:02.925535+00:00`. The
full-data deployment fit used all 300 frozen benchmark findings,
300 unique IDs, 40 scenarios, 10 families, `priority_target_norm`, the
13 D-028 primary predictors, the D-022 severity lookup and the frozen
preprocessing/RF parameters. No scientific metric was calculated.

The accepted package is `rf_severity_context_deployment_v1`, scientific
identity `rf_severity_context_v1`, purpose `operational_prototype`,
`deployment_model_scientifically_evaluated=false`. D-030 OOF remains the
RF scientific evaluation; D-033 remains formal inference; D-036 remains
the accepted Phase-7 interpretation. The full-data fit is not another
OOF evaluation or evidence of new generalization/performance.

The **mandatory frozen D-039 trust anchors** are:

- `results/prototype/model_v1/deployment_model_v1.joblib`: SHA-256 `5ed8eb2bb44af178a748c1d6902917f5459a4361ba8171a5181960a06c6eb4c1`.
- `results/prototype/model_v1/deployment_model_v1_metadata.json`: SHA-256 `14b0cc27474ace77426e25aaa73daa83302a31558503a39246689e7f7219b70c`.
- `results/prototype/model_v1/deployment_model_v1.sha256`: SHA-256 `3bc26fb62422cea2e9b79a42dc3c3e3597f18055d92f82cc71bf534d52f6cbcb`.
- Active D-037D policy `results/main_benchmark/phase8_prototype_policy_v1.json`: SHA-256 `735bff1ed574c93f9fe320ac27dd07aadbd06988c2c281346efab0b6262cdec5`.

D-039 must verify the fixed local package and all four anchors before
`joblib.load()` and fail closed on mismatch. After fit, scikit-learn
materializes configured `severity_numeric` passthrough as a one-to-one
`FunctionTransformer`; this is an internal fitted representation, not
a change to the D-028 preprocessing contract. The package was neither
modified nor retrained during acceptance.

Acceptance metadata:
`results/prototype/model_v1/deployment_model_v1_acceptance.json`
(SHA-256 `1d01104da52a7874de4c8d097e97ff602cb5520eb8d40237dbe0b960bd1a7d57`)
and `results/prototype/model_v1/deployment_model_v1_acceptance.sha256`
(SHA-256 `aa60e012676545abd350bd11684fc27f1a46ebcd8898db4ec6a1fe8aab1dcb58`).
The original three package artifacts, five active D-037D artifacts and
61 upstream frozen sources remain unchanged. Next checkpoint:
**independent pre-D039 prototype/loader audit**. The CLI and adapters
have not been implemented.


## D-039 — Operational Security Gate Implementation Accepted/Frozen

Status: **Accepted / Frozen** by explicit researcher authorization after
D-039C-R3 **PASS WITH WARNINGS**. Acceptance timestamp UTC: `2026-10-08T15:48:17.451322+00:00`.
Project Execution Phase remains **PHASE 8 — PROTOTYPE + THESIS + DEFENSE**.
Phase 5, Phase 6 and Phase 7 remain complete/accepted.

Acceptance gates were reconfirmed in this task: 9/9 prototype hashes,
6/6 D-038 anchors, 5/5 active D-037D artifacts, 61/61 frozen upstream
references and D-022 mapping. Existing checksum records PASS. The
prototype suite reran 176 tests and the frozen semantic suite reran
36 tests; both had 0 failures, 0 errors, 0 skips and exit 0.
D-039C-R3 reported 3,994/3,994 independent checks PASS; these independent
checks were not rerun for this acceptance. Its 3,458 bounded subtests
are not 3,458 independent unittest methods. The supplied audit report
is acceptance evidence; its `/tmp` matrix is not a frozen repository
artifact. No researcher signature or missing audit artifact is invented.

Acceptance metadata: `results/prototype/gate_v1/security_gate_v1_acceptance.json` (SHA-256 `25aab30b7b13b929ee8d2dfbc4507f9b7d8f684537e5b267f02a3c04d5237e4c`) and `results/prototype/gate_v1/security_gate_v1_acceptance.sha256` (SHA-256 `5e13d1ba0960f66acf8f3c40cbceb5d8fecee6600cb2fa46ddcb4e1a1030d50f`).

### Accepted implementation artifact hashes

- `scripts/run_prototype_gate_v1.py`: SHA-256 `4b8c3a0bd0d3d432dfabdac62058f8c094863cbcaed2680aa0e9535105b3349f`.
- `scripts/prototype_v1/trust.py`: SHA-256 `13f6d61d4f8478c9b9e1145ce7ef774ca7982eaf6354b9bfe459e0ed9b75e994`.
- `scripts/prototype_v1/terraform_checkov.py`: SHA-256 `34f727fe99394964d86251e2419dbfe5496fa78828347c7273bd44d23f535b04`.
- `scripts/prototype_v1/normalization_identity.py`: SHA-256 `59fe07d0bd363ccedf2ce349c36cfe2092105ed7d257169876a31d4383068b8c`.
- `scripts/prototype_v1/feature_adapter.py`: SHA-256 `3d41e83bfa5c35a913ddf35515c89aa06d7180b9d20b052e20748dda961fde85`.
- `scripts/prototype_v1/ranking_gate_schema.py`: SHA-256 `4eef1b5c1559c060cefccf59467f3de605562533f3c4f672574cb290d86aa944`.
- `scripts/test_prototype_gate_v1.py`: SHA-256 `b1b1881c6bb0fc07246ae545baf4aa872c36a07ecb9e38807311eabb1deeacf7`.
- `scripts/prototype_v1/__init__.py`: SHA-256 `fe113bad8d60d181726e35aa7c6a4ee0b2da6974ab7708690f80d61dab414b14`.
- `docs/phase8_prototype_corrections_d039b.md`: SHA-256 `960a575f7faeb8469909b27f9bb5c585bdd0a3b3173116c7e1b974dbb70105cf`.

### Accepted D-038 / policy trust anchors

- `results/prototype/model_v1/deployment_model_v1.joblib`: SHA-256 `5ed8eb2bb44af178a748c1d6902917f5459a4361ba8171a5181960a06c6eb4c1`.
- `results/prototype/model_v1/deployment_model_v1_metadata.json`: SHA-256 `14b0cc27474ace77426e25aaa73daa83302a31558503a39246689e7f7219b70c`.
- `results/prototype/model_v1/deployment_model_v1.sha256`: SHA-256 `3bc26fb62422cea2e9b79a42dc3c3e3597f18055d92f82cc71bf534d52f6cbcb`.
- `results/main_benchmark/phase8_prototype_policy_v1.json`: SHA-256 `735bff1ed574c93f9fe320ac27dd07aadbd06988c2c281346efab0b6262cdec5`.
- `results/prototype/model_v1/deployment_model_v1_acceptance.json`: SHA-256 `1d01104da52a7874de4c8d097e97ff602cb5520eb8d40237dbe0b960bd1a7d57`.
- `results/prototype/model_v1/deployment_model_v1_acceptance.sha256`: SHA-256 `aa60e012676545abd350bd11684fc27f1a46ebcd8898db4ec6a1fe8aab1dcb58`.

Active architecture is `docs/phase8_prototype_architecture_v1.md`, SHA-256 `2ec6a79e3039c2eb68f6e2b56f99bda223db85276cf6beaabdea7a49fd2044c0`.
D-022 is `results/main_benchmark/severity_mapping_v1.csv`, SHA-256
`6d765ab79b58c11ea1d65eef85f3429d74fef5f7a2ebcec3ff3fcaca160e4b9f`, version `phase4-severity-mapping-v1`.
The acceptance JSON records all five D-037D hashes and all 61 upstream
path/hash references. D-038 remains `rf_severity_context_deployment_v1`,
scientific identity `rf_severity_context_v1`, purpose
`operational_prototype`, `deployment_model_scientifically_evaluated=false`.

### Accepted operational contract

Input is a Terraform root plus one explicit business-context tuple:
`environment=dev|prod`, `asset_criticality=low|high`,
`data_sensitivity=low|high`. No inference from names or paths. Derived
`context_profile_id` is provenance only, never a model predictor.
The pipeline uses an isolated snapshot, Terraform init/validate, the
full Checkov 3.3.17 Terraform scan, strict JSON/count/disposition/scope
validation, deterministic operational identities, frozen feature
semantics, verified D-022 lookup, trusted D-038 loading, raw finite
prediction, tie-aware prioritization and JSON/checksum output.

Usage contract (not permission to run the real demo here):

```bash
.venv/bin/python -B -m scripts.run_prototype_gate_v1 \
  --terraform <terraform-root> \
  --environment prod \
  --asset-criticality high \
  --data-sensitivity high \
  --output <result.json>
```

The ten ML-supported rules remain: `CKV2_AWS_11`, `CKV2_AWS_6`, `CKV_AWS_117`, `CKV_AWS_130`, `CKV_AWS_145`, `CKV_AWS_260`, `CKV_AWS_290`, `CKV_AWS_355`, `CKV_AWS_38`, `CKV_AWS_382`.
Every failed finding is preserved in a valid completed scan. Unsupported
rules and supported-but-unscorable evidence remain visible with explicit
reasons, `unsupported_for_ml=true` and null score. Extraction failure
is not converted into a legitimate `unknown` feature state. Frozen
`unknown`, `not_applicable`, `no` and privilege `0` remain distinct.

Exact predictor order: `environment`, `asset_criticality`, `data_sensitivity`, `internet_exposure`, `reachability`, `privilege_impact`, `resource_role`, `public_access`, `wildcard_action`, `wildcard_resource`, `encryption_missing`, `logging_missing`, `severity_numeric`.
No identifiers, labels, targets, folds or OOF scores enter X.
`priority_score` is raw finite normalized-priority regression output
for within-scan ordering; it is not CVSS, exploit probability, absolute
risk or scientific ground truth. No clipping or rescaling.
`priority_rank_expected = 1 + G + (M - 1)/2`; genuine ties remain ties,
and finding ID may only order their display.

PASS/0 requires complete trustworthy processing and zero failed checks.
REVIEW/10 requires complete trustworthy processing with at least one
failed finding, including unsupported/unscorable findings. ERROR/20
means incomplete/unreliable processing, tool/JSON/model-trust/provenance/
identity/output failure. RF score does not decide gate status. There
are no HIGH/MEDIUM/LOW thresholds, and PASS is not proof of security.
Output schema remains `phase8-security-gate-v1`, with exact-byte SHA-256
sidecar, exclusive creation, no overwrite and no `--force`.

### Accepted operational limitations and scientific boundary

1. JSON and SHA-256 sidecar are written sequentially; an I/O failure can leave an incomplete pair. Such a pair is not a completed result; detect it, do not overwrite, silently clean or retry.
2. Terraform provider/module initialization may require network access or a local cache. Actual provider-backed initialization was not fully demonstrated by the pre-acceptance fixtures.
3. Dynamic, indexed, remote or ambiguous module structures outside verified support may conservatively remain unscorable.
4. ML scoring is limited to the ten frozen Checkov rules; all other failed findings remain visible and unscored.
5. Controlled synthetic validation and bounded scanner fixtures do not establish universal Terraform compatibility.
6. Static security findings do not prove runtime exploitability; PASS does not guarantee a secure deployment.
7. The accepted D-038 full-data deployment model is operational only and is not a new scientifically evaluated model.
8. D-030 remains the source of accepted scientific Random Forest OOF performance.
9. D-033 remains the source of accepted formal statistical inference.
10. D-036 remains the source of accepted Phase-7 interpretation; no superiority or generalization claim is added.

No actual D-038 operational prediction or official D-040 demo has yet
been executed. Acceptance runs no training, scientific evaluator,
baseline, scientific metric or new inference and changes no accepted
scientific conclusion.

### Freeze and next checkpoint

The nine artifacts above are now accepted engineering sources. Any
future modification requires a specifically authorized corrective or
versioned checkpoint, documented limited scope, new regression tests,
independent review where material, and explicitly accepted new hashes.
D-038 and D-037D remain independently frozen. If a demo reveals a bug,
stop and open a separate corrective checkpoint; do not silently patch
accepted sources to make the demo pass.

**NEXT TASK: D-040 DEMO PREPARATION & PREFLIGHT DESIGN.** Freeze a
provenance-clear fixture without choosing favorable predictions, its
source hash, one context tuple, tool commands/versions, trust checks,
output paths, predeclared PASS/REVIEW/ERROR criteria, provider/cache/
network requirements and JSON/checksum validation. A separate reviewed
execution checkpoint is required before the official real-model demo.
This decision authorizes preparation/preflight only, not demo execution.

## D-040B-F — Demo Fixture & Execution Plan Accepted/Frozen

Status: **ACCEPTED/FROZEN** by explicit researcher authorization on 2026-10-09. The accepted fixture is `d040-demo-terraform-v1` at `demo/terraform_v1/`, with exactly `main.tf` (SHA-256 `fe4a61a44e09844d8bee39f550495106adf6faa98fa4d82419ed40821751debd`, 1,876 bytes) and `versions.tf` (SHA-256 `598144bb68416e282f0afb74a279f25f3ea53c1e9ad9ea12825c5a919556c2d3`, 452 bytes). Canonical artifact ID: `3179f875ccff2ef4ae11de12626e02b4966cf16b472a6fc6f45ff688f0358481`. The synthetic, independently authored root contains a VPC, security group, public HTTP ingress, unrestricted egress and IAM PassRole wildcard-resource policy; it is an operational demo input, not a scientific test set or ranking ground truth.

Formal acceptance is recorded separately from the unchanged D-040A candidate: `results/prototype/gate_v1/d040_demo_fixture_v1_acceptance.json` SHA-256 `88d5683e7b037146f07ba34f476367b193686ce6a3193dcd77563544e5ebbc1d`, with checksum sidecar `results/prototype/gate_v1/d040_demo_fixture_v1_acceptance.sha256` SHA-256 `baf214c1cdb52eb3fb0a654ac2e5625c0c89b6bb499845db27196ac941e9d65e`. The five D-040A candidate hashes and three D-040B-P readiness hashes remain recorded in the acceptance JSON. D-039 9/9, acceptance 2/2, D-038 6/6, D-037D 5/5, upstream 61/61 and D-022 mapping all passed before this freeze. D-040B-P-R1 independently reported **PASS WITH WARNINGS**; its researcher-supplied report is evidence, not a fabricated repository artifact.

The provider requirement is `registry.terraform.io/hashicorp/aws 5.100.0/linux_amd64`. The authenticated official ZIP SHA-256 is `1589a2266af699cbd5d80737a0fe02e54ec9cf2ca54e7e00ac51c7359056f274`; publisher fingerprint is `C874011F0AB405110D02105534365D9472D7468F`. The verified packed mirror is `/home/phanquan277/.local/share/context-aware-iac-security-gate/d040_provider_mirror_v1/`; its CLI config SHA-256 is `60835d60c43aa88eae2bf83db18aaddb3acd51194986557d23a2829859f10fc3`. The custom mirror makes Terraform display `unauthenticated`, while publisher fingerprint, detached signature and ZIP hash were independently verified before provider execution. Its generated lockfile has platform-specific `h1` and no `zh`. Reverify mirror/config hashes before each official run. Disposable provider-backed success does not establish that the official fixture will pass init/validate, Checkov or scoring.

Predeclared Context A is `dev/low/low` (`CTX01`); Context B is `prod/high/high` (`CTX08`). Both must use identical fixture bytes, the same D-039 implementation, D-038 model, D-022 mapping and D-037D policy. Intended rule IDs `CKV_AWS_260`, `CKV_AWS_382`, `CKV_AWS_355`, `CKV2_AWS_11` remain **DESIGN_PLAUSIBLE — NOT YET OBSERVED**; no scanner outcome or model score is asserted. Full Checkov failed findings, including unsupported/unscorable rows, must remain visible. The official demo requires at least two distinct supported scored findings per context; genuine ties and unchanged rankings are permissible. Context B may run only after Context A returns REVIEW/10, passes all integrity/output/semantic QA and meets the two-finding adequacy criterion. No post-result fixture/context/criterion revision is allowed.

The planned CLI commands and four JSON/checksum destinations are frozen in the acceptance record; they are **not authorized for execution by this decision**. `results/prototype/gate_v1/demo_v1/` remains absent and must be created with the reviewed descriptor-based no-follow procedure only in a separately authorized execution checkpoint. Existing outputs, missing/invalid provider provenance, incomplete tool processing, ERROR/20, integrity mismatch or inadequate Context A require stopping under the frozen policy, without overwrite or retry.

D-030 OOF, D-033 formal inference and D-036 Phase-7 interpretation remain authoritative. No actual D-038 prediction, official D-040 demo, model refit, scientific evaluator or new metric was run in D-040B-F. **Next checkpoint: D-040C authorization review. Official demo execution remains unauthorized.**


## D-040D-F — Operational Demo Evidence Accepted/Frozen

Status: **ACCEPTED/FROZEN** on `2026-10-09T08:26:16.098387+00:00` under explicit researcher authorization for evidence preservation and acceptance. D-039 implementation, D-040B-F fixture, D-038 deployment model, D-037D policy, D-022 mapping and all scientific sources remain unchanged. D-040C-E ran Context A and Context B once each; D-040D-R1 independently returned **PASS WITH WARNINGS** in a researcher-supplied conversation report, not a repository audit artifact. D-040D-F did not rerun the gate, model, scanner, baselines or scientific evaluation.

The frozen Terraform artifact ID is `3179f875ccff2ef4ae11de12626e02b4966cf16b472a6fc6f45ff688f0358481`. Context A `dev/low/low` (`CTX01`) has context ID `09a5aa12a82f802b47efa9fb51915635f1cf74c6846fc7d3e15037bc48059e5e` and run ID `2b53ee883c80bdf4002d5354c8d6f82ea9255535229f829813b45a018810863e`. Context B `prod/high/high` (`CTX08`) has context ID `32156d6945519d5da42a6d9828bb3bdb7ecdeef293cd511de7976e9402a0a637` and run ID `aea6ae7af327df1fd9fbf1d48818f026b3a8b367164d72c835e126456d4b10a4`. Both completed Terraform and Checkov processing and returned **REVIEW/10**. Each retained seven failed findings: four supported and scored, three unsupported and unscored, zero unscorable. Both exceeded the predeclared minimum of two distinct scored findings. The same seven finding IDs appeared in both contexts; the four raw scores changed but expected ranks remained `1, 2, 3, 4`. The Gate outcome follows failed-check presence, not an RF score threshold.

The exact official output SHA-256 values are `context_dev.json` `a4a3e98f21bde2592f5baeae31527f06903d7275825311a9697a9caf0e290b65`, `context_dev.json.sha256` `3956e67e9d03965ef048865d6260ca0d2c8cff4bce4ad3edfef2a2a7b5647c86`, `context_prod.json` `8b1a3a23cf0e964b360e3863e889270a0b6f97002b74bbfedec0e1b2574430df`, and `context_prod.json.sha256` `ad08684142d11f285a634fa5f3f60f69cbd8531eb700de4fe8758121a6f2d052`. All four files are under `results/prototype/gate_v1/demo_v1/` and remain byte-identical.

Fifteen selected original execution logs were copied byte-for-byte from `/tmp/d040ce-q09ffbas/` into `results/prototype/gate_v1/d040_demo_evidence_v1/`; the machine-readable archive inventory SHA-256 is `868a18b6a50e7caaf3a7ffbefee7b0e5f76dfd1a4f090595a52c8a6dfb620c0c`. Three unrelated or unsafe-to-copy items were excluded and explained in that inventory. The evidence manifest is `results/prototype/gate_v1/d040_demo_evidence_v1_manifest.json` SHA-256 `8e4e0b5bc2bf4f971c0d353c1fa4fff3fad99e07ccac3bc748f10d4933f353f3` (checksum-file SHA-256 `6eec2b92e6e36f073f416906f9cba09bc253f7e154be3a7ba65865320b858b1c`). Formal acceptance is `results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json` SHA-256 `af641dd6dc86afff6d097f4be9b3b6566200e18bb0f49527dcfd6c8b55aa0a36` (checksum-file SHA-256 `b11f35cebe5f10d82a197c6a5c595963aa5ea9d1c0a3c1a3e7f128eee25a08d0`).

**Scanner evidence sufficiency remains LIMITED.** Original raw Checkov JSON was not retained: the accepted D-039 output contains its SHA-256 and normalized findings, so byte-for-byte comparison with the original scanner stdout and independent reconstruction of scanner completeness are impossible. The archived logs do not resolve that limitation. Checkov's optional Prisma Cloud guidance DNS lookup failed inside the isolated network namespace while both scans completed. Terraform's verified custom mirror printed `unauthenticated`; signed origin provenance, fixed ZIP and config hashes remain the trust basis.

This is an operational demonstration, not new ground truth or a scientific performance result. Different scores under two frozen contexts with unchanged relative ranks do not prove a causal context effect, improved prioritization accuracy, unseen-scenario generalization or universally greater production risk. D-030 OOF, D-033 formal inference and D-036 Phase-7 interpretation remain authoritative. No accepted output, fixture, implementation, model, policy, scientific source, evidence manifest or acceptance record may be silently changed; any revision requires a separately authorized versioned/corrective checkpoint and new integrity review. **Next checkpoint: PHASE 8 THESIS EVIDENCE INTEGRATION & DEFENSE PREPARATION.**
