import { createRoot } from 'react-dom/client'
import '@88os/core/base.css'
import '@88os/core/styles.css'
import './theme.css'
import { AlgorithmPage } from './algorithm-page'
import { algorithms } from './catalog'
import { HomePage } from './home-page'
import { base } from './layout'

const slug = location.pathname.slice(base.length).replace(/index\.html$/, '').replace(/\/+$/, '')
const algorithm = algorithms.find((a) => a.slug === slug)
if (algorithm) document.title = `${algorithm.name} · Rattle Algorithms`

createRoot(document.getElementById('root')!).render(
  algorithm ? <AlgorithmPage algorithm={algorithm} /> : <HomePage />,
)
