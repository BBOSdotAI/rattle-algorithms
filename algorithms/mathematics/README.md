# `rattle_alg_mathematics` — Safe-Rattle Number Theory Algorithms

- **Bazel targets:** `//algorithms/mathematics:rattle_alg_mathematics`, `//algorithms/mathematics:rattle_alg_mathematics_test`
- **Status:** `verified` *(cold-cache `bazel test` and full `scripts/audit-verdict.sh` passed on a locally bootstrapped toolchain, `build/rattle` sha256 `f33002fb…`; GitHub CI pending the GHCR image — see [CHANGELOG.md](../../CHANGELOG.md))*
- **Source & proofs:** [src/lib.rt](src/lib.rt) · [specs/Lib.antt](specs/Lib.antt) · [proofs/Invariants.antt](proofs/Invariants.antt) · [proofs/Lib.antt](proofs/Lib.antt)

## 1. `gcd` ([src/lib.rt#L3-L13](src/lib.rt#L3-L13))

Iterative Euclidean greatest common divisor over unsigned 64-bit integers (`u64` / `ℕ`), following the standard algebraic convention `gcd(0, 0) = 0`, `gcd(a, 0) = a`, and `gcd(0, b) = b`.

| Plain-English Guarantee | Exact `requires` / `ensures` (AnTT) | Unproved / TCB Caveat |
|---|---|---|
| No precondition; accepts all `(a, b) : (u64, u64)` including `(0, 0)` and `(u64::MAX, u64::MAX)`. | *(none)* | Stack-overflow abort (`SIGTRAP`), AnTT kernel, surface→MIR lowering. |
| Result divides both `a` and `b`, and every common divisor `d` of `a` and `b` divides `result`. | `ensures { specs.IsGcd a b result }` ([`Divides`](specs/Lib.antt#L7-L8), [`IsGcd`](specs/Lib.antt#L10-L14)) | `O(log(min(a, b)))` iteration bound and constant-time execution are not proved. |
| Always terminates (`#[total]`) with zero division-by-zero traps (`b != 0` guards `a % b`). | `loop-b-measure = λ now. now.b` ([proofs/Invariants.antt#L16](proofs/Invariants.antt#L16)) | Same TCB as above ([VERIFICATION_AND_SETUP.md](../../docs/VERIFICATION_AND_SETUP.md)). |

- **Complexity target:** Time `O(log(min(a, b)))` modulo steps, Extra Space `O(1)`.
- **Specification notes:** `Divides d n` wraps `Prim.Native.Nat`'s divisibility relation `d ∣ n` (so `0 ∣ 0` holds and `gcd(0, 0) = 0` is uniquely characterized).
- **Proof notes:** Loop invariant preserves common divisors `(Divides d now.a × Divides d now.b) ↔ (Divides d now.args.a × Divides d now.args.b)` ([proofs/Invariants.antt#L14-L15](proofs/Invariants.antt#L14-L15)). Helper lemmas `gcd_zero_right` ([proofs/Lib.antt#L13-L14](proofs/Lib.antt#L13-L14)) and `euclid_divisors_iff` ([proofs/Lib.antt#L16-L20](proofs/Lib.antt#L16-L20)) discharge termination and preservation via `dvd-mod_iff`, `dvd-zero`, `dvd_refl`, and `mod-lt`.

## Runtime Oracles & Negative Proof Fixtures (`tests/flaws/mathematics/`)

- **Runtime tests (`#[cfg(test)]`):**
  - Zero conventions `(0, 0)`, `(42, 0)`, `(0, 42)` and `u64::MAX` boundaries.
  - Consecutive Fibonacci worst-case pair `(F_92, F_93) = (7540113804746346429, 12200160415121876738)` maximizing Euclidean steps within `u64`.
  - Exhaustive differential check across all `10,201` pairs `(a, b)` in `0..=100` against a brute-force divisor scan.
- **Negative proof mutants (2, `tags = ["manual"]`, must fail AnTT with Bazel exit code `1`):**
  - [`flaw_gcd_returns_one`](../../tests/flaws/mathematics/flaw_gcd_returns_one/src/lib.rt): always returns `1` (violates greatestness, including `Divides 0 1` at `(0, 0)`).
  - [`flaw_gcd_zero_convention`](../../tests/flaws/mathematics/flaw_gcd_zero_convention/src/lib.rt): returns `1` on `(0, 0)` (violates `Divides 0 1` under `IsGcd 0 0 1`).
