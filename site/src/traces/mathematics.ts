import { check, type Run, type Step } from './types'

const euclid = (a: number, b: number): number => (b === 0 ? a : euclid(b, a % b))
const divides = (d: number, n: number) => (d === 0 ? n === 0 : n % d === 0)

const isGcd = (a: number, b: number, result: number) => [
  check('ensures: the result divides both inputs', divides(result, a) && divides(result, b)),
  check('ensures: every common divisor divides the result', divides(euclid(a, b), result)),
]

// `oneOnZeros` is the flaw_gcd_zero_convention mutant.
function loop(oneOnZeros: boolean): Run {
  return (input) => {
    if (oneOnZeros && input.a === 0 && input.b === 0) {
      return [{ at: 'return 1;', note: 'Returns 1 for gcd(0, 0).', vars: { a: '0', b: '0' }, checks: isGcd(0, 0, 1) }]
    }
    let { a, b } = input
    const state = (at: string, note: string, r?: number): Step => ({
      at, note,
      vars: { a: String(a), b: String(b), ...(r === undefined ? {} : { r: String(r) }) },
      checks: [check('invariant: (a, b) has the same common divisors as the inputs',
        euclid(a, b) === euclid(input.a, input.b))],
    })
    const steps = [state('while b != 0 {', 'Replace (a, b) until b is zero.')]
    while (b !== 0) {
      const r = a % b
      steps.push(state('let r = a % b;', `${a} mod ${b} is ${r}.`, r))
      a = b
      b = r
      steps.push(state('b = r;', 'Shift down. b got strictly smaller, so the loop ends.'))
    }
    return [...steps, { at: 'a', note: `Result: ${a}.`, vars: { result: String(a) }, checks: isGcd(input.a, input.b, a) }]
  }
}

export const gcd = loop(false)
export const gcdOneOnZeros = loop(true)

export const gcdReturnsOne: Run = ({ a, b }) => [
  { at: '1', note: 'Returns 1 without computing anything.', vars: { a: String(a), b: String(b) }, checks: isGcd(a, b, 1) },
]
