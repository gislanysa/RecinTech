import type { ContextoSessao } from '@/components/RotaProtegida.tsx'
import { CloseIcon, SparklesIcon } from '@/components/icons.tsx'
import { BLOCOS_CANVAS, carregarCanvas, canvasVazio, temConteudo, type CanvasStartup } from '@/lib/canvas.ts'
import { calcularTempoAtuacao } from '@/lib/formatadores.ts'
import { listarStartups, type StartupCatalogo } from '@/lib/startups.ts'
import { useEffect, useMemo, useState } from 'react'
import { useOutletContext } from 'react-router-dom'

type Ordem = 'recentes' | 'destaques' | 'relevancia' | 'nome'

function textoDaStartup(s: StartupCatalogo): string {
  return [s.name, s.tagline, s.area, s.city, ...s.services, ...s.technologies, ...s.segments]
    .join(' ')
    .toLowerCase()
}

/**
 * Catálogo interno em formato de mural.
 *
 * Fica dentro do layout do dashboard (rota protegida), ao contrário de
 * `/startups`, que é a vitrine pública. Os cartões ficam em colunas com
 * alturas livres, como post-its num quadro, e abrem o perfil num painel.
 */
export default function MuralStartups() {
  const { conta } = useOutletContext<ContextoSessao>()
  const [todas, setTodas] = useState<StartupCatalogo[]>([])
  const [carregando, setCarregando] = useState(true)
  const [busca, setBusca] = useState('')
  const [area, setArea] = useState('')
  const [apenasDestaque, setApenasDestaque] = useState(false)
  const [ordem, setOrdem] = useState<Ordem>('recentes')
  const [aberta, setAberta] = useState<StartupCatalogo | null>(null)

  useEffect(() => {
    let ativo = true
    listarStartups({
      limit: 50,
      offset: 0,
      aoAtualizar: (startup) => {
        if (ativo) setTodas((atual) => atual.map((s) => (s.id === startup.id ? startup : s)))
      },
    }).then((dados) => {
      if (!ativo) return
      setTodas(dados)
      setCarregando(false)
    })
    return () => {
      ativo = false
    }
  }, [])

  const outras = useMemo(() => todas.filter((s) => s.id !== conta.id), [todas, conta.id])
  const areas = useMemo(
    () => [...new Set(outras.map((s) => s.area).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
    [outras],
  )

  const resultados = useMemo(() => {
    const termo = busca.trim().toLowerCase()
    const filtradas = outras.filter(
      (s) =>
        (!area || s.area === area) &&
        (!apenasDestaque || s.emDestaque) &&
        (!termo || textoDaStartup(s).includes(termo)),
    )
    if (ordem === 'destaques') {
      return [...filtradas].sort(
        (a, b) => (b.emDestaque ? 1 : 0) - (a.emDestaque ? 1 : 0) || b.relevance - a.relevance,
      )
    }
    if (ordem === 'nome') return [...filtradas].sort((a, b) => a.name.localeCompare(b.name, 'pt-BR'))
    if (ordem === 'relevancia') return [...filtradas].sort((a, b) => b.relevance - a.relevance)
    return [...filtradas].sort((a, b) => b.created_at.localeCompare(a.created_at))
  }, [outras, busca, area, apenasDestaque, ordem])

  return (
    <div className="flex flex-col gap-6">
      <header>
        <h1 className="font-display text-2xl font-bold tracking-tight text-ink-900 sm:text-3xl">
          Catálogo
        </h1>
      </header>

      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <input
          id="mural-busca"
          type="search"
          value={busca}
          onChange={(e) => setBusca(e.target.value)}
          placeholder="Buscar por nome, serviço, tecnologia ou cidade…"
          aria-label="Buscar startups"
          className="w-full rounded-xl border border-brand-200 bg-surface px-4 py-2.5 text-sm text-ink-900 outline-none placeholder:text-ink-500/60 focus:border-transparent focus:ring-2 focus:ring-accent-500 sm:max-w-md sm:flex-1"
        />
        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => setApenasDestaque((v) => !v)}
            className={[
              'inline-flex items-center gap-1.5 rounded-xl border px-3.5 py-2 text-sm font-semibold transition-all',
              apenasDestaque
                ? 'border-amber-400 bg-amber-50 text-amber-900 shadow-sm ring-1 ring-amber-300'
                : 'border-brand-200 bg-surface text-ink-900 hover:bg-brand-50',
            ].join(' ')}
            aria-pressed={apenasDestaque}
          >
            <span>Apenas destaques</span>
          </button>
          <select
            id="mural-ordem"
            value={ordem}
            onChange={(e) => setOrdem(e.target.value as Ordem)}
            aria-label="Ordenar startups"
            className="rounded-xl border border-brand-200 bg-surface px-3.5 py-2.5 text-sm text-ink-900 outline-none focus:ring-2 focus:ring-accent-500"
          >
            <option value="recentes">Mais recentes</option>
            <option value="destaques">Em destaque primeiro</option>
            <option value="relevancia">Mais relevantes</option>
            <option value="nome">Nome A–Z</option>
          </select>
        </div>
      </div>

      {areas.length > 0 && (
        <div className="flex flex-wrap gap-2" role="group" aria-label="Filtrar por área">
          {['', ...areas].map((a) => {
            const ativo = area === a
            return (
              <button
                key={a || 'todas'}
                type="button"
                aria-pressed={ativo}
                onClick={() => setArea(a)}
                className={[
                  'rounded-full px-3.5 py-1.5 text-xs font-medium ring-1 transition-colors',
                  ativo
                    ? 'bg-brand-600 text-white ring-brand-700'
                    : 'bg-brand-50 text-ink-700 ring-brand-200 hover:bg-brand-100',
                ].join(' ')}
              >
                {a || 'Todas'}
              </button>
            )
          })}
        </div>
      )}

      {carregando ? (
        <p className="text-sm text-ink-500">Carregando o mural…</p>
      ) : resultados.length === 0 ? (
        <p className="rounded-card bg-surface px-6 py-14 text-center text-sm text-ink-500 shadow-sm">
          Nenhuma startup encontrada com esses filtros.
        </p>
      ) : (
        <ul className="grid grid-cols-1 gap-x-6 gap-y-10 pt-5 sm:grid-cols-2 lg:grid-cols-3">
          {resultados.map((startup) => (
            <li key={startup.id}>
              <CartaoMural startup={startup} aoAbrir={() => setAberta(startup)} />
            </li>
          ))}
        </ul>
      )}

      {aberta && <PerfilNoMural key={aberta.id} startup={aberta} aoFechar={() => setAberta(null)} />}
    </div>
  )
}

/*
From Uiverse.io by Kagamiie - https://uiverse.io/Kagamiie/funny-ladybug-49
MIT License, Copyright (c) Kagamiie (Kagami)
*/
function CartaoMural({
  startup,
  aoAbrir,
}: {
  startup: StartupCatalogo
  aoAbrir: () => void
}) {
  return (
    <article
      className={[
        'group flex h-full w-full flex-col rounded-lg text-left transition-all duration-300 hover:-translate-y-1',
        'shadow-[0_25px_50px_-15px_rgba(50,50,93,0.2),0_15px_30px_-20px_rgba(0,0,0,0.22)]',
        startup.emDestaque
          ? 'border-2 border-amber-300 bg-gradient-to-b from-amber-50/20 to-surface ring-1 ring-amber-200'
          : 'bg-surface',
      ].join(' ')}
    >
      <button
        type="button"
        onClick={aoAbrir}
        aria-label={`Ver perfil de ${startup.name}`}
        className="flex h-full w-full flex-col text-left focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-accent-600 rounded-lg"
      >
        <div className="relative -top-5 flex h-28 justify-center px-3">
          <div
            className={[
              'flex h-32 w-[92%] items-start justify-end rounded-lg p-4 shadow-[0_8px_24px_rgba(149,157,165,0.25)] transition-all duration-500 group-hover:scale-[1.02]',
              startup.emDestaque
                ? 'bg-gradient-to-br from-amber-100 via-amber-50 to-brand-100'
                : 'bg-gradient-to-r from-brand-50 via-surface-2 to-brand-100',
            ].join(' ')}
          >
            {startup.emDestaque && (
              <span className="inline-flex items-center gap-1 rounded-full bg-amber-100/95 px-2.5 py-0.5 text-[11px] font-semibold text-amber-900 ring-1 ring-amber-300">
                <SparklesIcon className="size-3 text-amber-600" />
                Destaque
              </span>
            )}
          </div>
        </div>

        <div className="flex flex-1 flex-col gap-3 px-6 pb-6 pt-2">
          <div>
            <div className="flex items-center justify-between gap-2">
              <h2 className="truncate font-display text-lg font-medium text-ink-900">{startup.name}</h2>
              {startup.area && (
                <span className="shrink-0 text-xs font-light text-ink-500">{startup.area}</span>
              )}
            </div>
            <p className="mt-0.5 truncate text-xs text-ink-500">
              {`${startup.city}, ${startup.state}`}
            </p>
          </div>

          {startup.tagline && (
            <p className="line-clamp-2 text-sm text-ink-700">{startup.tagline}</p>
          )}

          {startup.services.length > 0 && (
            <div className="flex flex-wrap gap-1.5">
              {startup.services.slice(0, 3).map((s) => (
                <span key={s} className="rounded-lg bg-brand-50 px-2 py-0.5 text-xs text-brand-700">
                  {s}
                </span>
              ))}
            </div>
          )}

          {startup.technologies.length > 0 && (
            <p className="truncate text-xs text-ink-500">{startup.technologies.slice(0, 4).join(' · ')}</p>
          )}

          <p className="mt-auto pt-2 text-xs font-medium text-brand-600 group-hover:underline">Ver perfil</p>
        </div>
      </button>
    </article>
  )
}

function Grupo({ titulo, itens }: { titulo: string; itens: string[] }) {
  if (itens.length === 0) return null
  return (
    <div>
      <h3 className="text-sm font-semibold text-ink-900">{titulo}</h3>
      <div className="mt-2.5 flex flex-wrap gap-2">
        {itens.map((item) => (
          <span
            key={item}
            className="inline-flex items-center gap-1 rounded-full border border-brand-200 bg-surface-2/70 px-3 py-1 text-xs font-medium text-ink-700"
          >
            {item}
          </span>
        ))}
      </div>
    </div>
  )
}

function PerfilNoMural({ startup, aoFechar }: { startup: StartupCatalogo; aoFechar: () => void }) {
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

  let urlSite = ''
  if (startup.website) {
    urlSite = startup.website.startsWith('http')
      ? startup.website
      : `https://${startup.website}`
  }

  let rotuloEstagio: string = startup.stage
  if (startup.stage === 'scaling') rotuloEstagio = 'Escala'
  else if (startup.stage === 'traction') rotuloEstagio = 'Tração'

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="mural-perfil-titulo"
      className="fixed inset-0 z-50 flex items-center justify-center p-3 sm:p-6"
    >
      <div onClick={aoFechar} className="fixed inset-0 bg-ink-900/60 backdrop-blur-sm" />
      <div className="relative z-10 flex max-h-[92vh] w-full max-w-4xl flex-col overflow-hidden rounded-2xl bg-surface shadow-2xl ring-1 ring-brand-100">
        <div className="overflow-y-auto">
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
              <h2 id="mural-perfil-titulo" className="font-display text-2xl font-bold text-ink-900">
                {startup.name}
              </h2>
              {startup.tagline && (
                <p className="mx-auto mt-1.5 max-w-xl text-sm text-ink-600">{startup.tagline}</p>
              )}
              <p className="mt-2 text-xs text-ink-500">
                {[
                  `${startup.city}, ${startup.state}`,
                  calcularTempoAtuacao(startup.created_at),
                  startup.area,
                ]
                  .filter(Boolean)
                  .join(' · ')}
              </p>

              {/* Contadores e ações */}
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
                {urlSite && (
                  <a
                    href={urlSite}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="rounded-lg border border-brand-200 bg-surface px-4 py-1.5 text-xs font-semibold text-ink-700 transition-colors hover:bg-surface-2"
                  >
                    Site
                  </a>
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
              {aba === 'perfil' ? (
                <>
                  <div>
                    <h3 className="text-base font-bold text-ink-900">Sobre</h3>
                    <p className="mt-2 whitespace-pre-line text-sm leading-relaxed text-ink-700">
                      {startup.description?.trim() ||
                        startup.tagline ||
                        'Esta startup ainda não escreveu uma descrição.'}
                    </p>
                  </div>

                  <Grupo titulo="Serviços" itens={startup.services} />
                  <Grupo titulo="Tecnologias" itens={startup.technologies} />
                  <Grupo titulo="Segmentos de atuação" itens={startup.segments} />
                </>
              ) : (
                <div>
                  <h3 className="text-base font-bold text-ink-900">
                    Modelo de negócio (Business Model Canvas)
                  </h3>
                  {carregandoCanvas ? (
                    <div className="mt-3 animate-pulse rounded-xl bg-surface-2 p-5 text-center text-xs text-ink-400">
                      Carregando Business Model Canvas…
                    </div>
                  ) : temConteudo(canvas) ? (
                    <dl className="mt-4 grid gap-3 sm:grid-cols-2">
                      {BLOCOS_CANVAS.map(({ chave, titulo }) => {
                        const texto = canvas[chave].trim()
                        return (
                          <div
                            key={chave}
                            className="flex min-h-[85px] flex-col rounded-xl border border-brand-100 bg-surface-2/60 p-3 shadow-xs"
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
                    <div className="mt-4 rounded-xl border border-dashed border-brand-200 bg-surface-2/60 p-5 text-center">
                      <p className="text-xs text-ink-500">
                        Esta startup ainda não preencheu o Business Model Canvas.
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
                  {rotuloEstagio && (
                    <span className="rounded-lg bg-surface-2 px-2.5 py-1 text-xs font-medium text-ink-700 ring-1 ring-brand-100">
                      {rotuloEstagio}
                    </span>
                  )}
                </div>
              </div>
            </aside>
          </div>
        </div>
      </div>
    </div>
  )
}
