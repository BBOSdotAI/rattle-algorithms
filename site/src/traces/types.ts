export type Check = { label: string; ok: boolean }

// `at` must equal one trimmed line of the Rust function shown beside the step.
export type Step = {
  at: string
  note: string
  items?: number[]
  marks?: Record<string, number>
  vars?: Record<string, string>
  checks: Check[]
}

export type Input = { items: number[]; key: number; a: number; b: number }
export type Run = (input: Input) => Step[]

export const check = (label: string, ok: boolean): Check => ({ label, ok })
export const isSorted = (xs: number[]) => xs.every((v, i) => i === 0 || xs[i - 1] <= v)
export const isPerm = (a: number[], b: number[]) =>
  String([...a].sort((x, y) => x - y)) === String([...b].sort((x, y) => x - y))
