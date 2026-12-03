import {
  enviarImagem,
  removerImagem,
  TAMANHO_MAXIMO,
  TIPOS_ACEITOS,
  useEnderecoDaImagem,
  useTemImagem,
  type Imagem,
  type TipoDeFoto,
} from '@/lib/fotoDePerfil.ts'
import { useRef, useState, type ChangeEvent } from 'react'

function iniciaisDe(nome: string): string {
  const partes = nome.trim().split(/\s+/).filter(Boolean)
  if (partes.length === 0) return '?'
  const ultima = partes.length > 1 ? partes[partes.length - 1][0] : ''
  return (partes[0][0] + ultima).toUpperCase()
}

/**
 * Imagem que cobre um fundo já existente. O pai precisa ser
 * `relative overflow-hidden`. Sem imagem, nada aparece e o fundo fica.
 */
function ImagemSobreFundo({
  tipo,
  id,
  imagem,
}: Readonly<{ tipo: TipoDeFoto; id: string; imagem: Imagem }>) {
  const endereco = useEnderecoDaImagem(tipo, id, imagem)
  const [comErro, setComErro] = useState<string | null>(null)
  const [pronta, setPronta] = useState<string | null>(null)

  if (comErro === endereco) return null

  return (
    <img
      src={endereco}
      alt=""
      loading="lazy"
      onLoad={() => setPronta(endereco)}
      onError={() => setComErro(endereco)}
      className={`absolute inset-0 size-full object-cover ${imagem === 'photo' ? 'bg-surface' : ''} ${pronta === endereco ? '' : 'opacity-0'}`}
    />
  )
}

/** Foto sobre um avatar de iniciais. */
export function FotoSobreIniciais({ tipo, id }: Readonly<{ tipo: TipoDeFoto; id: string }>) {
  return <ImagemSobreFundo tipo={tipo} id={id} imagem="photo" />
}

/** Capa sobre uma faixa em gradiente: sem capa, o gradiente continua aparecendo. */
export function CapaSobreGradiente({ tipo, id }: Readonly<{ tipo: TipoDeFoto; id: string }>) {
  return <ImagemSobreFundo tipo={tipo} id={id} imagem="cover" />
}

/** Círculo com a foto da conta. Sem foto, mostra as iniciais do nome. */
export function AvatarDePerfil({
  tipo,
  id,
  nome,
  className = 'size-16 text-xl',
}: Readonly<{ tipo: TipoDeFoto; id: string; nome: string; className?: string }>) {
  return (
    <span
      aria-hidden="true"
      className={`relative grid shrink-0 place-items-center overflow-hidden rounded-full bg-brand-100 font-display font-semibold text-brand-700 shadow-sm ring-2 ring-surface ${className}`}
    >
      {iniciaisDe(nome)}
      <FotoSobreIniciais tipo={tipo} id={id} />
    </span>
  )
}

/** Capa com a foto sobreposta, para mostrar uma empresa em cards e modais. */
export function FaixaDeEmpresa({
  id,
  nome,
  className = '',
}: Readonly<{ id: string; nome: string; className?: string }>) {
  return (
    <div className={`mb-7 shrink-0 ${className}`}>
      <div className="relative h-24 overflow-hidden rounded-[inherit] bg-gradient-to-r from-brand-50 via-surface-2 to-brand-100">
        <CapaSobreGradiente tipo="company" id={id} />
      </div>
      <div className="relative h-0">
        <AvatarDePerfil
          tipo="company"
          id={id}
          nome={nome}
          className="-top-8 left-5 size-16 text-xl ring-4"
        />
      </div>
    </div>
  )
}

const PRINCIPAL = 'btn btn-primario'
const SECUNDARIO = 'btn btn-secundario'

const TEXTOS = {
  photo: {
    nome: 'foto',
    arquivo: 'Arquivo da foto do perfil',
    atualizada: 'Foto atualizada.',
    removida: 'Foto removida.',
  },
  cover: {
    nome: 'capa',
    arquivo: 'Arquivo da capa do perfil',
    atualizada: 'Capa atualizada.',
    removida: 'Capa removida.',
  },
} as const

