---
name: rattle-algo
description: Author, prove, and audit safe-Rattle algorithms and AnTT proofs in rattle-algorithms (pinned to anthropics/rattle @ 3237c1496bb7566637d2bacf51c67d8c984d4e56).
---

# Rattle-Algo Proof Synthesis Skill

Use this skill whenever adding or modifying crates under `algorithms/` or negative proof fixtures under `tests/flaws/`.

## 1. Verified Crate Templates

### `BUILD.bazel` (Algorithm Crate)

```python
load("@rattle//bazel:rules.bzl", "rattle_library", "rattle_test")

rattle_library(
    name = "rattle_alg_<category>",
    visibility = ["//visibility:public"],
    deps = ["@rattle//library/std"],
)

rattle_test(
    name = "rattle_alg_<category>_test",
    size = "small",
    crate = ":rattle_alg_<category>",
)
```

For `tests/flaws/<category>/<flaw_slug>/BUILD.bazel`, add `tags = ["manual"]` to **both** `rattle_library` and `rattle_test`, and use a globally unique name (`flaw_<cat>_<slug>`).

### `src/lib.rt` Header

```rust
#![targets("x86_64-linux")]

ghost { from native.List use get_elem? as item_at };
ghost { from std.List use Perm };
```

Annotate every `pub fn` (free functions and methods) with `#[total]` rather than crate-wide `#![total]` so `#[cfg(test)]` functions stay clean without needing test loop invariants.

### `proofs/Invariants.antt` & `proofs/Lib.antt` Headers

```antt
from RattleGenerated.Prelude use ThisTarget
mod invariants ⦃this_target : ThisTarget⦄ where
```

```antt
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where
```

## 2. Critical Upstream Gotchas (`3237c1496bb`)

1. **Built-in AnTT tokens:** `×`, `→`, `⊥`, `¬`, `tt`, and `absurd` are built-in. Never import `×`.
2. **Flat tuple projections:** `P × Q × R` is a **flat** 3-tuple: use `.0`, `.1`, `.2` (NOT `.1.0` / `.1.1`).
3. **Divisibility `◌∣◌`:** Lives in `Prim.Native.Nat`, NOT `native.Nat`:
   `from Prim.Native.Nat use suc, zero, ◌∣◌`
4. **`get_elem?` vs `get_or` bridge:** `native.List.elements` intentionally omits `get_elem?-eq-get_or`. Always specialize it explicitly at the list and default `0`:
   ```antt
   let bound : i < length xs = grind (...) in
   let eq_i : get_elem? xs i ≡ Some (get_or xs i 0) = get_elem?-eq-get_or xs 0 bound in
   ```
5. **Loop measures vs loop invariants on `&` and `&mut`:**
   - In `loop-*` **invariants**, `&T` uses `now.x.now` and `&mut T` uses `now.x.old` / `now.args.x.old`.
   - In `loop-*-measure`, Rattle passes the current value **directly** for both `&` and `&mut`:
     `loop-i-measure = λ now. length now.items - now.i;` (NEVER `now.items.old`!).
   - Loop names come from the first variable tested by the loop's first exit (`loop-i`, `loop-low`, `loop-b`, `loop-j`).
6. **`Perm` and in-place swaps:**
   - Import `swap_permutes` from `Rattle.core.specs.Lemmas.Unsafe.Elements`, `Perm` from `std.List`, and `use std.List.Perm` (`Perm.refl`, `Perm.symm`, `Perm.trans`, `Perm.cons`, `Perm.swap`).
   - A 4-line safe swap (`let left = items[j - 1]; let right = items[j]; items[j - 1] = right; items[j] = left;`) emits `set (set list (j - 1) right) j left`, matching `swap_permutes` without `slice::swap`'s panic obligation.
   - Inserting at `idx` (`take idx xs ++ value ∷ drop idx xs`) proves `Perm (value ∷ xs) ...` in 2 lines via `Perm.symm`, `subst` (`std.Path`), `take-append-drop` (`native.List`), and `perm_middle` (`std.List`).
