# AGENTS.md

Instructions for AI coding agents (Claude Code, Codex, Gemini, Antigravity) working in `rattle-algorithms`.

## 1. Repository Ground Rules

- **Pinned upstream:** `anthropics/rattle` @ `3237c1496bb7566637d2bacf51c67d8c984d4e56` (`x86-64-v3` Linux, AVX2). Never invent Rattle/AnTT syntax or Bazel rule attributes without verifying against commit `3237c1496bb`.
- **WSL2 / Linux path rule:** Run Bazel and verification only on native Linux `ext4`. Never run Bazel builds inside `/mnt/c/` or `/mnt/d/` (blocked by `scripts/doctor.sh`).
- **Formatting & size:** Keep every individual source, spec, proof, script, and doc file under **200 lines**, encoded as UTF-8 without BOM with LF (`\n`) line endings.
- **No tracked `user.bazelrc`:** Never commit `user.bazelrc` (rejected by `scripts/audit-static.sh`).
- **Detailed proof cookbook:** Read [.agents/skills/rattle-algo/SKILL.md](.agents/skills/rattle-algo/SKILL.md) before authoring or editing any `.rt`, `.antt`, or `BUILD.bazel` file.

## 2. Mandatory Crate Skeleton (`algorithms/<category>/`)

Every algorithm category crate must contain all six files:

```text
algorithms/<category>/
├── BUILD.bazel              # rattle_library(name="rattle_alg_<cat>") + paired rattle_test
├── README.md                # 3-column English <-> AnTT Contract Cards + flaw summary
├── src/lib.rt               # #![targets("x86_64-linux")], per-fn #[total], zero unsafe
├── specs/Lib.antt           # abbrev pub specifications (specs.NAME)
└── proofs/
    ├── Invariants.antt      # mod invariants ⦃this_target : ThisTarget⦄ where
    └── Lib.antt             # mod proofs ⦃this_target : ThisTarget⦄ where + pub ruleset default_tactic
```

- **Global target name uniqueness:** Every Bazel target (`rattle_library` and `rattle_test`) across `algorithms/` and `tests/flaws/` must have a globally unique `name` (`rattle_alg_<category>` / `rattle_alg_<category>_test` or `flaw_<cat>_<slug>` / `flaw_<cat>_<slug>_test`).
- **Mandatory flaw coverage:** Every category under `algorithms/<category>/` must have `>= 2` negative proof fixtures under `tests/flaws/<category>/<flaw_slug>/`, each with `tags = ["manual"]` and a paired `rattle_test`.

## 3. Standard Proof-Synthesis Workflow

1. **Lock specs first:** Write `specs/Lib.antt` (`abbrev pub`) and `.rt` signatures (`requires`/`ensures`). Never weaken a specification to make a proof pass.
2. **Write invariants & measures next:** Populate `proofs/Invariants.antt` (`loop-*`, `loop-*-measure`, `<fn>-size`) before touching `proofs/Lib.antt`.
3. **Iterate with `.dev` (fast feedback, NO verdict):**
   ```bash
   bazel run //algorithms/<cat>:rattle_alg_<cat>.dev -- --only <fn> 2>&1 | grep -E '^error|^    goal'
   ```
   Copy exact `known.*` field names from `.dev` output instead of guessing.
4. **Keep `default_tactic` minimal:** Add targeted helper lemmas above `pub ruleset default_tactic`. When `grind` hits case-split limits, factor out typed helper lemmas or `grind_qf only (...)` steps.
5. **Prove whole-program soundness & run oracles:**
   ```bash
   bazel test --disk_cache="" //algorithms/<cat>:rattle_alg_<cat>_test
   ```
6. **Run the mechanical soundness gate before finishing:**
   ```bash
   bash ./scripts/audit-verdict.sh
   # Or, when /opt/rattle is not bootstrapped in the current environment:
   bash ./scripts/audit-verdict.sh --static-only
   ```

## 4. Hard Prohibitions (Mechanically Enforced)

Never introduce any of the following in `algorithms/`:

- `proved =`, `unproved`, `unproved_tests`, `axioms =`, `cc_deps =`, `rust_deps =`, `rattle_join`, or `tags = ["manual"]` in `BUILD.bazel`.
- `unsafe`, `#[unconfined]`, `#![unconfined]`, or any `pub fn` missing `#[total]`.
- Custom `axiom` or `postulate` declarations in `.antt` files.
- Bare uppercase constructor constant patterns (`Some LIMIT`, `Ok MAX`, `Err CODE`) — always use `types.CONST`.
- Non-`@rattle//bazel:rules.bzl` `load()` calls in `algorithms/*/BUILD.bazel`.

## 5. Honest Verification Reporting

- Never claim an algorithm is `verified` from `.dev` output, an unlinked `bazel build`, or `--static-only` checks.
- An algorithm may only be marked `verified` after cold-cache `bazel test --disk_cache="" //algorithms/...` AND full `bash ./scripts/audit-verdict.sh` pass with empty `*.verdict.axioms` and all `tests/flaws/` mutants failing with Bazel exit code `1`.
- If a proof goal cannot be discharged honestly, stop and report: the exact failing command, the open goal, available `known.*` facts, and whether the blocker is spec, invariant, lemma, or upstream toolchain.

## 6. Key References

- [README.md](README.md) — Catalog status table and 5-minute container/WSL2 quickstart.
- [docs/VERIFICATION_AND_SETUP.md](docs/VERIFICATION_AND_SETUP.md) — Verification policy, `THREAT_MODEL.md` gates, and 1-page AnTT Symbol Decoder.
- [.agents/skills/rattle-algo/SKILL.md](.agents/skills/rattle-algo/SKILL.md) — Verified Rattle/AnTT idioms and gotchas for commit `3237c1496bb`.
- [scripts/audit-static.sh](scripts/audit-static.sh) & [scripts/audit-verdict.sh](scripts/audit-verdict.sh) — Mechanical CI gates.
