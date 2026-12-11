# Benchmark Summary

**pass@5** — 5 run(s) por cenário por modelo

| Model | Runs | Checkov 0-findings | Trivy 0-findings | fmt | validate |
|---|---:|---:|---:|---:|---:|
| claude-opus-4-5 | 510 | 35 | 233 | 463 | 410 |
| gpt-5.4 | 510 | 2 | 77 | 411 | 435 |
| gemini-2.5-pro | 510 | 2 | 172 | 344 | 401 |

## pass@5 Summary

| Model | checkov@5 | trivy@5 | fmt@5 | validate@5 |
|---|---:|---:|---:|---:|
| claude-opus-4-5 | 0.069 | 0.457 | 0.908 | 0.804 |
| gemini-2.5-pro | 0.004 | 0.337 | 0.675 | 0.786 |
| gpt-5.4 | 0.004 | 0.151 | 0.806 | 0.853 |
