import { SparklesIcon } from '@/components/icons.tsx'
import { BLOCOS_CANVAS, temConteudo, type CanvasStartup } from '@/lib/canvas.ts'
import type { StartupCatalogo } from '@/lib/startups.ts'

export function SecaoCanvasStartup({
  canvas,
  carregando,
}: Readonly<{
  canvas: CanvasStartup
  carregando: boolean
}>) {
  let conteudoCanvas = (
    <div className="mt-4 rounded-xl border border-dashed border-brand-200 bg-surface-2/60 p-5 text-center">
      <p className="text-xs text-ink-500">
        Esta startup ainda não preencheu o Business Model Canvas.
      </p>
    </div>
  )

  if (carregando) {
    conteudoCanvas = (
      <div className="mt-3 animate-pulse rounded-xl bg-surface-2 p-5 text-center text-xs text-ink-400">
        Carregando Business Model Canvas…
      </div>
    )
  } else if (temConteudo(canvas)) {
    conteudoCanvas = (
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
    )
  }

  return (
    <div>
      <h3 className="text-base font-bold text-ink-900">
        Modelo de negócio (Business Model Canvas)
      </h3>
      {conteudoCanvas}
    </div>
  )
}

export function SidebarResumoStartup({
  startup,
  urlSite,
  rotuloEstagio,
}: Readonly<{
  startup: StartupCatalogo
  urlSite: string
  rotuloEstagio: string
}>) {
  return (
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
  )
}
