import Botao from '@/components/Botao.tsx'
import { CheckIcon } from '@/components/icons.tsx'
import { formatarMoeda } from '@/lib/formatadores.ts'
import type { Oportunidade } from '@/lib/oportunidades.ts'
import { Link } from 'react-router-dom'

export type EstadoDoCard =
  | 'ocioso'
  | 'interessando'
  | 'ignorando'
  | 'interessado'
  | 'desistindo'
  | 'aceito'
  | 'recusado'

function corDaCompatibilidade(_valor: number): string {
  return 'bg-brand-600 text-white shadow-xs'
}

export default function CartaoOportunidade({
  oportunidade,
  estado,
  onInteresse,
  onIgnorar,
  onDesistir,
}: {
  oportunidade: Oportunidade
  estado: EstadoDoCard
  onInteresse: () => void
  onIgnorar: () => void
  onDesistir?: () => void
}) {
  const ocupado = estado === 'interessando' || estado === 'ignorando' || estado === 'desistindo'
  const temCandidatura =
    estado === 'interessado' || estado === 'desistindo' || estado === 'aceito' || estado === 'recusado'

  return (
    <li>
      <article
        aria-busy={ocupado}
        className={[
          'flex h-full flex-col gap-4 rounded-card bg-surface p-5 shadow-sm transition-all',
          temCandidatura ? 'ring-2 ring-brand-500/20' : 'hover:-translate-y-0.5 hover:shadow-md',
          estado === 'ignorando' ? 'opacity-50' : '',
        ].join(' ')}
      >
        <div className="flex items-start justify-between gap-3">
          <div className="flex min-w-0 flex-wrap items-center gap-x-2 gap-y-1">
            <h3 className="text-base font-semibold text-ink-900">{oportunidade.empresa}</h3>
            {estado === 'recusado' ? (
              <span
                role="status"
                className="inline-flex items-center gap-1 text-xs font-semibold text-rose-700"
              >
                Candidatura recusada
              </span>
            ) : estado === 'aceito' ? (
              <span
                role="status"
                className="inline-flex items-center gap-1 text-xs font-semibold text-emerald-700"
              >
                <CheckIcon className="size-3.5 shrink-0" />
                Match confirmado
              </span>
            ) : (
              temCandidatura && (
                <span
                  role="status"
                  className="inline-flex items-center gap-1 text-xs font-semibold text-brand-700"
                >
                  <CheckIcon className="size-3.5 shrink-0" />
                  Candidatura enviada
                </span>
              )
            )}
          </div>
          <span
            className={[
              'shrink-0 rounded-full px-2.5 py-1 text-xs font-bold',
              corDaCompatibilidade(oportunidade.compatibilidade),
            ].join(' ')}
          >
            {oportunidade.compatibilidade}%
            <span className="sr-only"> de compatibilidade</span>
          </span>
        </div>

        {/* Orçamento da demanda da empresa */}
        {oportunidade.orcamento && oportunidade.orcamento > 0 && (
          <div className="text-xs">
            <span className="text-[11px] font-medium text-ink-500 block">Orçamento que a empresa está disposta a pagar:</span>
            <p className="font-bold text-sm text-ink-900">{formatarMoeda(oportunidade.orcamento)}</p>
          </div>
        )}

        <div>
          <p className="text-xs font-semibold uppercase tracking-widest text-ink-500">Demanda</p>
          <p className="mt-1 text-sm text-ink-700">{oportunidade.demanda}</p>
        </div>

        {oportunidade.tecnologias.length > 0 && (
          <div className="flex flex-wrap gap-1.5">
            {oportunidade.tecnologias.map((t) => (
              <span key={t} className="rounded-lg bg-brand-50 px-2 py-1 text-xs text-brand-700">
                {t}
              </span>
            ))}
          </div>
        )}

        <div className="mt-auto flex flex-wrap items-center justify-between gap-2 pt-1">
          {temCandidatura ? (
            <div className="flex w-full flex-wrap items-center justify-between gap-2 border-t border-brand-100 pt-3">
              <Link
                to="/dashboard/startup/conexoes"
                className="text-xs font-medium text-brand-700 underline underline-offset-4 hover:text-brand-800"
              >
                Acompanhe em Conexões
              </Link>
              {onDesistir && estado !== 'recusado' && estado !== 'aceito' && (
                <button
                  type="button"
                  disabled={ocupado}
                  onClick={onDesistir}
                  className="rounded-full border border-ink-200 bg-white px-3 py-1.5 text-xs font-semibold text-ink-600 transition-colors hover:border-rose-200 hover:bg-rose-50 hover:text-rose-700 disabled:cursor-not-allowed disabled:opacity-60"
                >
                  {estado === 'desistindo' ? 'Desistindo…' : 'Desistir da demanda'}
                </button>
              )}
            </div>
          ) : (
            <>
              <Botao disabled={ocupado} onClick={onInteresse}>
                {estado === 'interessando' ? 'Enviando…' : 'Candidatar-se à demanda'}
              </Botao>
              <button
                type="button"
                disabled={ocupado}
                onClick={onIgnorar}
                className="rounded-full px-4 py-2.5 text-sm font-medium text-ink-500 transition-colors hover:bg-brand-50 hover:text-ink-900 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-accent-600 disabled:cursor-not-allowed disabled:opacity-60"
              >
                {estado === 'ignorando' ? 'Ignorando…' : 'Ignorar'}
              </button>
            </>
          )}
        </div>
      </article>
    </li>
  )
}

export function CartaoOportunidadeCarregando() {
  return (
    <li className="animate-pulse rounded-card bg-surface p-5 shadow-sm" aria-hidden="true">
      <div className="flex justify-between gap-3">
        <div className="h-4 w-1/2 rounded bg-brand-100" />
        <div className="h-6 w-12 rounded-full bg-brand-100" />
      </div>
      <div className="mt-4 h-3 w-full rounded bg-brand-100" />
      <div className="mt-2 h-3 w-4/5 rounded bg-brand-100" />
      <div className="mt-5 flex gap-2">
        <div className="h-10 w-36 rounded-full bg-brand-100" />
        <div className="h-10 w-20 rounded-full bg-brand-100" />
      </div>
    </li>
  )
}
