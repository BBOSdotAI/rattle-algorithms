import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

export default defineConfig({
  base: '/rattle-algorithms/',
  plugins: [react()],
  // The pages show the real .rt sources from the repository root.
  server: { fs: { allow: ['..'] } },
})
