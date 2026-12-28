import { check, isPerm, isSorted, type Run, type Step } from './types'
import { lowerBound } from './searching'

// 'push' and 'drop-duplicate' are the two SortedVec mutants.
function insert(flaw?: 'push' | 'drop-duplicate'): Run {
  return (input) => {
    const { items, key: value } = input
    const values = [...items]
    const invariant = () => check('type invariant: values stay sorted', isSorted(values))
    const done = (at: string, note: string): Step => ({
      at, note, items: [...values],
      checks: [
        invariant(),
        check('ensures perm: the old values plus the new one', isPerm([value, ...items], values)),
        check('ensures len: exactly one longer', values.length === items.length + 1),
      ],
    })
    const start: Step = { at: 'pub fn insert(&mut self, value: u64)', note: `Insert ${value}.`, items,
      checks: [invariant()] }
    if (flaw === 'push') {
      values.push(value)
      return [start, done('self.values.push(value);', 'Appended at the end.')]
    }
    const idx = lowerBound(input).at(-1)!.marks!.low
    const found: Step = { at: 'let idx = lower_bound(self.values.as_slice(), value);',
      note: `lower_bound says it belongs at index ${idx}.`, items, marks: { idx }, checks: [invariant()] }
    if (flaw === 'drop-duplicate' && values[idx] === value) {
      return [start, found, done('return;', `${value} is already there, so it is silently dropped.`)]
    }
    values.splice(idx, 0, value)
    return [start, found, done('self.values.insert(idx, value);', 'Inserted; later elements shift right.')]
  }
}

export const sortedInsert = insert()
export const sortedPush = insert('push')
export const sortedDropDuplicate = insert('drop-duplicate')
