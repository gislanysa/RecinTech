import Botao from '@/components/Botao.tsx'
import { CheckIcon, CloseIcon, SparklesIcon } from '@/components/icons.tsx'
import { BLOCOS_CANVAS, carregarCanvas, canvasVazio, temConteudo, type CanvasStartup } from '@/lib/canvas.ts'
import { enviarConviteReuniao, type Demanda } from '@/lib/demandas.ts'
import { calcularTempoAtuacao } from '@/lib/formatadores.ts'
import type { StartupCatalogo } from '@/lib/startups.ts'
import { useEffect, useState } from 'react'

type ModalPerfilStartupProps = {
  startup: StartupCatalogo | null
  demandas: Demanda[]
  demandaSugeridaId?: string
  companyId: string
  aoFechar: () => void
  onConviteEnviado?: () => void
}

export default function ModalPerfilStartup(props: ModalPerfilStartupProps) {
  if (!props.startup) return null
  return <ConteudoModalPerfilStartup key={props.startup.id} {...props} startup={props.startup} />
}

function ConteudoModalPerfilStartup({
  startup,
  demandas,
  demandaSugeridaId,
  companyId,
  aoFechar,
  onConviteEnviado,
}: ModalPerfilStartupProps & { startup: StartupCatalogo }) {
  const [demandaSelecionada, setDemandaSelecionada] = useState(
    demandaSugeridaId ?? (demandas[0]?.id ?? ''),
  )
  const [mensagem, setMensagem] = useState('')
  const [enviando, setEnviando] = useState(false)
  const [conviteSucesso, setConviteSucesso] = useState(false)
  const [mostrarFormReuniao, setMostrarFormReuniao] = useState(false)
  const [erroEnvio, setErroEnvio] = useState('')
  const [canvas, setCanvas] = useState<CanvasStartup>(() => canvasVazio())
  const [carregandoCanvas, setCarregandoCanvas] = useState(true)
  const [aba, setAba] = useState<'perfil' | 'canvas'>('perfil')

  useEffect(() => {
    let ativo = true
    carregarCanvas(startup.id)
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
  }, [startup.id])

  useEffect(() => {
    const aoTeclar = (e: KeyboardEvent) => {
      if (e.key === 'Escape') aoFechar()
    }
    window.addEventListener('keydown', aoTeclar)
    return () => window.removeEventListener('keydown', aoTeclar)
  }, [aoFechar])

  async function handleEnviarConvite(e: React.FormEvent) {
    e.preventDefault()
    if (!startup) return
    setEnviando(true)
    setErroEnvio('')

    try {
      const demandaObj = demandas.find((d) => d.id === demandaSelecionada)
      await enviarConviteReuniao(companyId, {
        startupId: startup.id,
        startupNome: startup.name,
        demandaId: demandaObj?.id,
        demandaTitulo: demandaObj?.titulo,
        mensagem: mensagem.trim() || undefined,
      })
      setConviteSucesso(true)
      setMostrarFormReuniao(false)
      onConviteEnviado?.()
    } catch {
      setErroEnvio('Erro ao enviar convite. Tente novamente.')
    } finally {
      setEnviando(false)
    }
  }

  const estagioCurto = startup.stage === 'scaling' ? 'Escala' : 'Tração'
  const urlSite = startup.website
    ? startup.website.startsWith('http')
      ? startup.website
      : `https://${startup.website}`
    : ''

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="perfil-startup-titulo"
      className="fixed inset-0 z-50 flex items-center justify-center p-3 sm:p-6"
    >
      {/* Backdrop */}
      <div
        onClick={aoFechar}
        className="fixed inset-0 bg-ink-900/60 backdrop-blur-sm transition-opacity"
      />

      {/* Card ampliado no padrão visual do catálogo */}
      <div className="relative z-10 flex max-h-[92vh] w-full max-w-4xl flex-col overflow-hidden rounded-2xl bg-surface shadow-2xl ring-1 ring-brand-100">
        <div className="flex-1 overflow-y-auto">
          {/* Capa superior */}
          <div className="relative h-28 bg-gradient-to-r from-brand-50 via-surface-2 to-brand-100">
            <button
              type="button"
              onClick={aoFechar}
              aria-label="Fechar perfil"
              className="absolute right-4 top-4 grid size-9 place-items-center rounded-full bg-surface/85 text-ink-600 shadow-sm backdrop-blur-sm transition-colors hover:bg-surface hover:text-ink-900"
            >
              <CloseIcon className="size-5" />
            </button>
          </div>

          {/* Cabeçalho centralizado */}
          <div className="border-b border-brand-100 px-6 pb-0 pt-6">
            <div className="text-center">
              <h2
                id="perfil-startup-titulo"
                className="font-display text-2xl font-bold text-ink-900"
              >
                {startup.name}
              </h2>
              {startup.tagline && (
                <p className="mx-auto mt-1.5 max-w-xl text-sm text-ink-600">{startup.tagline}</p>
              )}
              <p className="mt-2 text-xs text-ink-500">
                {[
                  `${startup.city}, ${startup.state}`,
                  calcularTempoAtuacao(startup.created_at),
                  estagioCurto,
                ]
                  .filter(Boolean)
                  .join(' · ')}
              </p>

              {/* Contadores centralizados e ações */}
              <div className="mt-4 flex flex-wrap items-center justify-center gap-6">
                <div className="text-center">
                  <p className="text-sm font-bold text-ink-900">{startup.services.length}</p>
                  <p className="text-[11px] text-ink-500">Serviços</p>
                </div>
                <div className="text-center">
                  <p className="text-sm font-bold text-ink-900">{startup.technologies.length}</p>
                  <p className="text-[11px] text-ink-500">Tecnologias</p>
                </div>
                <a
                  href={`/startups/${startup.id}`}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="rounded-lg bg-brand-600 px-4 py-1.5 text-xs font-semibold text-white shadow-xs transition-colors hover:bg-brand-700"
                >
                  Ver página completa
                </a>
                {!conviteSucesso && !mostrarFormReuniao && (
                  <button
                    type="button"
                    onClick={() => setMostrarFormReuniao(true)}
                    className="rounded-lg border border-brand-200 bg-surface px-4 py-1.5 text-xs font-semibold text-brand-700 transition-colors hover:bg-brand-50"
                  >
                    Convidar para reunião
                  </button>
                )}
              </div>

              {/* Abas */}
              <div className="mt-5 flex justify-center gap-8">
                <button
                  type="button"
                  onClick={() => setAba('perfil')}
                  className={[
                    'border-b-2 pb-3 text-sm font-semibold transition-colors',
                    aba === 'perfil'
                      ? 'border-ink-900 text-ink-900'
                      : 'border-transparent text-ink-500 hover:text-ink-800',
                  ].join(' ')}
                >
                  Perfil
                </button>
                <button
                  type="button"
                  onClick={() => setAba('canvas')}
                  className={[
                    'border-b-2 pb-3 text-sm font-semibold transition-colors',
                    aba === 'canvas'
                      ? 'border-ink-900 text-ink-900'
                      : 'border-transparent text-ink-500 hover:text-ink-800',
                  ].join(' ')}
                >
                  Business Model Canvas
                </button>
              </div>
            </div>
          </div>

          {/* Corpo em 2 colunas */}
          <div className="grid gap-6 bg-surface-2/40 p-6 lg:grid-cols-3">
            {/* Coluna principal */}
            <div className="space-y-6 rounded-xl border border-brand-100 bg-surface p-6 lg:col-span-2">
              {/* Mensagem de sucesso do convite */}
              {conviteSucesso && (
                <div
                  role="status"
                  className="flex items-center gap-3 rounded-xl bg-emerald-50 p-4 text-sm text-emerald-800 ring-1 ring-emerald-200"
                >
                  <div className="grid size-6 shrink-0 place-items-center rounded-full bg-emerald-600 text-white">
                    <CheckIcon className="size-4" />
                  </div>
                  <div>
                    <p className="font-semibold">Convite para reunião enviado com sucesso!</p>
                    <p className="text-xs text-emerald-700">
                      A startup foi notificada e o convite está registrado na aba de Conexões.
                    </p>
                  </div>
                </div>
              )}

              {/* Formulário de convite para reunião (quando acionado) */}
              {mostrarFormReuniao && !conviteSucesso && (
                <form
                  onSubmit={handleEnviarConvite}
                  className="flex flex-col gap-3 rounded-2xl border border-brand-200 bg-brand-50/50 p-4 sm:p-5"
                >
                  <h4 className="font-display text-sm font-semibold text-ink-900">
                    Convidar {startup.name} para uma reunião
                  </h4>

                  {demandas.length > 0 && (
                    <div>
                      <label
                        htmlFor="convite-demanda"
                        className="block text-xs font-medium text-ink-700"
                      >
                        Vincular a uma demanda da sua empresa:
                      </label>
                      <select
                        id="convite-demanda"
                        value={demandaSelecionada}
                        onChange={(e) => setDemandaSelecionada(e.target.value)}
                        className="mt-1 w-full rounded-xl border border-brand-200 bg-surface px-3 py-2 text-xs text-ink-900 outline-none focus:ring-2 focus:ring-accent-500"
                      >
                        {demandas.map((d) => (
                          <option key={d.id} value={d.id}>
                            {d.titulo} ({d.segmento})
                          </option>
                        ))}
                      </select>
                    </div>
                  )}

                  <div>
                    <label
                      htmlFor="convite-mensagem"
                      className="block text-xs font-medium text-ink-700"
                    >
                      Mensagem de apresentação (opcional):
                    </label>
                    <textarea
                      id="convite-mensagem"
                      rows={2}
                      value={mensagem}
                      onChange={(e) => setMensagem(e.target.value)}
                      placeholder="Olá! Gostaríamos de conversar sobre nossa demanda tecnológica..."
                      className="mt-1 w-full rounded-xl border border-brand-200 bg-surface px-3 py-2 text-xs text-ink-900 outline-none focus:ring-2 focus:ring-accent-500"
                    />
                  </div>

                  {erroEnvio && (
                    <p role="alert" className="text-xs text-red-500">
                      {erroEnvio}
                    </p>
                  )}

                  <div className="flex items-center justify-end gap-2 pt-2">
                    <button
                      type="button"
                      onClick={() => setMostrarFormReuniao(false)}
                      disabled={enviando}
                      className="rounded-lg px-3 py-1.5 text-xs font-medium text-ink-700 hover:bg-brand-100"
                    >
                      Cancelar
                    </button>
                    <Botao type="submit" disabled={enviando}>
                      {enviando ? 'Enviando convite…' : 'Confirmar convite'}
                    </Botao>
                  </div>
                </form>
              )}

              {aba === 'perfil' ? (
                <>
                  <div>
                    <h3 className="text-base font-bold text-ink-900">Sobre</h3>
                    <p className="mt-2 whitespace-pre-line text-sm leading-relaxed text-ink-700">
                      {startup.description ||
                        startup.tagline ||
                        'Nenhuma descrição detalhada informada pela startup.'}
                    </p>
                  </div>

                  <div>
                    <h3 className="text-sm font-semibold text-ink-900">Serviços</h3>
                    <div className="mt-2.5 flex flex-wrap gap-2">
                      {startup.services.length > 0 ? (
                        startup.services.map((srv) => (
                          <span
                            key={srv}
                            className="inline-flex items-center rounded-full border border-brand-200 bg-surface-2/70 px-3 py-1 text-xs font-medium text-ink-700"
                          >
                            {srv}
                          </span>
                        ))
                      ) : (
                        <span className="text-xs text-ink-500">Nenhum serviço listado</span>
                      )}
                    </div>
                  </div>

                  <div>
                    <h3 className="text-sm font-semibold text-ink-900">Tecnologias</h3>
                    <div className="mt-2.5 flex flex-wrap gap-2">
                      {startup.technologies.length > 0 ? (
                        startup.technologies.map((tec) => (
                          <span
                            key={tec}
                            className="inline-flex items-center rounded-full border border-brand-200 bg-surface-2/70 px-3 py-1 text-xs font-medium text-ink-700"
                          >
                            {tec}
                          </span>
                        ))
                      ) : (
                        <span className="text-xs text-ink-500">Nenhuma tecnologia listada</span>
                      )}
                    </div>
                  </div>

                  <div>
                    <h3 className="text-sm font-semibold text-ink-900">Segmentos de atuação</h3>
                    <div className="mt-2.5 flex flex-wrap gap-2">
                      {startup.segments.length > 0 ? (
                        startup.segments.map((seg) => (
                          <span
                            key={seg}
                            className="inline-flex items-center rounded-full border border-brand-200 bg-surface-2/70 px-3 py-1 text-xs font-medium text-ink-700"
                          >
                            {seg}
                          </span>
                        ))
                      ) : (
                        <span className="text-xs text-ink-500">Nenhum segmento listado</span>
                      )}
                    </div>
                  </div>

                  <div className="border-t border-brand-100 pt-5">
                    <h3 className="text-xs font-semibold uppercase tracking-wider text-ink-500">
                      Avaliações de empresas parceiras
                    </h3>
                    <div className="mt-2 rounded-xl border border-dashed border-brand-200 bg-surface-2/60 p-4 text-center">
                      <p className="text-xs text-ink-500">
                        Esta startup ainda não possui avaliações públicas registradas na plataforma.
                      </p>
                      <p className="mt-1 text-[11px] text-ink-500/80">
                        As avaliações são geradas após a conclusão de projetos ou conexões verificadas.
                      </p>
                    </div>
                  </div>

                  <div className="border-t border-brand-100 pt-5">
                    <h3 className="text-xs font-semibold uppercase tracking-wider text-ink-500">
                      Cases de sucesso e projetos realizados
                    </h3>
                    <div className="mt-2 rounded-xl border border-dashed border-brand-200 bg-surface-2/60 p-4 text-center">
                      <p className="text-xs text-ink-500">
                        Esta startup ainda não possui cases de sucesso publicados no catálogo.
                      </p>
                    </div>
                  </div>
                </>
              ) : (
                <div>
                  <h3 className="text-base font-bold text-ink-900">
                    Modelo de negócio (Business Model Canvas)
                  </h3>
                  {carregandoCanvas ? (
                    <div className="mt-3 animate-pulse rounded-xl bg-surface-2 p-6 text-center text-xs text-ink-400">
                      Carregando Business Model Canvas…
                    </div>
                  ) : temConteudo(canvas) ? (
                    <dl className="mt-4 grid gap-3 sm:grid-cols-2">
                      {BLOCOS_CANVAS.map(({ chave, titulo }) => {
                        const texto = canvas[chave].trim()
                        return (
                          <div
                            key={chave}
                            className="flex min-h-[90px] flex-col rounded-xl border border-brand-100 bg-surface-2/60 p-3 shadow-xs"
                          >
                            <dt className="text-[11px] font-semibold uppercase tracking-wide text-ink-500">
                              {titulo}
                            </dt>
                            <dd
                              className={
                                texto
                                  ? 'mt-1 flex-1 whitespace-pre-line text-xs leading-relaxed text-ink-800'
                                  : 'mt-1 flex-1 text-xs italic text-ink-400'
                              }
                            >
                              {texto || 'Não informado'}
                            </dd>
                          </div>
                        )
                      })}
                    </dl>
                  ) : (
                    <div className="mt-4 rounded-xl border border-dashed border-brand-200 bg-surface-2/60 p-4 text-center">
                      <p className="text-xs text-ink-500">
                        Esta startup ainda não preencheu os blocos do Business Model Canvas.
                      </p>
                    </div>
                  )}
                </div>
              )}
            </div>

            {/* Sidebar direita */}
            <aside className="space-y-4">
              {urlSite && (
                <div className="rounded-xl border border-brand-100 bg-surface p-4">
                  <h3 className="text-sm font-bold text-ink-900">Página inicial</h3>
                  <a
                    href={urlSite}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="mt-2.5 flex items-center justify-between rounded-lg border border-brand-100 bg-surface-2/60 px-3 py-2 text-xs font-medium text-ink-700 transition-colors hover:border-brand-200 hover:text-brand-700"
                  >
                    <span className="truncate">{startup.website.replace(/^https?:\/\//, '')}</span>
                    <span className="ml-2 shrink-0 text-brand-600">↗</span>
                  </a>
                </div>
              )}

              <div className="rounded-xl border border-brand-100 bg-surface p-4">
                <h3 className="text-sm font-bold text-ink-900">Resumo da Startup</h3>
                <ul className="mt-3 space-y-2.5">
                  <li className="flex items-center justify-between rounded-lg bg-surface-2/70 px-3 py-2 text-xs">
                    <span className="font-bold text-brand-700">{startup.services.length}</span>
                    <span className="text-ink-500">Serviços</span>
                  </li>
                  <li className="flex items-center justify-between rounded-lg bg-surface-2/70 px-3 py-2 text-xs">
                    <span className="font-bold text-emerald-700">{startup.technologies.length}</span>
                    <span className="text-ink-500">Tecnologias</span>
                  </li>
                  <li className="flex items-center justify-between rounded-lg bg-surface-2/70 px-3 py-2 text-xs">
                    <span className="font-bold text-accent-700">{startup.segments.length}</span>
                    <span className="text-ink-500">Segmentos</span>
                  </li>
                </ul>
              </div>

              <div className="rounded-xl border border-brand-100 bg-surface p-4">
                <h3 className="text-sm font-bold text-ink-900">Selos e Modalidade</h3>
                <div className="mt-3 flex flex-wrap gap-2">
                  {startup.emDestaque && (
                    <span className="inline-flex items-center gap-1 rounded-lg bg-amber-100 px-2.5 py-1 text-xs font-semibold text-amber-900 ring-1 ring-amber-300">
                      <SparklesIcon className="size-3.5 text-amber-600" />
                      Destaque
                    </span>
                  )}
                  {startup.remote && (
                    <span className="rounded-lg bg-brand-50 px-2.5 py-1 text-xs font-medium text-brand-800 ring-1 ring-brand-200">
                      Remoto
                    </span>
                  )}
                  {startup.onsite && (
                    <span className="rounded-lg bg-emerald-50 px-2.5 py-1 text-xs font-medium text-emerald-800 ring-1 ring-emerald-200">
                      Presencial
                    </span>
                  )}
                  <span className="rounded-lg bg-surface-2 px-2.5 py-1 text-xs font-medium text-ink-700 ring-1 ring-brand-100">
                    {estagioCurto}
                  </span>
                </div>
              </div>
            </aside>
          </div>
        </div>

        {/* Rodapé com Ações do perfil */}
        <div className="flex items-center justify-between border-t border-brand-100 bg-surface-2/40 p-4 sm:p-5">
          <button
            type="button"
            onClick={aoFechar}
            className="rounded-xl px-4 py-2 text-sm font-medium text-ink-700 transition-colors hover:bg-brand-50 hover:text-ink-900"
          >
            Fechar
          </button>

          {!conviteSucesso && !mostrarFormReuniao && (
            <Botao onClick={() => setMostrarFormReuniao(true)}>
              Convidar para reunião
            </Botao>
          )}
        </div>
      </div>
    </div>
  )
}
