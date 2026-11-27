import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [react(), tailwindcss()],
  build: {
    rolldownOptions: {
      output: {
        codeSplitting: {
          groups: [
            { name: 'vendor-three', test: /node_modules[\\/](three|@react-three|three-stdlib)/ },
            { name: 'vendor-maplibre', test: /node_modules[\\/]maplibre-gl/ },
            { name: 'vendor-motion', test: /node_modules[\\/]framer-motion/ },
          ],
        },
      },
    },
  },
})
