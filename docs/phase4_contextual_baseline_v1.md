# D-025 — Deterministic Context-Aware Baseline v1

Status: **FROZEN POLICY; REAL EVALUATION NOT RUN**.

This is the researcher-adjudicated D-025B scoring policy. It is a
deterministic comparator, not a learned model or a claim about deployed
runtime risk. The machine-readable record is
`results/main_benchmark/contextual_baseline_policy_v1.json`.

## Frozen inputs and terminology

Use only the D-022 frozen **study-defined severity** policy, the frozen
finding-level contextual features, and the explicit D-015 scenario
business context. `severity_numeric` is obtained solely from the frozen
check-semantics mapping; it is not native Checkov severity. Do not use
scanner-native severity, labels, targets, baseline performance, model
outputs, fold identity, or identifiers as scoring inputs. A missing or
out-of-domain required input is an error, not a default value.

The D-022 scale is LOW=1, MEDIUM=2, HIGH=3, CRITICAL=4. Set
`S = severity_numeric / 4`, yielding respectively 0.25, 0.50, 0.75,
and 1.00. Preserve the D-022 mapping unchanged.

## Technical channels

All predicates below are evaluated on the frozen feature values. Let
`flag(feature) = 1` only when that feature is exactly `yes`, and 0 for
other approved states. The 0 is **absence of positive scoring evidence**,
not an assertion that `unknown` or `not_applicable` means `no` or safe.

```text
direct_public = 1 if internet_exposure == "yes" or public_access == "yes" else 0
internet_path = 1 if reachability == "internet" and direct_public == 0 else 0
privilege_level = int(privilege_impact) / 3 if privilege_impact in {"0","1","2","3"} else 0
wildcard_action_flag = flag(wildcard_action)
wildcard_resource_flag = flag(wildcard_resource)
iam_strength = max(privilege_level, wildcard_action_flag, wildcard_resource_flag)
encryption_gap = flag(encryption_missing)
logging_gap = flag(logging_missing)
T = max(direct_public, 0.5 * internet_path, iam_strength,
        encryption_gap, logging_gap)
```

`resource_role` is excluded from v1 scoring: it is nominal, and no
defensible risk ordering has been frozen. The `max` operations prevent
additive counting of overlapping public-access and IAM evidence.

## Business context and interactions

```text
E = 1 if environment == "prod" else 0
A = 1 if asset_criticality == "high" else 0
D = 1 if data_sensitivity == "high" else 0

M_exposure = direct_public * ((E + A + D) / 3)
M_reachability = 0.5 * internet_path * ((E + A + D) / 3)
M_privilege = iam_strength * ((E + A) / 2)
M_encryption = encryption_gap * D
M_logging = logging_gap * ((E + A) / 2)
M = max(M_exposure, M_reachability, M_privilege,
        M_encryption, M_logging)
```

Business context is not added as an independent constant to every
finding. When no relevant technical channel is present, `M=0` for
every business-context profile. The explicit D-015 context assignment
is an experimental condition, not a claim about actual deployment.

## Primary score and pre-frozen robustness variants

```text
PRIMARY:       contextual_score = 0.45*S + 0.30*T + 0.25*M
SENSITIVITY_A: contextual_score = 0.50*S + 0.25*T + 0.25*M
SENSITIVITY_B: contextual_score = 0.40*S + 0.30*T + 0.30*M
```

The primary weights remain primary regardless of later performance.
The two variants are secondary robustness checks; no result may be used
to select a better-performing formula after the fact. With valid
inputs, `S` is in `[0.25,1]`, `T` and `M` are in `[0,1]`, and the
primary score is in `[0.1125,1]`.

## Unknown, non-applicable, ties, and evaluation boundary

`unknown` means applicable but static evidence is insufficient;
`not_applicable` means the feature is outside the rule's applicability
scope. Both retain their original values and provenance. For positive
scoring predicates neither contributes positive evidence without the
required established state. There is no safety bonus or uncertainty
penalty. Neither state is recoded as `no` or safe.

The same complete frozen input vector must yield the same raw score.
Do not break score ties with `finding_id`, `check_id`, `scenario_id`,
`family_id`, display order, human rank, relevance, normalized target,
severity-baseline result, or ML prediction. Future evaluation must
preserve raw score ties. This document freezes the policy only: it
does not authorize or report a real contextual-baseline execution,
Random Forest training, or ML evaluation.
