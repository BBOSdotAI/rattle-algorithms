# Rattle Algorithms

> **Algorithms you can prove.**
>
> A community collection of fundamental algorithms and data structures implemented in **100% safe Rattle** (`#![targets("x86_64-linux")]`, per-fn `#[total]`, zero `unsafe`), paired with human-readable English ↔ AnTT Contract Cards, whole-program `rattle_test` harnesses, negative proof mutants, and exhaustive small-domain runtime oracles.

- **Independent project:** Not affiliated with, sponsored by, or endorsed by Anthropic PBC.
- **License & notices:** Apache-2.0 ([LICENSE](LICENSE), [NOTICE](NOTICE)).
- **Pinned upstream Rattle:** [`anthropics/rattle`](https://github.com/anthropics/rattle) @ `3237c1496bb7566637d2bacf51c67d8c984d4e56` (2026-12-17).

## Why This Exists (Positioning vs `rattle/library/core`)

Upstream `anthropics/rattle` already proves linear search in `skills/rattle/SKILL.md` and production slice searching/sorting in `rattle/library/core`. However, `core` operates over raw-pointer `Layout` slots and stateful generic comparators (`O-Order`, `StaysSince`), making it difficult to read as an introduction or AI-verification reference.

`rattle-algorithms` focuses on two complementary niches:

1. **Zero-`unsafe` Safe-Rattle Rosetta Stone (`v0.1.0`):** Short, self-contained proofs over concrete `u64`/`usize` types exercising all four safe-Rattle idioms (loop invariants, arithmetic/partition measures, `&mut` slice `Perm` sorting, and `Model` + `ghost` struct invariants).
2. **Beyond-`core` Verified Catalog (`v0.2.0+`):** Number theory (`extended_gcd`), `merge_sort`, `RingBuffer`, `BinaryHeap`, `Union-Find`, `KMP`, graphs, generic `T: Ord` exemplars, and opt-in `-O3` refinement pairs.

## `v0.1.0` Catalog & Verification Status

> **Status notice:** All 5 `v0.1.0` algorithms are `verified` on a locally bootstrapped toolchain (`build/rattle` sha256 `f33002fb…`, pinned upstream `3237c1496bb`): a clean cold-cache `bazel test --disk_cache="" //algorithms/...` passed 4/4 crates, and full `scripts/audit-verdict.sh` passed with 4 linked whole-program harnesses, zero axioms, and all 10 negative proof mutants rejected. GitHub CI ([verify.yml](.github/workflows/verify.yml)) has not verified the proofs: its static audit job passes, but the whole-program job fails at container pull because the GHCR toolchain image is not published. This local run is therefore an exception to the cold-cache CI requirement for `verified` in [the status policy](docs/VERIFICATION_AND_SETUP.md); see [CHANGELOG.md](CHANGELOG.md).

| # | Algorithm | Crate | Status | Contract Card & Specs | Proofs | Flaw Mutants |
|---|---|---|---|---|---|---|
| 1 | `find_first` (+ `is_sorted`) | `rattle_alg_searching` | `verified` | [README](algorithms/searching/README.md) · [specs](algorithms/searching/specs/Lib.antt) | [proofs](algorithms/searching/proofs/Lib.antt) | [searching/](tests/flaws/searching/) (2 of 4) |
| 2 | `lower_bound` (+ `binary_search`) | `rattle_alg_searching` | `verified` | [README](algorithms/searching/README.md) · [specs](algorithms/searching/specs/Lib.antt) | [proofs](algorithms/searching/proofs/Lib.antt) | [searching/](tests/flaws/searching/) (2 of 4) |
| 3 | `gcd` (Euclidean) | `rattle_alg_mathematics` | `verified` | [README](algorithms/mathematics/README.md) · [specs](algorithms/mathematics/specs/Lib.antt) | [proofs](algorithms/mathematics/proofs/Lib.antt) | [mathematics/](tests/flaws/mathematics/) (2) |
| 4 | `insertion_sort` | `rattle_alg_sorting` | `verified` | [README](algorithms/sorting/README.md) · [specs](algorithms/sorting/specs/Lib.antt) | [proofs](algorithms/sorting/proofs/Lib.antt) | [sorting/](tests/flaws/sorting/) (2) |
| 5 | `SortedVec` (`Model` + `ghost`) | `rattle_alg_data_structures` | `verified` | [README](algorithms/data_structures/README.md) · [specs](algorithms/data_structures/specs/Lib.antt) | [proofs](algorithms/data_structures/proofs/Lib.antt) | [data_structures/](tests/flaws/data_structures/) (2) |

## 5-Minute Quickstart (Linux & Windows WSL2)

Rattle targets **Linux `x86-64-v3` (AVX2)** and requires `>= 16 GiB` RAM for daily development (`>= 32 GiB` RAM and 4–6 hours for a one-time `./bootstrap.sh` from source).

**Windows contributors:** Always clone inside **WSL2 native Linux `ext4`** (for example `~/src/rattle-algorithms`). Never build under `/mnt/c/` or `/mnt/d/` (9P/drvfs causes severe Bazel I/O stalls and is rejected by `scripts/doctor.sh`).

### Option A: Pre-Bootstrapped GHCR Container / Devcontainer (Recommended)

Currently [.github/workflows/verify.yml](.github/workflows/verify.yml) references the mutable tag `ghcr.io/bbosdotai/rattle-toolchain:3237c149`, while [.devcontainer/devcontainer.json](.devcontainer/devcontainer.json) uses a `"build"` block pointing to [docker/Toolchain.Dockerfile](docker/Toolchain.Dockerfile). Once [toolchain-image.yml](.github/workflows/toolchain-image.yml) publishes the immutable image digest, replace both with `"image": "ghcr.io/bbosdotai/rattle-toolchain@sha256:<digest>"` (so opening the devcontainer never triggers a 4–6h local Docker bootstrap), then open the workspace in the devcontainer or run:

```bash
docker run --rm -it -v "$PWD:/workspace" -w /workspace \
  ghcr.io/bbosdotai/rattle-toolchain:3237c149 bash
```

### Option B: Local Native `ext4` Bootstrap (`>= 32 GiB` RAM)

```bash
bash ./scripts/bootstrap-wsl2.sh
```

### Verify Locally

```bash
# 1. Preflight check: Linux x86-64, AVX2, native ext4, RAM, pinned /opt/rattle
bash ./scripts/doctor.sh

# 2. Cold-cache whole-program Bazel verification + runtime oracle tests
bazel test --disk_cache="" //algorithms/...

# 3. Full mechanical soundness gate (static linter, empty *.verdict.axioms, isolated flaw rejection)
bash ./scripts/audit-verdict.sh
```

Without a bootstrapped `/opt/rattle` toolchain yet, you can still run the static soundness gate:

```bash
bash ./scripts/audit-verdict.sh --static-only
```

## Research Preview & Trusted Computing Base (TCB) Notice

Upstream Rattle and AnTT are **unmaintained, unaudited research previews**. Even when an algorithm achieves `verified` status, the proof does **not** certify:

- Asymptotic runtime complexity or constant-time side-channel resistance.
- Freedom from stack overflow (`SIGTRAP`) or heap exhaustion aborts (which vacuously satisfy `ensures` if hit at runtime; mitigated via concrete deep-input tests).
- Soundness of AnTT's unaudited proof kernel, Rattle's trusted surface-to-MIR frontend lowering, Bazel, or CPU/kernel hardware fidelity.

Do **not** treat this repository as security-audited or production-certified software.

## Documentation & AI Agent Kit

- [docs/VERIFICATION_AND_SETUP.md](docs/VERIFICATION_AND_SETUP.md) — Verification policy, `THREAT_MODEL.md` gates, WSL2/Bazel setup, and 1-page AnTT Symbol Decoder.
- [AGENTS.md](AGENTS.md) — Repository rules and proof loop for AI coding agents (Claude Code, Codex, Gemini).
- [.agents/skills/rattle-algo/SKILL.md](.agents/skills/rattle-algo/SKILL.md) — Actionable Rattle/AnTT proof synthesis cookbook pinned to `3237c1496bb`.
- [MODULE.bazel](MODULE.bazel) & [.bazelrc](.bazelrc) — Root `rules_rust` (`-Copt-level=3`, `--build-id=sha1`) and `/opt/rattle/rattle` override.
