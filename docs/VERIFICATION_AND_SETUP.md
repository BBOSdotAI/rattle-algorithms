# Verification Policy, Setup & AnTT Symbol Decoder

This document consolidates the verification rules, `THREAT_MODEL.md` mitigations, Linux/WSL2 setup requirements, and a 1-page AnTT notation reference for `rattle-algorithms` (pinned to `anthropics/rattle` @ `3237c1496bb7566637d2bacf51c67d8c984d4e56`).

## 1. Verification Vocabulary & Status Model

- **`implemented`**: Safe `.rt` source exists.
- **`builds`**: `bazel build` succeeds. **Does NOT establish soundness** — unlinked `rattle_library` builds skip whole-program checks (`rattle/docs/THREAT_MODEL.md`).
- **`proof_complete`**: Paired `rattle_test` links its verified `*_harness` binary with zero open goals and empty `*.verdict.axioms`.
- **`verified`**: Whole-program cold-cache `bazel test --disk_cache=""` passes, `scripts/audit-verdict.sh` passes (zero forbidden flags, empty axioms, `>= 2` isolated `tests/flaws/` mutants rejected), exhaustive/boundary runtime oracles pass, and Contract Cards are reviewed.

> Never equate `bazel run //PKG:NAME.dev` or unlinked `bazel build //PKG:NAME` with verification: `.dev` emits no verdict.

| Status | Meaning |
|---|---|
| `planned` | Accepted candidate; not started. |
| `in_progress` | Code, specs, or proofs authored; awaiting full cold-cache CI verdict. |
| `proof_complete` | Whole-program `rattle_test` verdict passes; flaws, tests, or review pending. |
| `verified` | All Definition-of-Done gates pass in cold-cache CI and maintainer review. |
| `blocked` | Blocked by a documented upstream Rattle/AnTT limitation. |
| `deprecated` | Retained for history only. |

## 2. Mechanical Soundness Gates (`THREAT_MODEL.md`)

Enforced automatically by [scripts/audit-static.sh](../scripts/audit-static.sh), [scripts/audit-verdict.sh](../scripts/audit-verdict.sh), and [.github/workflows/verify.yml](../.github/workflows/verify.yml):

| Upstream Threat / Hole | Mechanical Mitigation |
|---|---|
| Unlinked `rattle_library` false contracts | Every `rattle_library` must pair with a `rattle_test(crate = ":<lib>")` linking a verified `*_harness` executable. |
| Bypass flags, FFI, or custom axioms | Static audit rejects `proved =`, `unproved`, `axioms =`, `cc_deps =`, `rust_deps =`, `rattle_join`, `unproved_tests`, `manual` in `algorithms/`, `unsafe`, `#[unconfined]`, `axiom`/`postulate`, and tracked `user.bazelrc`. Full audit asserts every `*.verdict.axioms` is empty. |
| Stale or poisoned AnTT/Bazel caches | PR CI runs cold (`--disk_cache=""`) inside an ephemeral container with zero cross-PR cache sharing. Flaw mutants run in isolated `--output_base` directories. |
| Vacuous specs & `Some CONST` capture | Static audit bans bare `(Some|Ok|Err) CONST` patterns (use `types.CONST`). Each category requires `>= 2` manual-tagged `tests/flaws/` mutants that must fail Bazel verification with exit code `1` (`BUILD_FAILED`). |
| Stack/heap abort vacuity & MIR drift | Per-function `#[total]` plus a 3-layer test pyramid: isolated flaw mutants, exhaustive small-domain differential oracles (`len <= 5` / `0..=100`), and boundary/stress runs (`256`–`4,096` elements, `u64::MAX`). |

## 3. Environment & Windows/WSL2 Native `ext4` Setup

- **Target & CPU:** Linux `x86-64-v3` with **AVX2** (checked via `/proc/cpuinfo`).
- **Memory & Disk:** `>= 32 GiB` RAM + `>= 30 GiB` free disk for one-time `./bootstrap.sh` (4–6 hours on 12 cores); `>= 16 GiB` RAM for daily development using the pre-bootstrapped GHCR container.
- **Root [MODULE.bazel](../MODULE.bazel) requirement:** `rules_rust` reads toolchain settings only from the root module. Our root `MODULE.bazel` pins `rules_rust` `0.74.0`, Rust `nightly/2026-08-15`, `edition = "2024"`, `-Copt-level=3` (prevents AnTT stack overflow), `-Clink-arg=-fuse-ld=bfd`, and `-Clink-arg=-Wl,--build-id=sha1` (required for AnTT cache discrimination), with `local_path_override(module_name = "rattle", path = "/opt/rattle/rattle")`.
- **Windows/WSL2 rule:** Clone and work strictly on WSL2 native `ext4` (e.g., `~/src/rattle-algorithms`). [scripts/doctor.sh](../scripts/doctor.sh) exits with code `2` if `$PWD` sits on `/mnt/*` or a `9p`/`drvfs`/`v9fs`/`fuse.grpcfuse` mount.
- **Toolchain delivery:** Build the immutable image once via [.github/workflows/toolchain-image.yml](../.github/workflows/toolchain-image.yml) (or locally via [scripts/bootstrap-wsl2.sh](../scripts/bootstrap-wsl2.sh)) and pin `@sha256:<digest>` in [.devcontainer/devcontainer.json](../.devcontainer/devcontainer.json) and [.github/workflows/verify.yml](../.github/workflows/verify.yml).

