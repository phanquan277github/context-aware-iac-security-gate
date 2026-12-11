# Phase-4 Benchmark Statistics V1

Status: FROZEN BY D-020

## Population

- rows: 300
- unique findings: 300
- scenarios: 40
- families: 10
- NDCG@3 eligible scenarios: 40
- NDCG@5 eligible scenarios: 20

## Frozen sources

- annotation SHA-256: `ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d`
- derived-target SHA-256: `74204c64b2cf4fbda2c130d6afa5ae76248cc6740b075c1ba51f658374c9fbde`
- contextual-feature SHA-256: `67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164`
- scenario-context SHA-256: `e6cbc4b847b82a6eba09b06deab7375bb8a63ae215029c8354465fdadb7ce95a`
- research-scope findings SHA-256: `6f24b8bdef15b703102b184b79a46be04ffd9bc9b85d51044f254bd9819632d2`

## Benchmark

- benchmark SHA-256: `17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`

## Core ML candidate features

- `environment`
- `asset_criticality`
- `data_sensitivity`
- `internet_exposure`
- `reachability`
- `privilege_impact`
- `resource_role`
- `public_access`
- `wildcard_action`
- `wildcard_resource`
- `encryption_missing`
- `logging_missing`

## Feature-role exclusions

`check_id`, identifiers, source metadata, `scanner_severity_raw`, human labels and derived targets are not core Random Forest input features in benchmark v1.

`scanner_severity_raw` is preserved only for the future severity baseline.

## Family distribution

| family_id | scenarios | findings |
|---|---:|---:|
| aws-tf-003 | 6 | 18 |
| aws-tf-004 | 7 | 44 |
| aws-tf-005 | 8 | 32 |
| aws-tf-010 | 5 | 24 |
| complex-aws-tf-001 | 2 | 11 |
| complex-aws-tf-002 | 3 | 25 |
| complex-aws-tf-006 | 3 | 47 |
| complex-aws-tf-007 | 1 | 4 |
| complex-aws-tf-008 | 1 | 5 |
| complex-aws-tf-010 | 4 | 90 |

## Raw severity availability

- findings with blank `scanner_severity_raw`: 300

## Split status

No train/validation/test split or CV fold is created by D-020.

The next methodology checkpoint must freeze family-based validation/split strategy before baseline or ML evaluation.
