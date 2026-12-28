import { describe, expect, it } from 'vitest'
import { algorithms, type Algorithm } from '../catalog'
import { extractFn } from '../rust-source'
import type { Input, Run } from './types'

// Every slice of length <= 4 over 0..3, with every key in 0..4.
function inputs(algorithm: Algorithm): Input[] {
  if (algorithm.fields.includes('ab')) {
    return Array.from({ length: 13 * 13 }, (_, n) => ({ items: [], key: 0, a: n % 13, b: Math.floor(n / 13) }))
  }
  const out: Input[] = []
  for (let len = 0; len <= 4; len += 1) {
    for (let code = 0; code < 4 ** len; code += 1) {
      const items = Array.from({ length: len }, (_, i) => Math.floor(code / 4 ** i) % 4)
      if (algorithm.sortedInput) items.sort((a, b) => a - b)
      for (let key = 0; key <= 4; key += 1) out.push({ items, key, a: 0, b: 0 })
    }
  }
  return out
}

const broken = (run: Run, input: Input) => run(input).flatMap((s) => s.checks).filter((c) => !c.ok)

function expectLinesExist(run: Run, source: string, fn: string, all: Input[]) {
  const lines = new Set(extractFn(source, fn).map((l) => l.trim()))
  const used = new Set(all.flatMap((input) => run(input).map((s) => s.at)))
  expect([...used].filter((at) => !lines.has(at))).toEqual([])
}

describe.each(algorithms)('$name', (algorithm) => {
  const all = inputs(algorithm)

  it('keeps every invariant and contract on all small inputs', () => {
    expect(all.flatMap((input) => broken(algorithm.run, input))).toEqual([])
    expectLinesExist(algorithm.run, algorithm.source, algorithm.fn, all)
  })

  it.each(algorithm.mutants)('$fixture breaks at least one check', (mutant) => {
    // The page opens a mutant on this input, so the bug has to show there.
    expect(broken(mutant.run, { ...algorithm.example, ...mutant.shows })).not.toEqual([])
    expectLinesExist(mutant.run, mutant.source, algorithm.fn, all)
  })
})

it('shows every fixture under tests/flaws', () => {
  const fixtures = Object.keys(import.meta.glob('../../../tests/flaws/*/*/BUILD.bazel'))
    .map((path) => path.split('/').at(-2))
  const shown = algorithms.flatMap((a) => a.mutants.map((m) => m.fixture))
  expect(shown.sort()).toEqual(fixtures.sort())
})
