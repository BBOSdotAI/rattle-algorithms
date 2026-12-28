<div align="center">

# Rattle Algorithms

**Algorithms you can prove.**

Classic algorithms and data structures in 100% safe [Rattle](https://github.com/anthropics/rattle),<br>
each with a machine-checked proof that it does what its contract says, for every input.

[![Verify](https://github.com/BBOSdotAI/rattle-algorithms/actions/workflows/verify.yml/badge.svg)](https://github.com/BBOSdotAI/rattle-algorithms/actions/workflows/verify.yml)
[![License: MIT OR Apache-2.0](https://img.shields.io/badge/license-MIT%20OR%20Apache--2.0-blue.svg)](#license)
[![Rattle @ 3237c149](https://img.shields.io/badge/rattle-3237c149-orange.svg)](https://github.com/anthropics/rattle/commit/3237c1496bb7566637d2bacf51c67d8c984d4e56)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

</div>

> An independent community project, not affiliated with or endorsed by Anthropic PBC.

**[Watch the algorithms run, invariant by invariant](https://bbosdotai.github.io/rattle-algorithms/)**, including the broken mutants.

## A taste

This is ordinary-looking Rust with a contract attached:

```rust
#[total]
pub fn lower_bound(items: &[u64], key: u64) -> usize
    requires { specs.Sorted items.now }
    ensures { specs.PartitionedAt items.now key result }
{
    let mut low = 0;
    let mut high = items.len();
    while low < high {
        let mid = low + (high - low) / 2;
        if items[mid] < key {
            low = mid + 1;
        } else {
            high = mid;
        }
    }
    low
}
```

In English: **given a sorted slice**, the result splits it so that everything before it is `< key` and everything from it on is `>= key`. `#[total]` means it also always terminates without panicking (stack and heap exhaustion [excluded](#what-a-proof-does-not-cover)).

Change `<` to `<=` and the proof is rejected. That exact mutant lives in [tests/flaws/](tests/flaws/searching/flaw_binary_wrong_bound/src/lib.rt).

## How it is checked

```mermaid
flowchart LR
    src["src/lib.rt<br/>safe Rattle"] --> test["rattle_test<br/>whole-program verdict"]
    specs["specs/<br/>what must be true"] --> test
    proofs["proofs/<br/>why it is true"] --> test
    test --> audit["audit-verdict.sh<br/>no axioms, no bypass flags"]
    flaws["tests/flaws/<br/>broken on purpose"] -- must be rejected --> audit
    audit --> ci["CI, cold cache"]
```

Every category also runs exhaustive small-input tests against a brute-force oracle, so a wrong specification has a chance to show itself.

## Catalog

| Algorithm | What is proved | Read more |
|---|---|---|
| `find_first` | Returns the **smallest** index holding the key; `None` means it is absent. | [card](algorithms/searching/README.md) · [proofs](algorithms/searching/proofs/Lib.antt) |
| `is_sorted` | `true` exactly when the slice is sorted. | [card](algorithms/searching/README.md) · [proofs](algorithms/searching/proofs/Lib.antt) |
| `lower_bound`, `binary_search` | On sorted input: the partition point, and the first occurrence or proof of absence. | [card](algorithms/searching/README.md) · [proofs](algorithms/searching/proofs/Lib.antt) |
| `gcd` | Divides both inputs, and every common divisor divides it. | [card](algorithms/mathematics/README.md) · [proofs](algorithms/mathematics/proofs/Lib.antt) |
| `insertion_sort` | Output is sorted **and** a permutation of the input. | [card](algorithms/sorting/README.md) · [proofs](algorithms/sorting/proofs/Lib.antt) |
| `SortedVec` | Stays sorted by a type invariant; `insert` adds exactly the given element. | [card](algorithms/data_structures/README.md) · [proofs](algorithms/data_structures/proofs/Lib.antt) |

Each card states the guarantee in plain English next to the exact AnTT clause, and lists what is not proved. Status terms are defined in the [verification policy](docs/VERIFICATION_AND_SETUP.md).

## Quickstart

You need x86-64 Linux with AVX2 and at least 16 GiB of RAM. On Windows, use WSL2 and clone onto its own `ext4` disk (never `/mnt/c` or `/mnt/d`).

The prebuilt toolchain image saves a 4 to 6 hour compiler bootstrap:

```bash
git clone https://github.com/BBOSdotAI/rattle-algorithms && cd rattle-algorithms
docker run --rm -it -v "$PWD:/workspace" -w /workspace \
  ghcr.io/bbosdotai/rattle-toolchain:3237c149 bash
```

Then, inside the container:

```bash
bash ./scripts/doctor.sh                        # check the environment
bazel test --disk_cache="" //algorithms/...     # check every proof (about 10 minutes on 4 CPUs)
bash ./scripts/audit-verdict.sh                 # full soundness audit (over an hour)
```

VS Code users can instead reopen the folder in the [dev container](.devcontainer/devcontainer.json). To build the toolchain yourself (32 GiB of RAM), run `bash ./scripts/bootstrap-wsl2.sh`.

## Roadmap

`v0.1.0` covers the four safe-Rattle proof idioms: loop invariants, termination measures, `&mut` permutation proofs, and `Model` + `ghost` type invariants. Next candidates:

- `merge_sort`, `extended_gcd`
- `RingBuffer`, `BinaryHeap`, Union-Find
- KMP, graph algorithms, generic `T: Ord` versions

Upstream's `rattle/library/core` already has production-grade searching and sorting over raw pointers and generic comparators. This repository aims at something else: short, self-contained proofs that are easy to learn from.

## What a proof does not cover

Rattle and AnTT are **unaudited, unmaintained research previews**. `verified` here does not certify:

- running time or constant-time behaviour;
- freedom from stack overflow or out-of-memory aborts;
- the correctness of the AnTT kernel, Rattle's compiler front end, Bazel, or your hardware.

Do not treat this code as security-audited or production-certified.

## Contributing

New algorithms, better proofs and clearer explanations are all welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md). If you use an AI coding agent, point it at [AGENTS.md](AGENTS.md) and the [proof cookbook](.agents/skills/rattle-algo/SKILL.md).

## License

Licensed under either of [Apache License 2.0](LICENSE-APACHE) or the [MIT license](LICENSE-MIT), at your option. Third-party notices are in [NOTICE](NOTICE).