/** Botões de adicionar, trocar e remover uma das imagens do perfil. */
function ControlesDeImagem({
  tipo,
  id,
  imagem,
}: Readonly<{ tipo: TipoDeFoto; id: string; imagem: Imagem }>) {
  const textos = TEXTOS[imagem]
  const existe = useTemImagem(tipo, id, imagem)
  const campo = useRef<HTMLInputElement>(null)
  const [ocupado, setOcupado] = useState(false)
  const [confirmando, setConfirmando] = useState(false)
  const [erro, setErro] = useState('')
  const [aviso, setAviso] = useState('')

  async function executar(acao: () => Promise<void>, sucesso: string, falha: string) {
    setErro('')
    setAviso('')
    setOcupado(true)
    try {
      await acao()
      setAviso(sucesso)
    } catch {
      setErro(falha)
    } finally {
      setOcupado(false)
      setConfirmando(false)
    }
  }

  function aoEscolher(evento: ChangeEvent<HTMLInputElement>) {
    const arquivo = evento.target.files?.[0]
    // Limpa o campo para que escolher o mesmo arquivo de novo também funcione.
    evento.target.value = ''
    if (!arquivo) return

    setAviso('')
    if (!TIPOS_ACEITOS.includes(arquivo.type)) {
      setErro('Escolha uma imagem JPG, PNG ou WebP.')
      return
    }
    if (arquivo.size > TAMANHO_MAXIMO) {
      setErro('A imagem passa de 5 MB. Escolha uma menor.')
      return
    }
    void executar(
      () => enviarImagem(tipo, id, imagem, arquivo),
      textos.atualizada,
      `Não foi possível enviar a ${textos.nome}. Tente novamente.`,
    )
  }

  let rotulo = existe ? `Trocar ${textos.nome}` : `Adicionar ${textos.nome}`
  if (ocupado) rotulo = 'Aguarde…'

  return (
    <div className="flex flex-col items-start gap-1">
      <div className="flex flex-wrap items-center gap-2">
        <input
          ref={campo}
          type="file"
          accept={TIPOS_ACEITOS.join(',')}
          onChange={aoEscolher}
          aria-label={textos.arquivo}
          tabIndex={-1}
          className="sr-only"
        />
        <button
          type="button"
          onClick={() => campo.current?.click()}
          disabled={ocupado}
          className={imagem === 'photo' ? PRINCIPAL : SECUNDARIO}
        >
          {rotulo}
        </button>
        {existe && !confirmando && (
          <button type="button" onClick={() => setConfirmando(true)} className={SECUNDARIO}>
            Remover {textos.nome}
          </button>
        )}
        {existe && confirmando && (
          <>
            <button
              type="button"
              disabled={ocupado}
              onClick={() =>
                void executar(
                  () => removerImagem(tipo, id, imagem),
                  textos.removida,
                  `Não foi possível remover a ${textos.nome}. Tente novamente.`,
                )
              }
              className="btn btn-perigo-cheio"
            >
              Confirmar remoção
            </button>
            <button type="button" onClick={() => setConfirmando(false)} className={SECUNDARIO}>
              Cancelar
            </button>
          </>
        )}
      </div>
      <p role="status" className="text-sm text-ink-700 empty:hidden">
        {aviso}
      </p>
      {erro && (
        <p role="alert" className="text-sm text-red-500">
          {erro}
        </p>
      )}
    </div>
  )
}

/**
 * Cartão de "Meu perfil" para personalizar a foto e, em startups e empresas,
 * também a capa.
 */
export function CartaoFotoDePerfil({
  tipo,
  id,
  nome,
}: Readonly<{ tipo: TipoDeFoto; id: string; nome: string }>) {
  const comCapa = tipo !== 'admin'

  return (
    <section
      aria-labelledby="foto-de-perfil-titulo"
      className="overflow-hidden rounded-card bg-surface shadow-sm"
    >
      {comCapa && (
        <div className="relative aspect-[4/1] min-h-28 w-full overflow-hidden bg-gradient-to-r from-brand-50 via-surface-2 to-brand-100">
          <CapaSobreGradiente tipo={tipo} id={id} />
        </div>
      )}

      <div className="flex flex-col items-start gap-4 p-5 sm:p-6">
        <AvatarDePerfil
          tipo={tipo}
          id={id}
          nome={nome}
          className={`size-24 text-3xl ${comCapa ? '-mt-16 ring-4 sm:-mt-[4.5rem]' : ''}`}
        />

        <div className="flex flex-col gap-1">
          <h2 id="foto-de-perfil-titulo" className="text-lg font-semibold text-ink-900">
            {comCapa ? 'Foto e capa do perfil' : 'Foto do perfil'}
          </h2>
          <p className="text-sm text-ink-500">
            JPG, PNG ou WebP de até 5 MB. A foto é cortada em círculo.
            {comCapa && ' A capa fica melhor em formato largo, como 1200 x 300.'}
          </p>
          {comCapa && (
            <p className="text-xs text-ink-500">As imagens ficam visíveis para outras pessoas.</p>
          )}
        </div>

        <div className="flex flex-wrap items-start gap-x-6 gap-y-3">
          <ControlesDeImagem tipo={tipo} id={id} imagem="photo" />
          {comCapa && <ControlesDeImagem tipo={tipo} id={id} imagem="cover" />}
        </div>
      </div>
    </section>
  )
}
