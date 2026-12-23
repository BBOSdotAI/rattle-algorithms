# `rattle_alg_searching` — Safe-Rattle Searching Algorithms

- **Bazel targets:** `//algorithms/searching:rattle_alg_searching`, `//algorithms/searching:rattle_alg_searching_test`
- **Status:** `verified` *(cold-cache `bazel test` and full `scripts/audit-verdict.sh` passed on a locally bootstrapped toolchain, `build/rattle` sha256 `f33002fb…`; GitHub CI pending the GHCR image — see [CHANGELOG.md](../../CHANGELOG.md))*
- **Source & proofs:** [src/lib.rt](src/lib.rt) · [specs/Lib.antt](specs/Lib.antt) · [proofs/Invariants.antt](proofs/Invariants.antt) · [proofs/Lib.antt](proofs/Lib.antt)

## 1. `find_first` ([src/lib.rt#L5-L18](src/lib.rt#L5-L18))

Linear scan returning the **smallest** index containing `key`, or `None` when absent.

| Plain-English Guarantee | Exact `requires` / `ensures` (AnTT) | Unproved / TCB Caveat |
|---|---|---|
| No precondition; accepts any `&[u64]` slice and `u64` key. | *(none)* | Stack-overflow abort (`SIGTRAP`), AnTT kernel, surface→MIR lowering. |
| If `Some(i)` is returned, `items[i] == key` and no index `j < i` equals `key`. | `ensures hit { (i : ℕ) → result ≡ Some i → specs.IsFirstMatch items.now key i }` ([`NoMatchBefore`](specs/Lib.antt#L8-L9), [`IsFirstMatch`](specs/Lib.antt#L11-L12)) | Runtime `O(n)` complexity and constant-time execution are not proved. |
| If `None` is returned, no index in `items` holds `key`. | `ensures miss { result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key }` | Same TCB as above ([VERIFICATION_AND_SETUP.md](../../docs/VERIFICATION_AND_SETUP.md)). |

- **Complexity target:** Time `O(n)`, Extra Space `O(1)`.
- **Proof notes:** Loop invariant `NoMatchBefore now.items.now now.key now.i` with measure `length now.items - now.i` ([proofs/Invariants.antt#L13-L17](proofs/Invariants.antt#L13-L17)); miss branch closed by `find_first-returns-clause-miss` ([proofs/Lib.antt#L43-L44](proofs/Lib.antt#L43-L44)).

## 2. `is_sorted` ([src/lib.rt#L20-L35](src/lib.rt#L20-L35))

Decides non-decreasing order so callers can discharge `specs.Sorted` at runtime when needed.

| Plain-English Guarantee | Exact `requires` / `ensures` (AnTT) | Unproved / TCB Caveat |
|---|---|---|
| Returns `true` if and only if every pair `i ≤ j < len` satisfies `items[i] ≤ items[j]`. | `ensures { (result ≡ true) ↔ specs.Sorted items.now }` ([`Sorted`](specs/Lib.antt#L14-L15)) | Runtime `O(n)` complexity, stack-overflow abort, AnTT/MIR TCB. |

- **Complexity target:** Time `O(n)`, Extra Space `O(1)`.
- **Proof notes:** Tracks prefix sortedness `1 ≤ i ≤ len` with measure `length now.items - now.i` ([proofs/Invariants.antt#L19-L26](proofs/Invariants.antt#L19-L26)). The early `return false` branch is closed by `unsorted_witness` ([proofs/Lib.antt#L46-L54](proofs/Lib.antt#L46-L54)), which turns the adjacent inversion into a contradiction with `Sorted` ([proofs/Lib.antt#L56-L61](proofs/Lib.antt#L56-L61)).

## 3. `lower_bound` ([src/lib.rt#L37-L53](src/lib.rt#L37-L53))

Half-open binary search `[low, high)` using overflow-safe midpoint `low + (high - low) / 2`.

| Plain-English Guarantee | Exact `requires` / `ensures` (AnTT) | Unproved / TCB Caveat |
|---|---|---|
| Input slice must be sorted in non-decreasing order. | `requires { specs.Sorted items.now }` ([`Sorted`](specs/Lib.antt#L14-L15)) | Caller must prove sortedness (e.g., via `is_sorted` or `SortedVec`). |
| Returns `idx ≤ len` with every element before `idx` strictly `< key` and every element from `idx` onward `≥ key`. | `ensures { specs.PartitionedAt items.now key result }` ([`PartitionedAt`](specs/Lib.antt#L17-L21)) | `O(log n)` step count, stack-overflow abort, AnTT/MIR TCB. |

- **Complexity target:** Time `O(log n)`, Extra Space `O(1)`.
- **Proof notes:** Loop invariant maintains `low ≤ high ≤ len`, strict `< key` left of `low`, and `≥ key` at/right of `high` with measure `now.high - now.low` ([proofs/Invariants.antt#L28-L36](proofs/Invariants.antt#L28-L36)). Preservation is proved by hand per branch (`elim known.if-items-key.branch`) using `lb_left_part` / `lb_right_part` ([proofs/Lib.antt#L63-L101](proofs/Lib.antt#L63-L101)).

## 4. `binary_search` ([src/lib.rt#L55-L67](src/lib.rt#L55-L67))

Thin wrapper over `lower_bound` returning the **smallest** matching index in a sorted slice.

| Plain-English Guarantee | Exact `requires` / `ensures` (AnTT) | Unproved / TCB Caveat |
|---|---|---|
| Input slice must be sorted in non-decreasing order. | `requires { specs.Sorted items.now }` ([`Sorted`](specs/Lib.antt#L14-L15)) | Same TCB as `lower_bound`. |
| `Some(i)` gives the first occurrence of `key`; `None` proves `key` is absent everywhere. | `ensures hit { (i : ℕ) → result ≡ Some i → specs.IsFirstMatch items.now key i }`; `ensures miss { result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key }` ([`IsFirstMatch`](specs/Lib.antt#L11-L12)) | `O(log n)` time bound is not formalized; AnTT/MIR TCB. |

- **Proof notes:** Helper lemmas `partitioned_first_match` ([proofs/Lib.antt#L19-L26](proofs/Lib.antt#L19-L26)) and `partitioned_miss` ([proofs/Lib.antt#L28-L36](proofs/Lib.antt#L28-L36)) bridge flat 3-tuple `PartitionedAt` (`.0`, `.1`, `.2`) via `get_elem?-eq-get_or`.

## Runtime Oracles & Negative Proof Fixtures (`tests/flaws/searching/`)

- **Runtime tests (`#[cfg(test)]`):** Empty, singleton, duplicates, `u64::MAX`, 4,096-element slice, and exhaustive `len <= 5` over `{0, 1, 2, 3}` (`1,365` sequences checked against brute-force oracles).
- **Negative proof mutants (4, `tags = ["manual"]`, must fail AnTT with Bazel exit code `1`):**
  - [`flaw_last_match`](../../tests/flaws/searching/flaw_last_match/src/lib.rt): returns last match instead of smallest (violates `NoMatchBefore`).
  - [`flaw_always_none`](../../tests/flaws/searching/flaw_always_none/src/lib.rt): always returns `None` (violates `ensures miss`).
  - [`flaw_binary_wrong_bound`](../../tests/flaws/searching/flaw_binary_wrong_bound/src/lib.rt): uses `<=` instead of `<` in `lower_bound` (violates `PartitionedAt` left strict `< key`).
  - [`flaw_mid_no_progress`](../../tests/flaws/searching/flaw_mid_no_progress/src/lib.rt): sets `low = mid` without `+ 1` (violates `#[total]` measure decrease).
