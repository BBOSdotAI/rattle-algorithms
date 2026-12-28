import { useEffect, useState } from 'react'
import { Button, StatusBadge } from '@88os/core'
import { ChevronLeft, ChevronRight, Pause, Play, SkipBack } from 'lucide-react'
import type { Step } from './traces/types'

function Cells({ step }: { step: Step }) {
  const marks = Object.entries(step.marks ?? {})
  const labels = (i: number) => marks.filter(([, at]) => at === i).map(([name]) => name).join(' ')
  const items = step.items ?? []
  // A pointer may sit one past the end, so that slot is drawn too.
  const end = marks.some(([, at]) => at === items.length) ? 1 : 0
  return (
    <ol className="cells">
      {Array.from({ length: items.length + end }, (_, i) => (
        <li key={i}>
          <span className={i < items.length ? 'cell' : 'cell past'}>{items[i] ?? ''}</span>
          <span className="cell-index">{i < items.length ? i : 'len'}</span>
          <span className="cell-marks">{labels(i)}</span>
        </li>
      ))}
    </ol>
  )
}

export function Player({ steps, index, onIndex }: { steps: Step[]; index: number; onIndex: (i: number) => void }) {
  const [playing, setPlaying] = useState(false)
  const last = steps.length - 1
  const step = steps[index]

  useEffect(() => {
    if (!playing) return
    if (index >= last) return setPlaying(false)
    const timer = setTimeout(() => onIndex(index + 1), 900)
    return () => clearTimeout(timer)
  }, [playing, index, last, onIndex])

  const toggle = () => {
    if (!playing && index >= last) onIndex(0)
    setPlaying(!playing)
  }

  return (
    <section className="player" aria-label="Step-through">
      <div className="controls">
        <Button iconOnly aria-label="Back to start" onClick={() => onIndex(0)}><SkipBack size={16} /></Button>
        <Button iconOnly aria-label="Previous step" onClick={() => onIndex(Math.max(0, index - 1))}>
          <ChevronLeft size={16} />
        </Button>
        <Button variant="primary" onClick={toggle}>
          {playing ? <Pause size={16} /> : <Play size={16} />} {playing ? 'Pause' : 'Play'}
        </Button>
        <Button iconOnly aria-label="Next step" onClick={() => onIndex(Math.min(last, index + 1))}>
          <ChevronRight size={16} />
        </Button>
        <span className="counter">{index + 1} / {steps.length}</span>
      </div>
      <p role="status">{step.note}</p>
      {step.items && <Cells step={step} />}
      {step.vars && (
        <dl className="vars">
          {Object.entries(step.vars).map(([name, value]) => (
            <div key={name}><dt>{name}</dt><dd>{value}</dd></div>
          ))}
        </dl>
      )}
      <ul className="checks">
        {step.checks.map((c) => (
          <li key={c.label}>
            <StatusBadge status={c.ok ? 'done' : 'blocked'}>{c.ok ? 'Holds' : 'Broken'}</StatusBadge>
            <span>{c.label}</span>
          </li>
        ))}
      </ul>
    </section>
  )
}
