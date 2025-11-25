import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import path from 'path'
import { existsSync } from 'fs'

// Check if we're in Docker build context or local dev
const sharedPath = existsSync(path.resolve(__dirname, './shared'))
  ? path.resolve(__dirname, './shared')
  : path.resolve(__dirname, '../shared')

// https://vite.dev/config/
export default defineConfig({
  plugins: [
    react({
      babel: {
        plugins: [['babel-plugin-react-compiler']],
      },
    }),
  ],
  resolve: {
    alias: {
      '@shared': sharedPath
    }
  }
})
