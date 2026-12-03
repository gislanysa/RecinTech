import { AvatarDePerfil } from '@/components/FotoDePerfil.tsx'
import { CheckIcon } from '@/components/icons.tsx'
import Botao from '@/components/Botao.tsx'
import type { ContextoSessao } from '@/components/RotaProtegida.tsx'
import { excluirConexaoStartup, type Startup } from '@/lib/api.ts'
import {
  desistirCandidaturaDemanda,
  listarCandidaturasStartupAPI,
  type CandidaturaStartupItem,
} from '@/lib/demandas.ts'
import { formatarMoeda } from '@/lib/formatadores.ts'
import {
  listarConexoes,
  responderSolicitacaoConexao,
  type Conexao,
  type OrigemDosDados,
  type StatusConexao,
} from '@/lib/oportunidades.ts'
import { useEffect, useState } from 'react'
import { useOutletContext } from 'react-router-dom'

type Carga =
  | { status: 'carregando' }
  | { status: 'erro' }
  | { status: 'ok'; origem: OrigemDosDados }

const ROTULO: Record<StatusConexao, { texto: string; classe: string }> = {
  pendente: { texto: 'Aguardando resposta', classe: 'bg-amber-50 text-amber-700 ring-1 ring-amber-200' },
  aceito: { texto: 'Match confirmado', classe: 'bg-emerald-50 text-emerald-700 ring-1 ring-emerald-200' },
  recusado: { texto: 'Candidatura recusada', classe: 'bg-rose-50 text-rose-700 ring-1 ring-rose-200' },
}

function formatarData(iso: string): string {
  const data = new Date(iso)
  if (Number.isNaN(data.getTime())) return ''
  return data.toLocaleDateString('pt-BR', { day: '2-digit', month: 'short', year: 'numeric' })
}

/**
 * "Conexões": o que a startup já se inscreveu e o que a empresa respondeu.
 *
 * Separada das Oportunidades de propósito. Lá é descoberta, aqui é
 * acompanhamento: misturar as duas faria as demandas já respondidas se
 * perderem no meio das novas.
 */
