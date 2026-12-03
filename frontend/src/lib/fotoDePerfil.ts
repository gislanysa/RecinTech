import { api } from '@/lib/api.ts'
import { useEffect, useState, useSyncExternalStore } from 'react'

/** Segmento da rota da API: `/api/{tipo}/:id/photo`. */
export type TipoDeFoto = 'startup' | 'company' | 'admin'

/** Foto redonda ou capa (banner) do perfil. O nome é o final da rota. */
export type Imagem = 'photo' | 'cover'

/**
 * Tamanho em que cada imagem é guardada. O navegador corta e comprime antes de
 * enviar, para o banco nunca receber o arquivo original.
 */
const FORMATOS: Record<Imagem, { largura: number; altura: number; maximoNoBanco: number }> = {
  photo: { largura: 320, altura: 320, maximoNoBanco: 150 * 1024 },
  cover: { largura: 1200, altura: 300, maximoNoBanco: 200 * 1024 },
}
const QUALIDADES = [0.82, 0.72, 0.6, 0.45]
export const TAMANHO_MAXIMO = 5 * 1024 * 1024
export const TIPOS_ACEITOS = ['image/jpeg', 'image/png', 'image/webp']

// A cada troca de foto a versão sobe, e todo lugar que a mostra busca de novo.
let versao = 0
const ouvintes = new Set<() => void>()

function assinar(aoMudar: () => void) {
  ouvintes.add(aoMudar)
  return () => {
    ouvintes.delete(aoMudar)
  }
}

function avisarMudanca() {
  versao += 1
  ouvintes.forEach((ouvinte) => ouvinte())
}

export function useEnderecoDaImagem(tipo: TipoDeFoto, id: string, imagem: Imagem): string {
  const atual = useSyncExternalStore(assinar, () => versao)
  const base = `${api.defaults.baseURL ?? '/api'}/${tipo}/${id}/${imagem}`
  return atual === 0 ? base : `${base}?v=${atual}`
}

/** `true` quando a conta já tem essa imagem no servidor. */
export function useTemImagem(tipo: TipoDeFoto, id: string, imagem: Imagem): boolean {
  const endereco = useEnderecoDaImagem(tipo, id, imagem)
  const [carregado, setCarregado] = useState<string | null>(null)

  useEffect(() => {
    let ativo = true
    const teste = new Image()
    teste.onload = () => {
      if (ativo) setCarregado(endereco)
    }
    teste.src = endereco
    return () => {
      ativo = false
    }
  }, [endereco])

  return carregado === endereco
}

export async function enviarImagem(
  tipo: TipoDeFoto,
  id: string,
  imagem: Imagem,
  arquivo: File,
): Promise<void> {
  const preparada = await prepararImagem(arquivo, imagem)
  await api.put(`/${tipo}/${id}/${imagem}`, preparada)
  avisarMudanca()
}

export async function removerImagem(tipo: TipoDeFoto, id: string, imagem: Imagem): Promise<void> {
  await api.delete(`/${tipo}/${id}/${imagem}`)
  avisarMudanca()
}

/** Recorta o centro na proporção certa, reduz e comprime antes de enviar. */
async function prepararImagem(
  arquivo: File,
  imagem: Imagem,
): Promise<{ content_type: string; data: string }> {
  const { largura, altura, maximoNoBanco } = FORMATOS[imagem]
  const original = await createImageBitmap(arquivo)
  const proporcao = largura / altura
  const larguraDoCorte = Math.min(original.width, original.height * proporcao)
  const alturaDoCorte = larguraDoCorte / proporcao

  const tela = document.createElement('canvas')
  tela.width = largura
  tela.height = altura
  const contexto = tela.getContext('2d')
  if (!contexto) throw new Error('canvas indisponível')
  contexto.drawImage(
    original,
    (original.width - larguraDoCorte) / 2,
    (original.height - alturaDoCorte) / 2,
    larguraDoCorte,
    alturaDoCorte,
    0,
    0,
    largura,
    altura,
  )
  original.close()

  // Baixa a qualidade só até a imagem caber no limite.
  let formato = 'image/webp'
  let data = ''
  for (const qualidade of QUALIDADES) {
    let resultado = tela.toDataURL(formato, qualidade)
    // Navegadores sem WebP devolvem PNG, que é bem maior: nesse caso, JPEG.
    if (!resultado.startsWith(`data:${formato}`)) {
      formato = 'image/jpeg'
      resultado = tela.toDataURL(formato, qualidade)
    }
    data = resultado.slice(resultado.indexOf(',') + 1)
    if ((data.length * 3) / 4 <= maximoNoBanco) break
  }
  return { content_type: formato, data }
}
