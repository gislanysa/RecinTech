import { AvatarDePerfil, CapaSobreGradiente, FotoSobreIniciais } from '@/components/FotoDePerfil.tsx'
import type { ContextoSessao } from '@/components/RotaProtegida.tsx'
import {
  SecaoCanvasStartup,
  SidebarResumoStartup,
} from '@/components/PerfilStartupCompartilhado.tsx'
import { CloseIcon, SearchIcon } from '@/components/icons.tsx'
import { useModalPerfilStartup } from '@/hooks/useModalPerfilStartup.ts'
import {
  calcularTempoAtuacao,
  normalizarUrlSite,
  traduzirEstagioStartup,
} from '@/lib/formatadores.ts'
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
    void listarStartups({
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

  const temFiltro = busca.trim() !== '' || area !== '' || apenasDestaque

  function limparFiltros() {
    setBusca('')
    setArea('')
    setApenasDestaque(false)
  }

  return (
    <div className="flex flex-col gap-6">
      <header>
        <h1 className="font-display text-2xl font-bold tracking-tight text-ink-900 sm:text-3xl">
          Catálogo
        </h1>
      </header>

      {/* Barra de filtros: busca, ordem e destaques numa linha só; áreas embaixo. */}
      <div className="flex flex-col gap-3 rounded-card border border-brand-100 bg-surface p-3 shadow-sm sm:p-4">
        <div className="flex flex-col gap-3 xl:flex-row xl:items-center">
          <div className="relative xl:flex-1">
            <SearchIcon className="pointer-events-none absolute left-3.5 top-1/2 size-4 -translate-y-1/2 text-ink-500" />
            <input
              id="mural-busca"
              type="search"
              value={busca}
              onChange={(e) => setBusca(e.target.value)}
              placeholder="Buscar por nome, serviço, tecnologia ou cidade…"
              aria-label="Buscar startups"
              className="h-11 w-full rounded-xl border border-brand-200 bg-surface pl-10 pr-4 text-sm text-ink-900 outline-none placeholder:text-ink-500 hover:border-brand-300 focus:border-transparent focus:ring-2 focus:ring-accent-500"
            />
          </div>
          <div className="flex flex-col gap-3 sm:flex-row sm:items-center">
            <div className="flex sm:flex-1 xl:w-60 xl:flex-none">
              <select
                id="mural-ordem"
                value={ordem}
                onChange={(e) => setOrdem(e.target.value as Ordem)}
                aria-label="Ordenar startups"
                className="h-11 w-full px-3.5 text-sm text-ink-900"
              >
                <option value="recentes">Mais recentes</option>
                <option value="destaques">Em destaque primeiro</option>
                <option value="relevancia">Mais relevantes</option>
                <option value="nome">Nome de A a Z</option>
              </select>
            </div>
            <button
              type="button"
              onClick={() => setApenasDestaque((v) => !v)}
              className={apenasDestaque ? 'btn btn-destaque h-11' : 'btn btn-secundario h-11'}
              aria-pressed={apenasDestaque}
            >
              Apenas destaques
            </button>
          </div>
        </div>

        {areas.length > 0 && (
          <fieldset
            className="m-0 flex flex-wrap gap-2 border-0 border-t border-brand-100 p-0 pt-3"
            aria-label="Filtrar por área"
          >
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
          </fieldset>
        )}
      </div>

      {!carregando && outras.length > 0 && (
        <div className="flex min-h-8 items-center justify-between gap-3">
          <p role="status" className="text-sm text-ink-500">
            {resultados.length === 1 ? '1 startup' : `${resultados.length} startups`}
          </p>
          {temFiltro && (
            <button
              type="button"
              onClick={limparFiltros}
              className="rounded-lg px-2 py-1 text-sm font-semibold text-brand-700 hover:bg-brand-100"
            >
              Limpar filtros
            </button>
          )}
        </div>
      )}

      {renderizarConteudoMural(carregando, resultados, outras.length === 0, setAberta)}

      {aberta && <PerfilNoMural key={aberta.id} startup={aberta} aoFechar={() => setAberta(null)} />}
    </div>
  )
}

function renderizarConteudoMural(
  carregando: boolean,
  resultados: StartupCatalogo[],
  catalogoVazio: boolean,
  aoAbrir: (startup: StartupCatalogo) => void,
) {
  if (carregando) {
    return (
      <div role="status" aria-busy="true">
        <span className="sr-only">Carregando o mural…</span>
        <div aria-hidden="true" className="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-3">
          {[0, 1, 2].map((i) => (
            <div key={i} className="h-64 animate-pulse rounded-card bg-surface shadow-sm" />
          ))}
        </div>
      </div>
    )
  }
  if (resultados.length === 0) {
    return (
      <div className="flex flex-col items-center gap-3 rounded-card border border-dashed border-brand-200 bg-surface px-6 py-14 text-center">
        <span className="grid size-12 place-items-center rounded-full bg-brand-50 text-brand-600">
          <SearchIcon className="size-5" />
        </span>
        <h2 className="font-display text-lg font-semibold text-ink-900">
          {catalogoVazio ? 'Ainda não há outras startups' : 'Nenhuma startup encontrada'}
        </h2>
        <p className="max-w-sm text-sm text-ink-500">
          {catalogoVazio
            ? 'Quando novas startups se cadastrarem, elas aparecem aqui.'
            : 'Tente outro termo de busca ou remova algum filtro.'}
        </p>
      </div>
    )
  }
  return (
    <ul className="grid grid-cols-1 gap-x-6 gap-y-10 pt-5 sm:grid-cols-2 lg:grid-cols-3">
      {resultados.map((startup) => (
        <li key={startup.id}>
          <CartaoMural startup={startup} aoAbrir={() => aoAbrir(startup)} />
        </li>
      ))}
    </ul>
  )
}

/*
From Uiverse.io by Kagamiie - https://uiverse.io/Kagamiie/funny-ladybug-49
MIT License, Copyright (c) Kagamiie (Kagami)
*/
function CartaoMural({
  startup,
  aoAbrir,
}: Readonly<{
  startup: StartupCatalogo
  aoAbrir: () => void
}>) {
  return (
    <article
      className={[
        'group flex h-full w-full flex-col rounded-lg text-left transition-all duration-300 hover:-translate-y-1',
        'shadow-[0_25px_50px_-15px_rgba(50,50,93,0.2),0_15px_30px_-20px_rgba(0,0,0,0.22)]',
        startup.emDestaque
          ? 'border border-accent-300 bg-surface ring-1 ring-accent-300'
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
              'relative flex h-32 w-[92%] items-start justify-between overflow-hidden rounded-lg p-4 shadow-[0_8px_24px_rgba(149,157,165,0.25)] transition-all duration-500 group-hover:scale-[1.02]',
              startup.emDestaque
                ? 'bg-gradient-to-br from-accent-100 via-accent-50 to-brand-100'
                : 'bg-gradient-to-r from-brand-50 via-surface-2 to-brand-100',
            ].join(' ')}
          >
            <CapaSobreGradiente tipo="startup" id={startup.id} />
            <span
              aria-hidden="true"
              className="relative grid size-14 place-items-center self-center overflow-hidden rounded-full bg-surface font-display text-lg font-semibold text-brand-700 shadow-sm ring-2 ring-surface"
            >
              {startup.initials}
              <FotoSobreIniciais tipo="startup" id={startup.id} />
            </span>
            {startup.emDestaque && (
              <span className="relative inline-flex items-center rounded-full bg-surface px-2.5 py-0.5 text-xs font-semibold text-accent-800 ring-1 ring-accent-300">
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

function Grupo({ titulo, itens }: Readonly<{ titulo: string; itens: string[] }>) {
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

function PerfilNoMural({ startup, aoFechar }: Readonly<{ startup: StartupCatalogo; aoFechar: () => void }>) {
  const { canvas, carregandoCanvas, aba, setAba } = useModalPerfilStartup(startup.id, aoFechar)

  const urlSite = normalizarUrlSite(startup.website)
  const rotuloEstagio = traduzirEstagioStartup(startup.stage)

  return (
    <dialog
      open
      aria-modal="true"
      aria-labelledby="mural-perfil-titulo"
      className="fixed inset-0 z-50 m-0 flex h-full w-full max-h-none max-w-none items-center justify-center border-0 bg-transparent p-3 sm:p-6"
    >
      <button
        type="button"
        aria-label="Fechar perfil"
        onClick={aoFechar}
        className="fixed inset-0 bg-ink-900/60 backdrop-blur-sm cursor-default"
      />
      <div className="relative z-10 flex max-h-[92vh] w-full max-w-4xl flex-col overflow-hidden rounded-2xl bg-surface shadow-2xl ring-1 ring-brand-100">
        <div className="overflow-y-auto">
          {/* Capa superior */}
          <div className="relative h-36 overflow-hidden bg-gradient-to-r from-brand-50 via-surface-2 to-brand-100 sm:h-44">
            <CapaSobreGradiente tipo="startup" id={startup.id} />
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
          <div className="border-b border-brand-100 px-6 pb-0">
            <div className="relative -mt-12 mb-3 flex justify-center">
              <AvatarDePerfil tipo="startup" id={startup.id} nome={startup.name} className="size-24 text-3xl ring-4" />
            </div>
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
                  className="btn btn-primario btn-sm"
                >
                  Ver página completa
                </a>
                {urlSite && (
                  <a
                    href={urlSite}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="btn btn-secundario btn-sm"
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
                <SecaoCanvasStartup canvas={canvas} carregando={carregandoCanvas} />
              )}
            </div>

            <SidebarResumoStartup startup={startup} urlSite={urlSite} rotuloEstagio={rotuloEstagio} />
          </div>
        </div>
      </div>
    </dialog>
  )
}
