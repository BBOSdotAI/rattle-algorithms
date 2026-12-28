import searchingSource from '../../algorithms/searching/src/lib.rt?raw'
import mathSource from '../../algorithms/mathematics/src/lib.rt?raw'
import sortingSource from '../../algorithms/sorting/src/lib.rt?raw'
import dataSource from '../../algorithms/data_structures/src/lib.rt?raw'
import * as search from './traces/searching'
import * as math from './traces/mathematics'
import * as sort from './traces/sorting'
import * as vec from './traces/sorted-vec'
import type { Input, Run } from './traces/types'

const flawSources = import.meta.glob<string>('../../tests/flaws/*/*/src/lib.rt', {
  query: '?raw', import: 'default', eager: true,
})

// `shows` overrides the example input where the bug needs a particular one.
export type Mutant = { fixture: string; why: string; run: Run; source: string; shows?: Partial<Input> }

function mutant(path: string, why: string, run: Run, shows?: Partial<Input>): Mutant {
  const source = flawSources[`../../tests/flaws/${path}/src/lib.rt`]
  if (!source) throw new Error(`missing fixture ${path}`)
  return { fixture: path.split('/')[1], why, run, source, shows }
}

export type Algorithm = {
  slug: string
  name: string
  fn: string
  summary: string
  fields: ('items' | 'key' | 'value' | 'ab')[]
  sortedInput?: boolean
  example: Input
  source: string
  run: Run
  mutants: Mutant[]
}

const example: Input = { items: [1, 3, 3, 7, 9, 12], key: 3, a: 48, b: 18 }

export const algorithms: Algorithm[] = [
  { slug: 'find-first', name: 'find_first', fn: 'find_first', fields: ['items', 'key'], example,
    summary: 'Returns the smallest index holding the key; None means it is absent.',
    source: searchingSource, run: search.findFirst, mutants: [
      mutant('searching/flaw_last_match', 'Returns the last match, not the first.', search.findLast),
      mutant('searching/flaw_always_none', 'Always answers None.', search.alwaysNone),
    ] },
  { slug: 'is-sorted', name: 'is_sorted', fn: 'is_sorted', fields: ['items'], example,
    summary: 'True exactly when the slice is sorted.', source: searchingSource, run: search.sortedCheck, mutants: [] },
  { slug: 'lower-bound', name: 'lower_bound', fn: 'lower_bound', fields: ['items', 'key'], sortedInput: true, example,
    summary: 'On sorted input, returns the point that splits values below the key from the rest.',
    source: searchingSource, run: search.lowerBound, mutants: [
      mutant('searching/flaw_binary_wrong_bound', 'Uses <= where < is needed.', search.lowerBoundWrongBound),
      mutant('searching/flaw_mid_no_progress', 'low = mid can stop making progress.', search.lowerBoundNoProgress),
    ] },
  { slug: 'binary-search', name: 'binary_search', fn: 'binary_search', fields: ['items', 'key'], sortedInput: true,
    example, summary: 'On sorted input, returns the first occurrence of the key or proves it absent.',
    source: searchingSource, run: search.binarySearch, mutants: [] },
  { slug: 'gcd', name: 'gcd', fn: 'gcd', fields: ['ab'], example,
    summary: 'The Euclidean algorithm: the result divides both inputs, and every common divisor divides it.',
    source: mathSource, run: math.gcd, mutants: [
      mutant('mathematics/flaw_gcd_returns_one', 'Always answers 1.', math.gcdReturnsOne),
      mutant('mathematics/flaw_gcd_zero_convention', 'Answers 1 for gcd(0, 0).', math.gcdOneOnZeros, { a: 0, b: 0 }),
    ] },
  { slug: 'insertion-sort', name: 'insertion_sort', fn: 'insertion_sort', fields: ['items'],
    example: { ...example, items: [7, 3, 9, 1, 3] },
    summary: 'Sorts in place; the output is sorted and a permutation of the input.',
    source: sortingSource, run: sort.insertionSort, mutants: [
      mutant('sorting/flaw_unsorted_tail', 'Stops one element early.', sort.insertionSortSkipsLast),
      mutant('sorting/flaw_zero_fill', 'Sorted, but it destroys the data.', sort.zeroFill),
    ] },
  { slug: 'sorted-vec', name: 'SortedVec::insert', fn: 'insert', fields: ['items', 'value'], sortedInput: true, example,
    summary: 'A vector that stays sorted by a type invariant; insert adds exactly the given element.',
    source: dataSource, run: vec.sortedInsert, mutants: [
      mutant('data_structures/flaw_broken_invariant', 'Appends without finding the position.', vec.sortedPush),
      mutant('data_structures/flaw_duplicate_drop', 'Skips duplicates. Insert a value already there.', vec.sortedDropDuplicate),
    ] },
]
