import { check, isPerm, isSorted, type Run, type Step } from './types'

const post = (before: number[], after: number[]) => [
  check('ensures sorted: the output is sorted', isSorted(after)),
  check('ensures perm: the output is a permutation of the input', isPerm(before, after)),
]

// Sorted on 0..=limit, except that items[gap] may still be smaller than elements to its left.
const sortedExceptAt = (xs: number[], limit: number, gap: number) =>
  isSorted(xs.slice(0, limit + 1).filter((_, k) => k !== gap)) &&
  xs.slice(gap, limit + 1).every((v) => xs[gap] <= v)

// `skipLast` is the flaw_unsorted_tail mutant.
function insertion(skipLast: boolean): Run {
  return ({ items: input }) => {
    const items = [...input]
    const done = (at: string, note: string): Step => ({ at, note, items: [...items], checks: post(input, items) })
    if (items.length < 2) return [done('return;', 'Nothing to sort.')]
    let i = 1
    let j = 1
    const perm = () => check('invariant: a permutation of the input', isPerm(input, items))
    const outer = (at: string, note: string): Step => ({
      at, note, items: [...items], marks: { i },
      checks: [check('invariant: everything before i is sorted', isSorted(items.slice(0, i))), perm()],
    })
    const inner = (at: string, note: string): Step => ({
      at, note, items: [...items], marks: { j, i },
      checks: [check('invariant: items[..=i] is sorted except at j', sortedExceptAt(items, i, j)), perm()],
    })
    const steps = [outer('let mut i = 1;', 'A one-element prefix is sorted.')]
    while (skipLast ? i + 1 < items.length : i < items.length) {
      j = i
      steps.push(inner('let mut j = i;', `Insert ${items[i]} into the prefix.`))
      while (j > 0 && items[j - 1] > items[j]) {
        const [left, right] = [items[j - 1], items[j]]
        items[j - 1] = right
        items[j] = left
        j -= 1
        steps.push(inner('j -= 1;', `Swap ${left} and ${right}.`))
      }
      i += 1
      steps.push(outer('i += 1;', `The first ${i} elements are sorted.`))
    }
    return [...steps, done('i += 1;', 'The loop is over.')]
  }
}

export const insertionSort = insertion(false)
export const insertionSortSkipsLast = insertion(true)

export const zeroFill: Run = ({ items: input }) => {
  const items = [...input]
  const steps: Step[] = []
  for (let i = 0; i < items.length; i += 1) {
    items[i] = 0
    steps.push({ at: 'items[i] = 0;', note: `Overwrite index ${i} with 0.`, items: [...items], marks: { i },
      checks: [check('invariant: a permutation of the input', isPerm(input, items))] })
  }
  return [...steps, { at: 'i += 1;', note: 'Every element is 0.', items: [...items], checks: post(input, items) }]
}
