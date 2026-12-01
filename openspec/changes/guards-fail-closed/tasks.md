## 1. Build
- [x] 1.1 `bash-guard`, `sensitive-guard` and `codex-pre-tool` exit 2 without `jq` and on input that is not JSON
- [x] 1.2 Tests: each guard with a `PATH` that hides `jq`, each guard with input that is not JSON, `{}` still allowed; they fail on the old code
