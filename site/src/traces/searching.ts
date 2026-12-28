import { check, isSorted, type Check, type Run, type Step } from './types'

const firstMatch = (xs: number[], key: number, result: number | null): Check[] => [
  check('ensures hit: a returned index is the first one holding the key',
    result === null || (xs[result] === key && !xs.slice(0, result).includes(key))),
  check('ensures miss: None means the key is nowhere', result !== null || !xs.includes(key)),
]

const partitioned = (xs: number[], key: number, at: number): Check[] => [
  check('ensures: everything before the result is < key', xs.slice(0, at).every((v) => v < key)),
  check('ensures: everything from the result on is ≥ key', xs.slice(at).every((v) => v >= key)),
]

// `keepScanning` is the flaw_last_match mutant.
function scan(keepScanning: boolean): Run {
  return ({ items, key }) => {
    let found: number | null = null
    let i = 0
    const loop = (at: string, note: string): Step => ({
      at, note, items, marks: { i },
      vars: keepScanning ? { found: found === null ? 'None' : `Some(${found})` } : undefined,
      checks: [check('invariant: no index before i holds the key', !items.slice(0, i).includes(key))],
    })
    const steps = [loop('let mut i = 0;', `Look for ${key}, starting at index 0.`)]
    while (i < items.length) {
      if (items[i] === key) {
        if (!keepScanning) {
          return [...steps, { at: 'return Some(i);', note: `Found it at index ${i}.`, items, marks: { i },
            checks: firstMatch(items, key, i) }]
        }
        found = i
        steps.push(loop('found = Some(i);', `items[${i}] is ${key}: remember it and keep going.`))
      }
      i += 1
      steps.push(loop('i += 1;', `Move to index ${i}.`))
    }
    return [...steps, { at: keepScanning ? 'found' : 'None', note: 'The scan is over.', items,
      checks: firstMatch(items, key, found) }]
  }
}

export const findFirst = scan(false)
export const findLast = scan(true)

export const alwaysNone: Run = ({ items, key }) => [
  { at: 'None', note: 'Returns None without looking.', items, checks: firstMatch(items, key, null) },
]

export const sortedCheck: Run = ({ items }) => {
  const done = (at: string, note: string, result: boolean, marks = {}): Step => ({
    at, note, items, marks,
    checks: [check('ensures: true exactly when the slice is sorted', result === isSorted(items))],
  })
  if (items.length < 2) return [done('return true;', 'Fewer than two elements.', true)]
  let i = 1
  const loop = (at: string, note: string): Step => ({
    at, note, items, marks: { i },
    checks: [
      check('invariant: 1 ≤ i ≤ len', 1 <= i && i <= items.length),
      check('invariant: everything before i is sorted', isSorted(items.slice(0, i))),
    ],
  })
  const steps = [loop('let mut i = 1;', 'Compare each element with its left neighbour.')]
  while (i < items.length) {
    if (items[i - 1] > items[i]) {
      return [...steps, done('return false;', `${items[i - 1]} > ${items[i]}: not sorted.`, false, { i })]
    }
    i += 1
    steps.push(loop('i += 1;', `Move to index ${i}.`))
  }
  return [...steps, done('true', 'No inversion found.', true)]
}

// 'wrong-bound' and 'no-progress' are the two lower_bound mutants.
function bisect(flaw?: 'wrong-bound' | 'no-progress'): Run {
  return ({ items, key }) => {
    let low = 0
    let high = items.length
    const invariant = (): Check[] => [
      check('invariant: low ≤ high ≤ len', low <= high && high <= items.length),
      check('invariant: everything before low is < key', items.slice(0, low).every((v) => v < key)),
      check('invariant: everything from high on is ≥ key', items.slice(high).every((v) => v >= key)),
    ]
    const steps: Step[] = [{ at: 'let mut high = items.len();', note: `Search the whole slice for ${key}.`,
      items, marks: { low, high }, checks: invariant() }]
    while (low < high) {
      const mid = low + Math.floor((high - low) / 2)
      steps.push({ at: 'let mid = low + (high - low) / 2;', note: `Probe index ${mid}: ${items[mid]}.`,
        items, marks: { low, mid, high }, checks: invariant() })
      const before = high - low
      const right = flaw === 'wrong-bound' ? items[mid] <= key : items[mid] < key
      let at = 'high = mid;'
      if (right) {
        low = flaw === 'no-progress' ? mid : mid + 1
        at = flaw === 'no-progress' ? 'low = mid;' : 'low = mid + 1;'
      } else high = mid
      const shrank = high - low < before
      steps.push({ at, note: shrank ? `The answer is now in ${low}..${high}.` : 'Nothing changed: this loops forever.',
        items, marks: { low, high },
        checks: [...invariant(), check('measure: high - low gets smaller (termination)', shrank)] })
      if (!shrank) return steps
    }
    return [...steps, { at: 'low', note: `Result: ${low}.`, items, marks: { low },
      checks: partitioned(items, key, low) }]
  }
}

export const lowerBound = bisect()
export const lowerBoundWrongBound = bisect('wrong-bound')
export const lowerBoundNoProgress = bisect('no-progress')

export const binarySearch: Run = (input) => {
  const { items, key } = input
  const idx = lowerBound(input).at(-1)!.marks!.low
  const hit = idx < items.length && items[idx] === key
  return [
    { at: 'let idx = lower_bound(items, key);', note: `lower_bound returns ${idx}.`, items, marks: { idx },
      checks: partitioned(items, key, idx) },
    { at: hit ? 'Some(idx)' : 'None', note: hit ? `Index ${idx} holds ${key}.` : `${key} is not there.`,
      items, marks: { idx }, checks: firstMatch(items, key, hit ? idx : null) },
  ]
}
