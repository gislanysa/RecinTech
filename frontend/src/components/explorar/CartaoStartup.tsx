import { CapaSobreGradiente, FotoSobreIniciais } from '@/components/FotoDePerfil.tsx'
import type { StartupCatalogo } from '@/lib/startups.ts'
import { Link } from 'react-router-dom'

const CORES_AVATAR = ['bg-brand-600', 'bg-accent-600', 'bg-brand-800', 'bg-ink-700', 'bg-brand-400', 'bg-accent-700']

function corAvatar(identificador: string): string {
  const soma = [...identificador].reduce((acc, char) => acc + char.charCodeAt(0), 0)
  return CORES_AVATAR[soma % CORES_AVATAR.length]
}

export function AvatarStartup({
  startup,
  tamanho = 'md',
  borrada = false,
}: {
  startup: StartupCatalogo
  tamanho?: 'md' | 'lg'
  /** Visitante sem login vê a foto borrada, como o nome da startup. */
  borrada?: boolean
}) {
  return (
    <span
      className={[
        'relative grid shrink-0 place-items-center overflow-hidden rounded-full font-display font-bold text-white',
        corAvatar(startup.id || startup.name),
        tamanho === 'lg' ? 'size-16 text-xl' : 'size-12 text-sm',
      ].join(' ')}
    >
      {startup.initials}
      <span className={borrada ? 'absolute inset-0 scale-110 blur-[5px]' : 'absolute inset-0'}>
        <FotoSobreIniciais tipo="startup" id={startup.id} />
      </span>
    </span>
  )
}

export default function CartaoStartup({
  startup,
  isAutenticado = false,
}: {
  startup: StartupCatalogo
  isAutenticado?: boolean
}) {
  return (
    <article
      className={[
        'flex h-full flex-col gap-4 rounded-card p-5 transition-all hover:-translate-y-0.5 hover:shadow-sm',
        startup.emDestaque
          ? 'border-2 border-amber-300 bg-gradient-to-b from-amber-50/30 to-surface shadow-xs ring-1 ring-amber-200 hover:border-amber-400'
          : 'border border-gray-200 bg-surface hover:border-gray-300',
      ].join(' ')}
    >
      {/* Capa da startup: sem imagem enviada, fica o gradiente. */}
      <div className="relative -mx-5 -mt-5 h-24 shrink-0 overflow-hidden rounded-t-card bg-gradient-to-r from-brand-50 via-surface-2 to-brand-100">
        <div className={isAutenticado ? 'absolute inset-0' : 'absolute inset-0 scale-110 blur-md'}>
          <CapaSobreGradiente tipo="startup" id={startup.id} />
        </div>
        {startup.emDestaque && (
          <div className="absolute left-3 top-3 flex items-center gap-1.5 rounded-full bg-amber-100 px-2.5 py-0.5 text-[11px] font-semibold text-amber-900 ring-1 ring-amber-300">
            <span>Destaque Patrocinado</span>
          </div>
        )}
      </div>
      <div className="flex flex-col items-start gap-3">
        <span className="relative -mt-12 rounded-full ring-4 ring-surface">
          <AvatarStartup startup={startup} tamanho="lg" borrada={!isAutenticado} />
        </span>
        <div className="w-full min-w-0">
          {/* Nome: borrado + não selecionável para visitantes */}
          <h3
            className={[
              'truncate text-base font-semibold text-ink-900 transition-[filter]',
              !isAutenticado ? 'select-none blur-[5px]' : '',
            ].join(' ')}
            aria-hidden={!isAutenticado}
          >
            {startup.name}
          </h3>
          <p className="truncate text-xs text-ink-500">{startup.area}</p>
        </div>
      </div>

      <p className="line-clamp-3 text-sm text-ink-500">{startup.tagline}</p>

      <div className="flex flex-wrap gap-1.5">
        {startup.services.slice(0, 2).map((s) => (
          <span key={s} className="rounded-lg bg-brand-50 px-2 py-1 text-xs text-brand-700">
            {s}
          </span>
        ))}
        {startup.technologies.slice(0, 2).map((t) => (
          <span key={t} className="rounded-lg border border-gray-200 px-2 py-1 text-xs text-ink-500">
            {t}
          </span>
        ))}
      </div>

      {startup.segments.length > 0 && (
        <div className="flex flex-wrap gap-1.5">
          {startup.segments.map((seg) => (
            <span key={seg} className="rounded-md bg-accent-100 px-2 py-0.5 text-[11px] font-medium text-accent-700">
              {seg}
            </span>
          ))}
        </div>
      )}

      <div className="mt-auto space-y-3">
        <p className="text-xs text-ink-500">
          {startup.city}, {startup.state}
          {startup.remote ? ' · Atende remoto' : ''}
        </p>

        {isAutenticado ? (
          <Link
            to={`/startups/${startup.id}`}
            className="btn btn-primario w-full"
          >
            Ver perfil
          </Link>
        ) : (
          <Link
            to="/criar-conta"
            className="group relative mx-auto flex h-[45px] w-[45px] items-center justify-start overflow-hidden rounded-full bg-gray-200 shadow-md transition-all duration-300 hover:w-[210px] hover:rounded-[40px] hover:bg-brand-700 active:translate-x-0.5 active:translate-y-0.5"
            aria-label="Cadastre-se para ver"
          >
            {/* Ícone de cadeado */}
            <span className="flex w-full shrink-0 items-center justify-center transition-all duration-300 group-hover:w-[25%] group-hover:pl-3">
              <svg viewBox="0 0 24 24" fill="currentColor" className="size-[18px] text-gray-500 transition-colors duration-300 group-hover:text-white" aria-hidden="true">
                <path d="M12 1C8.676 1 6 3.676 6 7v1H4v15h16V8h-2V7c0-3.324-2.676-6-6-6zm0 2c2.276 0 4 1.724 4 4v1H8V7c0-2.276 1.724-4 4-4zm0 9a2 2 0 1 1 0 4 2 2 0 0 1 0-4z" />
              </svg>
            </span>
            {/* Texto */}
            <span className="absolute right-0 w-0 overflow-hidden whitespace-nowrap pr-0 text-[0.8rem] font-semibold text-white opacity-0 transition-all duration-300 group-hover:w-[75%] group-hover:pr-4 group-hover:opacity-100">
              Cadastre-se para ver
            </span>
          </Link>
        )}
      </div>
    </article>
  )
}

export function CartaoStartupCarregando() {
  return (
    <div className="h-full animate-pulse rounded-card border border-gray-200 bg-surface p-5">
      <div className="flex items-center gap-3">
        <div className="size-12 rounded-xl bg-brand-100" />
        <div className="flex-1 space-y-2">
          <div className="h-4 w-1/2 rounded bg-brand-100" />
          <div className="h-3 w-1/4 rounded bg-brand-100" />
        </div>
      </div>
      <div className="mt-4 h-3 w-full rounded bg-brand-100" />
      <div className="mt-2 h-3 w-4/5 rounded bg-brand-100" />
      <div className="mt-4 flex gap-2">
        <div className="h-6 w-20 rounded-lg bg-brand-100" />
        <div className="h-6 w-16 rounded-lg bg-brand-100" />
      </div>
      <div className="mt-4 h-9 w-full rounded-xl bg-brand-100" />
    </div>
  )
}