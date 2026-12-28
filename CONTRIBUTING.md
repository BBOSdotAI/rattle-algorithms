# Contributing

Thanks for helping. A contribution can be a new algorithm, a simpler proof, a new flaw mutant, or a clearer explanation.

## Before you start

- For a new algorithm or data structure, open an issue first so two people do not prove the same thing.
- Set up the toolchain with the [Quickstart](README.md#quickstart). Run Bazel only on a native Linux filesystem.
- Rattle is pinned to `anthropics/rattle` @ `3237c1496bb7566637d2bacf51c67d8c984d4e56`. Check syntax against that commit.

## Layout of a category

Each `algorithms/<category>/` holds:

```text
BUILD.bazel              rattle_library + paired rattle_test
README.md                contract cards: plain English <-> AnTT
src/lib.rt               safe Rattle code and runtime tests
specs/Lib.antt           what must be true
proofs/Invariants.antt   loop invariants and measures
proofs/Lib.antt          lemmas and the default tactic
```

Every category also needs at least two mutants under `tests/flaws/<category>/<flaw_name>/`: a deliberately broken version that the proof must reject.

## Workflow

1. Write the specification and signatures first. Never weaken a specification to make a proof pass.
2. Write invariants and measures.
3. Iterate quickly (this gives **no** verdict):
   ```bash
   bazel run //algorithms/<cat>:rattle_alg_<cat>.dev -- --only <fn>
   ```
4. Get the real verdict:
   ```bash
   bazel test --disk_cache="" //algorithms/<cat>:rattle_alg_<cat>_test
   ```
5. Run the audit:
   ```bash
   bash ./scripts/audit-verdict.sh
   ```
   Without a toolchain, `--static-only` checks the rules but not the proofs.

Check that each new mutant is rejected **because of its bug**: with the bug fixed, the same proof should pass.

## Hard rules

The audit enforces most of these:

- No `unsafe`, `#[unconfined]`, `axiom` or `postulate`. Every `pub fn` has `#[total]`.
- No `proved =`, `unproved`, `axioms =`, `cc_deps =` or `rust_deps =` in Bazel files.
- Bazel target names are unique across the repository.
- Source, proof and doc files stay under 200 lines, UTF-8 without BOM, LF endings.
- Never commit `user.bazelrc`.

The full list is in [AGENTS.md](AGENTS.md).

## The website

[site/](site/) is a Vite and React app. `npm ci`, then `npm run dev`, `npm test` and `npm run build`. Its visualizers re-enact each function in TypeScript: when you change a `.rt` file or a mutant, update the matching file in `site/src/traces/`. It follows the [88OS design guideline](https://branding.88os.ai/en/docs).

## Pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `docs:`, `test:`, `ci:`).
- CI checks every proof and mutant from a cold cache. A full run takes more than an hour, so run the checks locally first.
- If you are stuck on a goal, open a draft pull request with the failing command and the open goal. That is a useful contribution too.

## License of contributions

Unless you explicitly state otherwise, any contribution you intentionally submit for inclusion in this project, as defined in the Apache-2.0 license, is dual licensed under [MIT](LICENSE-MIT) OR [Apache-2.0](LICENSE-APACHE), without any additional terms or conditions.
