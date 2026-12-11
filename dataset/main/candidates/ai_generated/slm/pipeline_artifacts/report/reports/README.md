# Benchmark Summary

**pass@5** — 5 run(s) por cenário por modelo

| Model | Runs | Checkov 0-findings | Trivy 0-findings | fmt | validate |
|---|---:|---:|---:|---:|---:|
| llama-wizardcoder-33b | 510 | 0 | 2 | 203 | 397 |
| llama-qwen2.5-coder-14b | 510 | 0 | 8 | 253 | 249 |
| llama-codellama-13b | 510 | 4 | 5 | 122 | 132 |
| llama-magicoder-s-cl-7b | 510 | 0 | 1 | 111 | 108 |

## pass@5 Summary

| Model | checkov@5 | trivy@5 | fmt@5 | validate@5 |
|---|---:|---:|---:|---:|
| llama-codellama-13b | 0.008 | 0.010 | 0.239 | 0.259 |
| llama-magicoder-s-cl-7b | 0.000 | 0.002 | 0.218 | 0.212 |
| llama-qwen2.5-coder-14b | 0.000 | 0.016 | 0.496 | 0.488 |
| llama-wizardcoder-33b | 0.000 | 0.004 | 0.398 | 0.778 |
