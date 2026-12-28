import type { ReactNode } from 'react'
import { ButtonLink, Logo, TopBar } from '@88os/core'

export const base = import.meta.env.BASE_URL
export const repo = 'https://github.com/BBOSdotAI/rattle-algorithms'

export function Layout({ crumb, children }: { crumb?: string; children: ReactNode }) {
  return (
    <>
      <TopBar
        brand={{ label: 'Rattle Algorithms', href: base }}
        crumbs={crumb ? [{ label: crumb, href: '#' }] : undefined}
      >
        <ButtonLink variant="ghost" href={repo}>GitHub</ButtonLink>
      </TopBar>
      <main className="page">{children}</main>
      <footer className="page footer">
        <p className="built-by">Built by <Logo /></p>
        <p>
          An independent community project, not affiliated with or endorsed by Anthropic PBC. Licensed under{' '}
          <a href={`${repo}#license`}>MIT or Apache-2.0</a>.
        </p>
      </footer>
    </>
  )
}
