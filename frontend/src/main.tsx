import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import './index.css'
import App from './App.tsx'

// Esc com uma lista de seleção aberta fecha só a lista, sem fechar o modal em volta.
window.addEventListener(
  'keydown',
  (e) => {
    if (e.key !== 'Escape' || !window.CSS?.supports('selector(:open)')) return
    if (e.target instanceof Element && e.target.closest('select')?.matches(':open')) {
      e.stopImmediatePropagation()
    }
  },
  true,
)

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>,
)