## 4. 1-Page AnTT Symbol Decoder

| Syntax | Meaning in Contracts & Proofs | Pitfall / Note |
|---|---|---|
| `ℕ`, `ℤ` | Natural numbers (`u8`..`u64`, `usize`) and integers (`i8`..`i64`, `isize`). | `ℕ` subtraction `-` saturates at `0`; `ℤ` uses `+ℤ`, `<ℤ`, `pos 1`. |
| `Bool` vs `Type 0` | `bool` values (`true`/`false`) vs logical propositions. | Write `b ≡ true` for a proposition; never use `Bool` directly as a prop. |
| `≡`, `≢` | Propositional equality and inequality (`x ≡ y → ⊥`). | `refl` proves definitional equality. |
| `×` | Logical AND / flat tuple type (`P × Q × R`). | **Flat tuple:** projections are `.0`, `.1`, `.2` (NOT `.1.0`). Built-in; do not import `×`. |
| `⊎` | Logical OR (`inl` / `inr`). | Case-split with `elim h [ inl a ↦ ... \| inr b ↦ ... ]`. |
| `→`, `↔` | Implication / universal quantifier `(x : ℕ) → P x`, and bi-implication. | Built-in `→`, `⊥`, `¬`, `tt`, `absurd`. |
| `x.now` | Value pointed to by `&T` in contracts and invariants. | In loop **measures**, write `now.items` directly (no `.now`). |
| `x.old`, `x.new` | Value of `&mut T` before and after a call (`now.x.old`, `now.args.x.old` in loop invariants). | In loop **measures**, `&mut` is also passed directly (`length now.items - now.i`, NOT `.old`). |
| `get_elem? xs i` | `Option T` indexing (`Some v` or `None`). | Bridges to `get_or` via `get_elem?-eq-get_or xs 0 bound` (omitted from `native.List.elements`). |
| `get_or xs i 0` | Total indexing returning default `0` when `i ≥ length xs`. | Rewrites cleanly with `elements` (`get_or-set_same`, `get_or-take`, `get_or-drop`, `get_or-append`). |
| `set xs i v` | Functional list update emitted by `xs[i] = v`. | A two-write swap emits `set (set list i y) j x`, matching `swap_permutes`. |
| `std.List.Perm` | Multiset/permutation equivalence (`Perm xs ys`). | `use std.List.Perm` exposes `Perm.refl`, `Perm.symm`, `Perm.trans`, `Perm.cons`, `Perm.swap`. |
| `d ∣ n` | Divisibility (`Divides d n`), with `0 ∣ 0` true. | Imported from `Prim.Native.Nat` (NOT `native.Nat`). |
| `Model` + `ghost` | Mathematical projection (`ghost Value`, `ghost StructName`) and type invariant (`ghost inv: { ... }`). | Struct literals omit `ghost` fields; private fields hide invariants across crates unless an accessor adds `ensures`. |
| `Some CONST` | **TRAP:** Binds a fresh local variable `CONST` matching any `Some`. | Always write `Some types.CONST` or explicit equality. |

Example from [algorithms/searching/specs/Lib.antt](../algorithms/searching/specs/Lib.antt#L14-L21):

```antt
abbrev pub Sorted : List ℕ → Type 0
Sorted xs = (i j : ℕ) → i ≤ j → j < length xs → get_or xs i 0 ≤ get_or xs j 0

abbrev pub PartitionedAt : List ℕ → ℕ → ℕ → Type 0
PartitionedAt xs key idx =
    (idx ≤ length xs)
    × ((j : ℕ) → j < idx → get_or xs j 0 < key)
    × ((j : ℕ) → idx ≤ j → j < length xs → key ≤ get_or xs j 0)
```

## 5. 3-Step Contributor Workflow

1. **Iterate fast with `.dev` (no verdict):**
   `bazel run //algorithms/<cat>:rattle_alg_<cat>.dev -- --only <fn> 2>&1 | grep -E '^error|^    goal'`
2. **Prove whole-program verdict and run runtime oracles:**
   `bazel test --disk_cache="" //algorithms/<cat>:rattle_alg_<cat>_test`
3. **Pass the full mechanical audit (static checks, empty axioms, flaw rejection):**
   `bash ./scripts/audit-verdict.sh`
