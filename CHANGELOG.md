# Changelog

All notable changes to this project are documented here.

## [0.1.0] - Unreleased (not tagged)

First verified catalog: five safe-Rattle algorithms over concrete `u64`/`usize`, pinned to
[`anthropics/rattle`](https://github.com/anthropics/rattle) @ `3237c1496bb7566637d2bacf51c67d8c984d4e56`.

### Added

- `rattle_alg_searching`: `find_first`, `is_sorted`, `lower_bound`, `binary_search`.
- `rattle_alg_mathematics`: Euclidean `gcd` with `gcd(0, 0) = 0`.
- `rattle_alg_sorting`: in-place `insertion_sort` proving `Sorted` and `Perm`.
- `rattle_alg_data_structures`: `SortedVec` with a `Model` and a `ghost` sortedness invariant, composed with `lower_bound`.
- 10 negative proof mutants under `tests/flaws/` (at least 2 per category).
- Static and live soundness gates: `scripts/audit-static.sh`, `scripts/audit-verdict.sh`.
- Toolchain delivery: `docker/Toolchain.Dockerfile`, `scripts/bootstrap-wsl2.sh`, `scripts/doctor.sh`.
- Docs: Contract Cards per crate, `docs/VERIFICATION_AND_SETUP.md`, `AGENTS.md`, `.agents/skills/rattle-algo/SKILL.md`.
- `CONTRIBUTING.md`, a pull request template, and dual licensing under MIT OR Apache-2.0.

### Fixed (found by the first live verification run)

- Hand-written proofs for goals the default tactic could not close: `is_sorted` early `return false`,
  `lower_bound` loop preservation, and both `insertion_sort` loop preservations.
- Renamed the `SortedVec` field `data` to `values` and a proof binder `pos` to `jpos` (AnTT reserved names).
- `flaw_unsorted_tail` now proves its loop invariants, so it is rejected only on `ensures sorted`.
- `flaw_binary_wrong_bound` now carries the real `lower_bound` proof, so only the seeded `<=` makes it fail
  (with `<` it is accepted).
- `scripts/audit-verdict.sh`: expunge isolated Bazel output bases before deleting them (read-only files
  aborted the audit after the first flaw), and pass `--symlink_prefix=/` so flaw builds keep the workspace `bazel-*` links.
- `scripts/bootstrap-wsl2.sh`: a failing `bootstrap/notices.sh` (crates.io drift, such as the yanked
  `serde_core 1.0.229`) now warns instead of aborting; local verification does not need `build/notices`.

### Verification record

Run on 2026-12-23 in WSL2 Ubuntu 24.04 (native `ext4`, x86-64-v3, 26 GiB RAM) against a locally bootstrapped
toolchain: `build/rattle` sha256 `f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0`.

- `bazel clean --expunge && bazel test --disk_cache="" //algorithms/...`: 4/4 crates passed.
- `bash ./scripts/audit-verdict.sh`: passed with 4 linked whole-program harnesses, zero axioms, and 10/10 flaw mutants
  rejected with Bazel exit code `1`.

### Known limitations

- GitHub CI (`.github/workflows/verify.yml`): the proof tests first passed on a GitHub-hosted runner on 2026-12-28;
  the badge in `README.md` shows the current result of the whole workflow. GitHub Free runners cannot bootstrap
  Rattle (16 GiB RAM, 6-hour job limit), so the toolchain image is built by hand.
- The image build patches upstream `notices.sh` (`docker/notices-yanked-crates.patch`) to read the yanked
  `serde_core 1.0.229` from the locked fetch. The image is public at
  `ghcr.io/bbosdotai/rattle-toolchain:3237c149`.
- A locally bootstrapped toolchain must not be redistributed until `bootstrap/notices.sh` collects third-party notices.
- Proofs do not cover runtime complexity, stack or heap exhaustion, or the unaudited AnTT kernel and Rattle frontend
  (see `docs/VERIFICATION_AND_SETUP.md`).