7. **`Model` + `ghost` invariants:**
   - Non-`Copy` structs are linear by default; add `#[derive(Drop)]` and `#[total]` on the struct.
   - `impl Model` uses `ghost Value = { ... };` and `ghost StructName = { λ field. ... };` (NOT `type Value` / `model`).
   - Struct literals omit `ghost` fields (`SortedVec { values: Vec::new() }`); the compiler emits the invariant proof goal automatically.
   - Private fields hide `ghost` invariants across crate boundaries; expose them on accessors (e.g., `SortedVec::as_slice` adds `ensures sorted { specs.Sorted result.now }`).
   - Re-export cross-crate specs (`pub from Rattle.rattle_alg_searching.specs use Sorted`) so predicates are definitionally identical (`refl`).
8. **`#[cfg(test)]` proof obligations:**
   - Rattle still checks arithmetic overflow/underflow and slice bounds inside `#[test]` functions without user invariants.
   - Guard `if items.len() < 2 { return true; }` before `items.len() - 1`.
   - Use constant lookup arrays (`let totals = [1usize, 4, 16, 64, 256, 1024];`) instead of multiplying loop variables (`total *= 4`).
   - Use `count = count.saturating_add(1)` for frequency counters and `let slice = v.as_slice(); slice[i]` after `assert_eq!(v.len(), N)`.
9. **Reserved words and constructor names (seen in live builds):**
   - `data` is reserved in AnTT, so it cannot name a struct field that a `ghost` clause mentions (use `values`).
   - Binder names must not shadow constructors: `pos` is `ℤ`'s constructor, so `λ pos.` or a parameter named `pos` fails. Pattern constructors such as `inl`/`inr` must be imported.
10. **Writing goals by hand when `default_tactic` stalls:**
   - Copy the goal name from the build error (`<fn>-loop-low-preserved-goal`) and import it from `Rattle.<crate>.crate.needs`.
   - Facts live on `known` (`known.loop-low.invariant`, `known.mid.is`, `known.element-items.is`, `known.requires`).
   - Split a branch with `elim known.<if-name>.branch [ | inl way ↦ ... | inr way ↦ ... ]`; branch facts live on `way` (`way.low-is`, `way.if-items-key.is`).
   - Rewrite a goal through `x.result ≡ ...` facts with `rw (way.low-is, way.high-is) (proof)`, then give the invariant as a flat tuple.
   - Get bounds from `get_elem? xs i ≡ Some v` with `at_bound` (`Rattle.core.specs.Lemmas.Unsafe.Elements`).

## 3. Fast Proof & Audit Loop

```bash
# 1. Inspect open goals and known.* facts for one function (NO verdict)
bazel run //algorithms/<cat>:rattle_alg_<cat>.dev -- --only <fn> 2>&1 | grep -E '^error|^    goal'

# 2. Link whole-program verified test binary and run exhaustive oracles
bazel test --disk_cache="" //algorithms/<cat>:rattle_alg_<cat>_test

# 3. Full mechanical soundness audit (static rules + empty axioms + isolated flaw rejection)
bash ./scripts/audit-verdict.sh
```

## 4. Designing Targeted `tests/flaws/` Mutants

Each flaw fixture must fail **strictly** on the broken contract clause—not on a missing import, typo, or broken measure/invariant unrelated to the mutant:

- Give valid `proofs/Invariants.antt` and helper lemmas for every clause that *should* still hold.
- Break exactly one postcondition or invariant (e.g., `flaw_zero_fill` satisfies `Sorted` and breaks `Perm`; `flaw_unsorted_tail` satisfies `Perm` and breaks `Sorted`; `flaw_broken_invariant` satisfies `Perm`/`len` and breaks `ghost sorted`).
- Verify `scripts/audit-verdict.sh` observes Bazel exit code `1` (`BUILD_FAILED`) in an isolated `--output_base`.
