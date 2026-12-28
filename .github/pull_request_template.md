## What this changes

<!-- One or two sentences. Link the issue if there is one. -->

## Checklist

- [ ] `bazel test --disk_cache="" //algorithms/...` passes
- [ ] `bash ./scripts/audit-verdict.sh` passes (or say why only `--static-only` was run)
- [ ] No specification was weakened to make a proof pass
- [ ] New or changed mutants are rejected because of their bug, not for another reason
- [ ] The category `README.md` matches the code and says what is not proved
