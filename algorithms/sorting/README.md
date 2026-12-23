# `rattle_alg_sorting` — Safe-Rattle Sorting Algorithms

- **Bazel targets:** `//algorithms/sorting:rattle_alg_sorting`, `//algorithms/sorting:rattle_alg_sorting_test`
- **Status:** `verified` *(cold-cache `bazel test` and full `scripts/audit-verdict.sh` passed on a locally bootstrapped toolchain, `build/rattle` sha256 `f33002fb…`; GitHub CI pending the GHCR image — see [CHANGELOG.md](../../CHANGELOG.md))*
- **Source & proofs:** [src/lib.rt](src/lib.rt) · [specs/Lib.antt](specs/Lib.antt) · [proofs/Invariants.antt](proofs/Invariants.antt) · [proofs/Lib.antt](proofs/Lib.antt)

## 1. `insertion_sort` ([src/lib.rt#L5-L25](src/lib.rt#L5-L25))

In-place, zero-`unsafe` insertion sort over `&mut [u64]` proving both non-decreasing output order and exact multiset preservation via `std.List.Perm`.

| Plain-English Guarantee | Exact `requires` / `ensures` (AnTT) | Unproved / TCB Caveat |
|---|---|---|
| No precondition; accepts any `&mut [u64]` slice (including empty and singleton slices). | *(none)* | Stack-overflow abort (`SIGTRAP`), AnTT kernel, surface→MIR lowering. |
| Final slice is sorted in non-decreasing order (`i ≤ j < len ⇒ items[i] ≤ items[j]`). | `ensures sorted { specs.Sorted items.new }` ([`Sorted`](specs/Lib.antt#L8-L9)) | Stability and `O(n)`/`O(n²)` runtime bounds are not proved. |
| Final slice is a permutation of the original input (no elements dropped, duplicated, or zeroed). | `ensures perm { Perm items.old items.new }` (`std.List.Perm`) | Same TCB as above ([VERIFICATION_AND_SETUP.md](../../docs/VERIFICATION_AND_SETUP.md)). |

- **Complexity target:** Best `O(n)`, Worst `O(n²)`, Extra Space `O(1)` in-place.
- **Proof notes:**
  - Uses a 4-line safe adjacent swap (`left = items[j - 1]; right = items[j]; items[j - 1] = right; items[j] = left;`) emitting `set (set list (j - 1) right) j left`, which matches `Rattle.core.specs.Lemmas.Unsafe.Elements.swap_permutes` directly via `perm_after_swap` ([proofs/Lib.antt#L18-L23](proofs/Lib.antt#L18-L23)) without `slice::swap`'s panic obligation.
  - Outer loop maintains `PrefixSorted` ([specs/Lib.antt#L11-L12](specs/Lib.antt#L11-L12)) + `Perm` with measure `length now.items - now.i` ([proofs/Invariants.antt#L15-L21](proofs/Invariants.antt#L15-L21)); inner loop maintains the 2-clause `PrefixSortedExceptAt` invariant ([specs/Lib.antt#L15-L18](specs/Lib.antt#L15-L18)) with measure `now.j` ([proofs/Invariants.antt#L22-L29](proofs/Invariants.antt#L22-L29)).
  - Helper lemmas `prefix_sorted_except_entry`, `prefix_sorted_except_swap` (explicitly bridging `get_elem?` and `get_or` via `get_elem?-eq-get_or xs 0`), and `prefix_sorted_after_inner` ([proofs/Lib.antt#L28-L57](proofs/Lib.antt#L28-L57)) discharge all inner/outer transitions.
  - Loop preservation is proved by hand: `insertion_sort-loop-j-preserved` rewrites `j - 1` and applies the swap lemmas; `insertion_sort-loop-i-preserved` splits the inner-loop exit (`j = 0` or `items[j - 1] ≤ items[j]`) with `adjacent_ordered` ([proofs/Lib.antt#L65-L104](proofs/Lib.antt#L65-L104)).

## Runtime Oracles & Negative Proof Fixtures (`tests/flaws/sorting/`)

- **Runtime tests (`#[cfg(test)]`):**
  - Empty, singleton, duplicates, and `u64::MAX` / `0` boundaries.
  - Reverse-sorted 256-element stress test verifying exact output `0..256`.
  - Exhaustive differential oracle over all `1,365` sequences of `len <= 5` over `{0, 1, 2, 3}` verifying sortedness and exact multiset equality.
- **Negative proof mutants (2, `tags = ["manual"]`, must fail AnTT with Bazel exit code `1`):**
  - [`flaw_zero_fill`](../../tests/flaws/sorting/flaw_zero_fill/src/lib.rt): overwrites every element with `0` (satisfies `Sorted`, rejected on `Perm items.old items.new`).
  - [`flaw_unsorted_tail`](../../tests/flaws/sorting/flaw_unsorted_tail/src/lib.rt): stops outer loop at `i + 1 < items.len()` leaving the last element unsorted (satisfies `Perm`, rejected on `Sorted items.new`).
