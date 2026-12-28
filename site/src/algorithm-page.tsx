import { useState } from 'react'
import { Input, PageHeader, Select } from '@88os/core'
import type { Algorithm } from './catalog'
import { Layout, repo } from './layout'
import { Player } from './player'
import { extractFn } from './rust-source'

const numbers = (text: string) => text.split(/[\s,]+/).filter(Boolean).map(Number)
const valid = (n: number) => Number.isInteger(n) && n >= 0 && n <= 999999

export function AlgorithmPage({ algorithm }: { algorithm: Algorithm }) {
  const { example, fields } = algorithm
  const [variant, setVariant] = useState('')
  const [text, setText] = useState({
    items: example.items.join(', '), key: String(example.key), a: String(example.a), b: String(example.b),
  })
  const [index, setIndex] = useState(0)

  const mutant = algorithm.mutants.find((m) => m.fixture === variant)
  const items = numbers(text.items)
  if (algorithm.sortedInput) items.sort((a, b) => a - b)
  const input = { items, key: Number(text.key), a: Number(text.a), b: Number(text.b) }
  const listError = items.length > 12 || !items.every(valid)
    ? 'Use at most 12 whole numbers from 0 to 999999.' : undefined
  const numberError = (value: string) =>
    value.trim() !== '' && valid(Number(value)) ? undefined : 'Use a whole number from 0 to 999999.'
  const invalid = fields.some((f) =>
    f === 'items' ? listError : f === 'ab' ? numberError(text.a) ?? numberError(text.b) : numberError(text.key))

  const steps = invalid ? [] : (mutant?.run ?? algorithm.run)(input)
  const current = Math.min(index, steps.length - 1)
  const lines = extractFn(mutant?.source ?? algorithm.source, algorithm.fn)
  const active = lines.findIndex((line) => line.trim() === steps[current]?.at)

  const choose = (fixture: string) => {
    const shows = algorithm.mutants.find((m) => m.fixture === fixture)?.shows ?? {}
    setText({ ...text, ...Object.fromEntries(Object.entries(shows).map(([name, v]) => [name, String(v)])) })
    setVariant(fixture)
    setIndex(0)
  }

  const field = (name: keyof typeof text, label: string, error?: string, hint?: string) => (
    <Input label={label} value={text[name]} error={error} hint={hint} inputMode="numeric"
      onChange={(e) => { setText({ ...text, [name]: e.target.value }); setIndex(0) }} />
  )

  return (
    <Layout crumb={algorithm.name}>
      <PageHeader title={algorithm.name} note="Illustration" />
      <p>{algorithm.summary}</p>
      <p className="muted">
        This is a TypeScript re-enactment of the code shown below. The checks are evaluated for your one input; the
        AnTT proof, checked on the Rust code, covers every input.
      </p>

      <div className="inputs">
        {fields.includes('items') && field('items', 'Items', listError,
          algorithm.sortedInput ? 'Sorted for you: the contract requires it.' : 'Separate with commas.')}
        {fields.includes('key') && field('key', 'Key', numberError(text.key))}
        {fields.includes('value') && field('key', 'Value to insert', numberError(text.key))}
        {fields.includes('ab') && field('a', 'a', numberError(text.a))}
        {fields.includes('ab') && field('b', 'b', numberError(text.b))}
        {algorithm.mutants.length > 0 && (
          <Select label="Version" value={variant} hint={mutant?.why}
            onChange={(e) => choose(e.target.value)}>
            <option value="">Verified code</option>
            {algorithm.mutants.map((m) => <option key={m.fixture} value={m.fixture}>Mutant: {m.fixture}</option>)}
          </Select>
        )}
      </div>

      <div className="stage">
        {steps.length > 0 && <Player key={variant} steps={steps} index={current} onIndex={setIndex} />}
        <figure className="code">
          <figcaption>{mutant ? 'Broken on purpose: the proof is rejected' : 'Verified source'}</figcaption>
          <pre tabIndex={0}>
            {lines.map((line, i) => (
              <code key={i} className={i === active ? 'active' : undefined} aria-current={i === active || undefined}>
                {line || ' '}
              </code>
            ))}
          </pre>
          <a href={mutant ? `${repo}/tree/main/tests/flaws` : `${repo}/tree/main/algorithms`}>Read it on GitHub</a>
        </figure>
      </div>
    </Layout>
  )
}
