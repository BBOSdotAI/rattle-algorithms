import { ButtonLink, Card, ParticleCanvas, Table } from '@88os/core'
import { algorithms } from './catalog'
import { base, Layout, repo } from './layout'

const pieces = [
  ['Code', 'Safe Rust-like Rattle. No unsafe, and #[total]: every call terminates without panicking.'],
  ['Specification', 'What must be true, written in AnTT and locked before any proof work.'],
  ['Proof', 'Loop invariants and lemmas. The checker accepts them for every possible input.'],
  ['Mutants', 'Deliberately broken copies. CI fails if the proof ever accepts one.'],
]

export function HomePage() {
  return (
    <Layout>
      <section className="hero">
        <ParticleCanvas />
        <h1>Algorithms you can prove.</h1>
        <p>
          Classic algorithms and data structures in 100% safe Rattle, each with a machine-checked proof that it does
          what its contract says.
        </p>
        <div className="actions">
          <ButtonLink variant="primary" href={`${base}lower-bound/`}>Try a visualizer</ButtonLink>
          <ButtonLink href={repo}>View the code</ButtonLink>
        </div>
      </section>

      <h2>How it is checked</h2>
      <div className="grid">
        {pieces.map(([title, description]) => <Card key={title} title={title} description={description} />)}
      </div>

      <h2 id="catalog">Catalog</h2>
      <Table
        label="Verified algorithms"
        pinFirst
        columns={[
          { key: 'name', header: 'Algorithm', mono: true },
          { key: 'summary', header: 'What is proved', wrap: true },
          { key: 'mutants', header: 'Mutants', numeric: true },
        ]}
        rows={algorithms.map((a) => ({
          id: a.slug,
          cells: {
            name: <a href={`${base}${a.slug}/`}>{a.name}</a>,
            summary: a.summary,
            mutants: a.mutants.length,
          },
        }))}
      />

      <h2>What a proof does not cover</h2>
      <ul>
        <li>Running time, or constant-time behaviour.</li>
        <li>Stack overflow or out-of-memory aborts.</li>
        <li>The AnTT kernel, the Rattle compiler front end, Bazel or your hardware. Both are research previews.</li>
      </ul>

      <h2>Contribute</h2>
      <p>New algorithms, simpler proofs and clearer explanations are all welcome.</p>
      <ButtonLink href={`${repo}/blob/main/CONTRIBUTING.md`}>Read the guide</ButtonLink>
    </Layout>
  )
}