export default function PaginaConexoesStartup() {
  const contexto = useOutletContext<ContextoSessao | undefined>()
  const startup = contexto?.conta as Startup | undefined

  const [carga, setCarga] = useState<Carga>({ status: 'carregando' })
  const [conexoes, setConexoes] = useState<Conexao[]>([])
  const [candidaturas, setCandidaturas] = useState<CandidaturaStartupItem[]>([])

  useEffect(() => {
    let ativo = true
    Promise.all([
      listarConexoes(startup?.id),
      startup?.id ? listarCandidaturasStartupAPI(startup.id) : Promise.resolve([]),
    ])
      .then(([{ conexoes, origem }, listaCandidaturas]) => {
        if (!ativo) return
        setConexoes(conexoes)
        setCandidaturas(listaCandidaturas)
        setCarga({ status: 'ok', origem })
      })
      .catch(() => {
        if (ativo) setCarga({ status: 'erro' })
      })
    return () => {
      ativo = false
    }
  }, [startup?.id])

  async function handleResponder(conexaoId: string, companyId: string, status: 'accepted' | 'declined') {
    if (!startup?.id) return
    try {
      await responderSolicitacaoConexao(startup.id, companyId, status)
      setConexoes((prev) =>
        prev.map((c) =>
          c.id === conexaoId ? { ...c, status: status === 'accepted' ? 'aceito' : 'recusado' } : c,
        ),
      )
    } catch {
      // Falha silenciosa
    }
  }

  async function handleRemoverConexao(conexaoId: string, companyId: string) {
    if (!startup?.id) return
    try {
      await excluirConexaoStartup(startup.id, companyId)
      setConexoes((prev) => prev.filter((c) => c.id !== conexaoId))
    } catch {
      // Falha silenciosa
    }
  }

  async function handleRetirarCandidatura(demandId: string) {
    if (!startup?.id) return
    try {
      await desistirCandidaturaDemanda(startup.id, demandId)
      setCandidaturas((prev) => prev.filter((c) => c.demand !== demandId))
    } catch {
      // Falha silenciosa
    }
  }

  const contar = (status: StatusConexao) => conexoes.filter((c) => c.status === status).length

  return (
    <div className="flex flex-col gap-8">
      <header>
        <div className="flex flex-wrap items-center gap-2">
          <h1 className="font-display text-xl font-bold text-ink-900 sm:text-2xl">
            Conexões e oportunidades
          </h1>
          {carga.status === 'ok' && (
            <span className="text-base font-semibold text-ink-500 sm:text-lg">
              ({conexoes.length})
            </span>
          )}
        </div>
        <p className="mt-1 text-xs text-ink-500 sm:text-sm">
          Acompanhe as demandas em que você se conectou e as respostas das empresas parceiras.
        </p>
      </header>

      {carga.status === 'carregando' && (
        <div className="flex flex-col gap-3" aria-busy="true">
          {Array.from({ length: 3 }).map((_, i) => (
            <div key={i} className="h-24 animate-pulse rounded-card bg-brand-100" />
          ))}
        </div>
      )}

      {carga.status === 'erro' && (
        <p className="rounded-card bg-surface px-6 py-12 text-center text-sm text-ink-500 shadow-sm">
          Não foi possível carregar suas conexões. Tente novamente em instantes.
        </p>
      )}

      {carga.status === 'ok' && conexoes.length === 0 && candidaturas.length === 0 && (
        <div className="rounded-card bg-surface px-6 py-16 text-center shadow-sm">
          <h2 className="text-lg font-semibold text-ink-900">Você ainda não se conectou com nenhuma empresa</h2>
          <p className="mx-auto mt-2 max-w-md text-sm text-ink-500">
            Quando você demonstrar interesse em uma oportunidade, ela aparece aqui com a resposta da empresa.
          </p>
          <div className="mt-6 flex justify-center">
            <Botao to="/dashboard/startup/oportunidades">Ver oportunidades</Botao>
          </div>
        </div>
      )}

      {carga.status === 'ok' && candidaturas.length > 0 && (
        <section aria-labelledby="titulo-minhas-candidaturas" className="flex flex-col gap-3">
          <h2 id="titulo-minhas-candidaturas" className="font-display text-lg font-bold text-ink-900">
            Minhas candidaturas ({candidaturas.length})
          </h2>
          <ul className="flex flex-col gap-3">
            {candidaturas.map((cand) => {
              const statusMap: Record<CandidaturaStartupItem['status'], StatusConexao> = {
                pending: 'pendente',
                accepted: 'aceito',
                declined: 'recusado',
              }
              const rotulo = ROTULO[statusMap[cand.status]]
              return (
                <li key={cand.demand} className="rounded-card bg-surface p-5 shadow-sm">
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div className="min-w-0">
                      <h3 className="text-base font-semibold text-ink-900">{cand.demand_title ?? 'Demanda'}</h3>
                      <p className="mt-0.5 text-xs text-ink-500">{cand.company_name ?? 'Empresa Parceira'}</p>
                      {typeof cand.proposed_budget === 'number' && (
                        <p className="mt-1 text-xs font-medium text-brand-700">
                          Contraproposta enviada: {formatarMoeda(cand.proposed_budget)}
                        </p>
                      )}
                    </div>
                    <div className="flex items-center gap-2">
                      <span className={`shrink-0 rounded-full px-3 py-1 text-xs font-medium ${rotulo.classe}`}>
                        {rotulo.texto}
                      </span>
                      {cand.status === 'pending' && (
                        <button
                          type="button"
                          onClick={() => void handleRetirarCandidatura(cand.demand)}
                          className="btn btn-perigo btn-sm"
                        >
                          Retirar
                        </button>
                      )}
                    </div>
                  </div>
                </li>
              )
            })}
          </ul>
        </section>
      )}

      {carga.status === 'ok' && conexoes.length > 0 && (
        <>
          <dl className="grid gap-4 sm:grid-cols-3">
            <Contador rotulo="Aguardando resposta" valor={contar('pendente')} />
            <Contador rotulo="Match" valor={contar('aceito')} destaque />
            <Contador rotulo="Não seguiu" valor={contar('recusado')} />
          </dl>

          <ul className="flex flex-col gap-3">
            {conexoes.map((conexao) => (
              <LinhaConexao
                key={conexao.id}
                conexao={conexao}
                onResponder={(status) => {
                  if (conexao.company_id) {
                    void handleResponder(conexao.id, conexao.company_id, status)
                  }
                }}
                onRemover={
                  conexao.company_id
                    ? () => void handleRemoverConexao(conexao.id, conexao.company_id!)
                    : undefined
                }
              />
            ))}
          </ul>
        </>
      )}
    </div>
  )
}

