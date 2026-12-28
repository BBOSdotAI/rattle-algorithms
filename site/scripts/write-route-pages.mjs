// GitHub Pages has no rewrites, so each route gets its own copy of the built index.html.
import { copyFileSync, mkdirSync, readFileSync } from 'node:fs'

const slugs = [...readFileSync('src/catalog.ts', 'utf8').matchAll(/slug: '([^']+)'/g)].map((m) => m[1])
if (slugs.length === 0) throw new Error('no routes found in src/catalog.ts')
for (const slug of slugs) {
  mkdirSync(`dist/${slug}`, { recursive: true })
  copyFileSync('dist/index.html', `dist/${slug}/index.html`)
}
console.log(`wrote ${slugs.length} route pages`)
