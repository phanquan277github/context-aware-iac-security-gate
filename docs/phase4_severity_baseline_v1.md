# Phase-4 Severity-Only Baseline Specification v1

## Status

Frozen by D-022 before baseline or machine-learning evaluation.

## Baseline Identity

The Phase-4 severity-only baseline is a **study-defined
check-semantics severity baseline**.

It is NOT native Checkov scanner severity.

The benchmark audit established that raw scanner severity is blank
for all 300 Phase-4 benchmark findings.

The repository contained an earlier pilot severity policy, but that
mapping covered only 3 of the 10 Checkov rules appearing in the final
Phase-4 benchmark.

Therefore D-022 freezes a complete versioned 10-rule mapping.

## Purpose

This baseline represents context-independent intrinsic severity.

It provides a non-contextual comparator for testing whether contextual
prioritization improves ranking quality.

## Severity Scale

| Severity | Numeric |
|---|---:|
| LOW | 1 |
| MEDIUM | 2 |
| HIGH | 3 |
| CRITICAL | 4 |

The scale does not require every benchmark to contain findings in all
four classes.

## Frozen Mapping

| Check ID | Severity | Numeric |
|---|---|---:|
| CKV2_AWS_11 | MEDIUM | 2 |
| CKV2_AWS_6 | MEDIUM | 2 |
| CKV_AWS_117 | MEDIUM | 2 |
| CKV_AWS_130 | MEDIUM | 2 |
| CKV_AWS_145 | MEDIUM | 2 |
| CKV_AWS_260 | HIGH | 3 |
| CKV_AWS_290 | HIGH | 3 |
| CKV_AWS_355 | HIGH | 3 |
| CKV_AWS_38 | HIGH | 3 |
| CKV_AWS_382 | MEDIUM | 2 |

Detailed policy basis is stored in:

`results/main_benchmark/severity_mapping_v1.csv`

## Policy Principles

HIGH is used when the check semantics directly establish a public
network attack surface or broad unconstrained privilege/infrastructure
modification scope.

MEDIUM is used when the check semantics indicate an important
defense-in-depth, exposure-potential, egress, encryption, logging or
network-isolation weakness without itself establishing a direct
inbound compromise path or full administrative privilege.

No benchmark rule in D-022 is assigned LOW or CRITICAL.

## Context Independence

Severity mapping does not use:

- environment;
- asset criticality;
- data sensitivity;
- contextual features;
- Phase-4 human rank;
- derived relevance;
- normalized priority target;
- fold assignment;
- baseline results;
- machine-learning predictions;
- final evaluation metrics.

## Tie Policy

The baseline score is exactly `severity_numeric`.

Findings with the same severity receive the same score.

Equal-severity findings MUST NOT be separated using context, human
labels, derived targets or model outputs.

Evaluation code must preserve genuine score ties and use tie-aware
ranking metrics where supported.

## Legacy Mapping

The following artifacts are preserved as pilot-era provenance:

`docs/severity_mapping.md`

`results/main_normalization/main_severity_mapping.csv`

They are not the authoritative Phase-4 severity mapping.

## Terminology

Final methodology and thesis reporting should use terminology such as:

`study-defined severity-only baseline`

or

`check-semantics severity baseline`

It should not claim that this mapping is native Checkov scanner
severity.

## Freeze Rule

After D-022, the Phase-4 severity mapping SHALL NOT be changed based on
observed baseline, Random Forest or final evaluation performance.

Any future change requires a new explicit decision, mapping version and
re-evaluation of downstream baseline results.