function Contador({ rotulo, valor, destaque }: { rotulo: string; valor: number; destaque?: boolean }) {
  return (
    <div
      className={[
        'rounded-card p-5 text-center shadow-sm',
        destaque && valor > 0 ? 'bg-brand-100 ring-1 ring-brand-200' : 'bg-surface',
      ].join(' ')}
    >
      <dd className="font-display text-3xl font-bold text-ink-900">{valor}</dd>
      <dt className="mt-1 text-sm text-ink-500">{rotulo}</dt>
    </div>
  )
}

function LinhaConexao({
  conexao,
  onResponder,
  onRemover,
}: {
  conexao: Conexao
  onResponder?: (status: 'accepted' | 'declined') => void
  onRemover?: () => void
}) {
  const rotulo = ROTULO[conexao.status]
  const match = conexao.status === 'aceito'
  const podeResponder = conexao.iniciado_por === 'company' && conexao.status === 'pendente' && conexao.company_id

  return (
    <li className="flex flex-col justify-between gap-4 rounded-2xl bg-surface p-5 shadow-sm sm:flex-row sm:items-center">
      <div className="min-w-0">
        <div className="flex flex-wrap items-center gap-2.5">
          {conexao.company_id && (
            <AvatarDePerfil tipo="company" id={conexao.company_id} nome={conexao.oportunidade.empresa} className="size-10 text-sm" />
          )}
          <h2 className="font-display text-base font-bold text-ink-900">
            {conexao.oportunidade.empresa}
          </h2>
          <span className={`inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 text-xs font-medium ${rotulo.classe}`}>
            {match && <CheckIcon className="size-3.5 shrink-0" />}
            {rotulo.texto}
          </span>
        </div>

        <p className="mt-1 text-xs text-ink-500 sm:text-sm">
          Demanda vinculada:{' '}
          <strong className="text-ink-700">{conexao.oportunidade.demanda}</strong>
        </p>

        {podeResponder && onResponder && (
          <div className="mt-3 flex flex-wrap gap-2">
            <Botao onClick={() => onResponder('accepted')}>
              Aceitar conexão
            </Botao>
            <button
              type="button"
              onClick={() => onResponder('declined')}
              className="btn btn-secundario btn-sm"
            >
              Recusar
            </button>
          </div>
        )}
      </div>

      <div className="flex shrink-0 flex-col items-start gap-2 text-right text-xs text-ink-500 sm:items-end">
        <span>
          Conectado em {formatarData(conexao.created_at)}
          {conexao.respondido_em && ` · Atualizado em ${formatarData(conexao.respondido_em)}`}
        </span>
        {onRemover && (
          <button
            type="button"
            onClick={onRemover}
            className="text-xs font-medium text-ink-500 underline-offset-2 hover:text-red-700 hover:underline"
          >
            Remover conexão
          </button>
        )}
      </div>
    </li>
  )
}
