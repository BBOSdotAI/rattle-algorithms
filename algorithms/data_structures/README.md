# `rattle_alg_data_structures` — Safe-Rattle `Model` + `ghost` Data Structures

- **Bazel targets:** `//algorithms/data_structures:rattle_alg_data_structures`, `//algorithms/data_structures:rattle_alg_data_structures_test`
- **Crate dependencies:** `//algorithms/searching:rattle_alg_searching`, `@rattle//library/std`
- **Status:** `verified` *(cold-cache `bazel test` and full `scripts/audit-verdict.sh` passed on a locally bootstrapped toolchain, `build/rattle` sha256 `f33002fb…`; GitHub CI pending the GHCR image — see [CHANGELOG.md](../../CHANGELOG.md))*
- **Source & proofs:** [src/lib.rt](src/lib.rt) · [specs/Lib.antt](specs/Lib.antt) · [proofs/Invariants.antt](proofs/Invariants.antt) · [proofs/Lib.antt](proofs/Lib.antt)

## 1. `SortedVec` ([src/lib.rt#L9-L67](src/lib.rt#L9-L67))

A safe wrapper around `Vec<u64>` carrying an intrinsic `ghost sorted: { specs.Sorted values }` invariant and an `impl Model for SortedVec` exposing its mathematical `List ℕ` view. Because `specs/Lib.antt` re-exports `Sorted`, `PartitionedAt`, and `IsFirstMatch` directly from `Rattle.rattle_alg_searching.specs` ([specs/Lib.antt#L1](specs/Lib.antt#L1)), `SortedVec` composes directly with `rattle_alg_searching::{lower_bound, binary_search}` with **zero runtime sortedness checks** and exposes no `&mut Vec<u64>` accessor.

| Operation & Plain-English Guarantee | Exact `requires` / `ensures` (AnTT) | Unproved / TCB Caveat |
|---|---|---|
| **Type invariant & Model** ([`SortedVec`](src/lib.rt#L9-L19)): every value is always sorted and modeled as its underlying `List ℕ`; linear-safe via `#[derive(Drop)] #[total]`. | `ghost sorted: { specs.Sorted values }`; `ghost Value = { List ℕ }`; `ghost SortedVec = { λ values. values }` ([`specs/Lib.antt#L1`](specs/Lib.antt#L1)) | Heap OOM or stack-overflow abort, AnTT kernel, surface→MIR lowering. |
| **`new()`** ([src/lib.rt#L22-L27](src/lib.rt#L22-L27)): constructs an empty `SortedVec`. | `ensures { result ≡ [] }` | Same TCB as above ([VERIFICATION_AND_SETUP.md](../../docs/VERIFICATION_AND_SETUP.md)). |
| **`len(&self)`** ([src/lib.rt#L29-L34](src/lib.rt#L29-L34)) & **`is_empty(&self)`** ([src/lib.rt#L36-L41](src/lib.rt#L36-L41)): return exact element count and emptiness. | `ensures { result ≡ length self.now }`; `ensures { result ≡ eqb (length self.now) 0 }` | Same TCB as above. |
| **`as_slice(&self)`** ([src/lib.rt#L43-L49](src/lib.rt#L43-L49)): lends the underlying slice and exposes sortedness across crate boundaries. | `ensures slice { result.now ≡ self.now }`; `ensures sorted { specs.Sorted result.now }` | `O(1)` time is not formalized; AnTT/MIR TCB. |
| **`contains_index(&self, key)`** ([src/lib.rt#L51-L57](src/lib.rt#L51-L57)): delegates to `binary_search` returning the first matching index or `None`. | `ensures hit { (i : ℕ) → result ≡ Some i → specs.IsFirstMatch self.now key i }`; `ensures miss { result ≡ None → (i : ℕ) → item_at self.now i ≢ Some key }` | `O(log n)` time bound is not formalized; AnTT/MIR TCB. |
| **`insert(&mut self, value)`** ([src/lib.rt#L59-L66](src/lib.rt#L59-L66)): finds `lower_bound`, inserts `value`, restores `ghost sorted`, grows length by 1, and preserves multiset. | `ensures perm { Perm (value ∷ self.old) self.new }`; `ensures len { length self.new ≡ length self.old + 1 }` (+ restored `ghost sorted`) | Heap OOM abort on `Vec` growth and `O(n)` shift cost are not proved. |

- **Complexity targets:** `new`/`len`/`is_empty`/`as_slice` `O(1)`; `contains_index` `O(log n)`; `insert` `O(n)` shift.
- **Proof notes:** Upstream `alloc`'s total `Vec::insert` provides `self.new ≡ take idx self.old ++ value ∷ drop idx self.old`. Helper lemma `perm_insert_at` ([proofs/Lib.antt#L16-L20](proofs/Lib.antt#L16-L20)) discharges `Perm` in 2 lines via `Perm.symm`, `subst`, `take-append-drop`, and `perm_middle`; `sorted_insert_at` ([proofs/Lib.antt#L22-L32](proofs/Lib.antt#L22-L32)) restores `Sorted` across all 6 `(i, j)` cases relative to `idx`.

## Runtime Oracles & Negative Proof Fixtures (`tests/flaws/data_structures/`)

- **Runtime tests (`#[cfg(test)]`):**
  - Empty, duplicates, and `u64::MAX` / `0` boundaries.
  - 256-element descending insertion test checking exact order and `contains_index` hit/miss.
  - Exhaustive differential oracle over all `1,365` insertion sequences (`len <= 5` over `{0, 1, 2, 3}`), verifying sortedness, multiset preservation, and `contains_index(key)` vs linear scan for `key` in `0..=4`.
- **Negative proof mutants (2, `tags = ["manual"]`, must fail AnTT with Bazel exit code `1`):**
  - [`flaw_broken_invariant`](../../tests/flaws/data_structures/flaw_broken_invariant/src/lib.rt): calls `self.values.push(value)` directly (satisfies `Perm` and `len`, rejected on `ghost sorted`).
  - [`flaw_duplicate_drop`](../../tests/flaws/data_structures/flaw_duplicate_drop/src/lib.rt): skips inserting duplicates (preserves `ghost sorted`, rejected on `Perm` and `len`).
