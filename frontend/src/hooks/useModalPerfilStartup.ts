import { carregarCanvas, canvasVazio, type CanvasStartup } from '@/lib/canvas.ts'
import { useEffect, useState } from 'react'

export type AbaPerfilModal = 'perfil' | 'canvas'

export function useModalPerfilStartup(startupId: string, aoFechar: () => void) {
  const [canvas, setCanvas] = useState<CanvasStartup>(() => canvasVazio())
  const [carregandoCanvas, setCarregandoCanvas] = useState(true)
  const [aba, setAba] = useState<AbaPerfilModal>('perfil')

  useEffect(() => {
    let ativo = true
    carregarCanvas(startupId)
      .then((c) => {
        if (ativo) setCanvas(c)
      })
      .catch(() => {
        if (ativo) setCanvas(canvasVazio())
      })
      .finally(() => {
        if (ativo) setCarregandoCanvas(false)
      })

    return () => {
      ativo = false
    }
  }, [startupId])

  useEffect(() => {
    const aoTeclar = (e: KeyboardEvent) => {
      if (e.key === 'Escape') aoFechar()
    }
    window.addEventListener('keydown', aoTeclar)
    return () => window.removeEventListener('keydown', aoTeclar)
  }, [aoFechar])

  return { canvas, carregandoCanvas, aba, setAba }
}

