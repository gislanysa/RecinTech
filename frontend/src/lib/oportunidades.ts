import {
  api,
  listarConexoesStartup,
  responderConexaoStartup,
  type ConexaoBackend,
} from '@/lib/api.ts'
import { buscarDemandasDisponiveis } from '@/lib/demandas.ts'
import type { Tags } from '@/lib/perfil.ts'
import { carregarTagsDaStartup } from '@/lib/startups.ts'

export type Oportunidade = {
  id: string
  company_id?: string
  empresa: string
  demanda: string
  /** 0–100. Valor calculado com base na similaridade entre a startup e a demanda. */
  compatibilidade: number
  tecnologias: string[]
  segmento?: string
  servicos?: string[]
  orcamento?: number
}

export type OrigemDosDados = 'api'

export type StatusConexao = 'pendente' | 'aceito' | 'recusado'

export type Conexao = {
  id: string
  company_id?: string
  startup_id?: string
  oportunidade: Oportunidade
  iniciado_por: 'startup' | 'company'
  status: StatusConexao
  created_at: string
  /** Preenchido quando a empresa responde. */
  respondido_em?: string
}

/** Ids de demandas que já viraram candidatura ou foram ignoradas pela startup. */
const inscritas = new Set<string>()

function normalizarStatusBackend(status: ConexaoBackend['status']): StatusConexao {
  switch (status) {
    case 'accepted':
      return 'aceito'
    case 'declined':
      return 'recusado'
    default:
      return 'pendente'
  }
}

function adicionarIdsDeCandidaturas(ids: Set<string>, startupId: string): void {
  const raw = localStorage.getItem(`recintech:candidaturas_startup:${startupId}`)
  const parsed = raw ? JSON.parse(raw) : []
  if (!Array.isArray(parsed)) return
  for (const id of parsed) {
    if (typeof id === 'string') ids.add(id)
  }
}

function adicionarIdsDePropostas(ids: Set<string>, startupId: string): void {
  const rawProps = localStorage.getItem('recintech:propostas_candidaturas')
  const propsObj = rawProps ? JSON.parse(rawProps) : {}
  if (!propsObj || typeof propsObj !== 'object') return
  const sufixo = `-${startupId}`
  for (const chave of Object.keys(propsObj)) {
    if (chave.endsWith(sufixo)) {
      ids.add(chave.slice(0, chave.length - sufixo.length))
    }
  }
}

function obterIdsCandidatadosLocais(startupId: string): Set<string> {
  const ids = new Set<string>()
  if (typeof window === 'undefined') return ids
  try {
    adicionarIdsDeCandidaturas(ids, startupId)
    adicionarIdsDePropostas(ids, startupId)
  } catch {
    // Silencioso
  }
  return ids
}

async function resolverNomeEmpresaConexao(
  companyId: string,
  nomeInline: string | undefined,
  cacheEmpresas: Map<string, string>,
): Promise<string | undefined> {
  const existente = nomeInline?.trim() || cacheEmpresas.get(companyId)
  if (existente) return existente
  try {
    const resp = await api.get<{ name?: string }>(`/company/${companyId}`)
    const nome = resp?.data?.name?.trim()
    if (nome) cacheEmpresas.set(companyId, nome)
    return nome
  } catch {
    return undefined
  }
}

async function resolverTituloDemandaConexao(
  companyId: string,
  tituloInline: string | undefined,
  idsCandidatados: Set<string>,
  cacheDemandasEmpresa: Map<string, Array<{ id: string; title?: string; titulo?: string }>>,
): Promise<string | undefined> {
  if (tituloInline) return tituloInline
  try {
    let demandasEmpresa = cacheDemandasEmpresa.get(companyId)
    if (!demandasEmpresa) {
      const respDemandas = await api.get<Array<{ id: string; title?: string; titulo?: string }>>(
        `/company/${companyId}/demand`,
        { params: { limit: 20, offset: 0 } },
      )
      demandasEmpresa = Array.isArray(respDemandas?.data) ? respDemandas.data : []
      cacheDemandasEmpresa.set(companyId, demandasEmpresa)
    }
    const candidata = demandasEmpresa.find((d) => idsCandidatados.has(d.id))
    const alvo = candidata ?? (demandasEmpresa.length === 1 ? demandasEmpresa[0] : undefined)
    return alvo?.title ?? alvo?.titulo
  } catch {
    return undefined
  }
}

async function mapearConexaoStartup(
  c: ConexaoBackend,
  idsCandidatados: Set<string>,
  cacheEmpresas: Map<string, string>,
  cacheDemandasEmpresa: Map<string, Array<{ id: string; title?: string; titulo?: string }>>,
): Promise<Conexao> {
  const cAny = c as ConexaoBackend & { company_name?: string; message?: string; demand_title?: string }
  const isUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-/i.test(c.company)

  const nomeEmpresa = isUuid
    ? await resolverNomeEmpresaConexao(c.company, cAny.company_name, cacheEmpresas)
    : cAny.company_name?.trim()

  const tituloInline = cAny.demand_title?.trim() || cAny.message?.trim()
  const tituloDemanda = isUuid
    ? await resolverTituloDemandaConexao(c.company, tituloInline, idsCandidatados, cacheDemandasEmpresa)
    : tituloInline

  return {
    id: `${c.company}-${c.startup}`,
    company_id: c.company,
    startup_id: c.startup,
    oportunidade: {
      id: `demanda-${c.company}`,
      empresa: nomeEmpresa || 'Empresa Parceira',
      demanda: tituloDemanda || 'Conexão e parceria com a empresa.',
      compatibilidade: 100,
      tecnologias: [],
    },
    iniciado_por: 'company',
    status: normalizarStatusBackend(c.status),
    created_at: c.created_at,
    respondido_em: c.updated_at !== c.created_at ? c.updated_at : undefined,
  }
}

/**
 * GET /api/startup/:id/connection
 *
 * Lista as conexões recebidas ou iniciadas pela startup via backend.
 */
export async function listarConexoes(startupId?: string): Promise<{
  conexoes: Conexao[]
  origem: OrigemDosDados
}> {
  if (!startupId) return { conexoes: [], origem: 'api' }

  try {
    const dados = await listarConexoesStartup(startupId)
    if (!Array.isArray(dados)) return { conexoes: [], origem: 'api' }

    const cacheEmpresas = new Map<string, string>()
    const cacheDemandasEmpresa = new Map<string, Array<{ id: string; title?: string; titulo?: string }>>()
    const idsCandidatados = obterIdsCandidatadosLocais(startupId)

    const conexoesReais = await Promise.all(
      dados.map((c) => mapearConexaoStartup(c, idsCandidatados, cacheEmpresas, cacheDemandasEmpresa)),
    )
    return { conexoes: conexoesReais, origem: 'api' }
  } catch {
    return { conexoes: [], origem: 'api' }
  }
}

/**
 * PATCH /api/startup/:id/connection/:company_id
 *
 * Atualiza o status da conexão da perspectiva da startup ('accepted' ou 'declined').
 */
export async function responderSolicitacaoConexao(
  startupId: string,
  companyId: string,
  status: 'accepted' | 'declined',
): Promise<ConexaoBackend> {
  return responderConexaoStartup(startupId, companyId, status)
}

/**
 * Calcula a compatibilidade percentual (0 a 100) entre o perfil técnico da startup
 * (área, segmentos, serviços, tecnologias e faixa de preço) e os requisitos cadastrados na demanda da empresa.
 *
 * Retorna 0 quando não houver qualquer similaridade relevante.
 */
function calcularAjusteFatorPreco(faixaPreco?: number, orcamento?: number): number {
  if (!orcamento || orcamento <= 0) return 0
  if (!faixaPreco || faixaPreco <= 0) return 4
  if (faixaPreco <= orcamento) return 10
  if (faixaPreco <= orcamento * 1.25) return 4
  return -8
}

export function calcularCompatibilidadeDemanda(
  tags: {
    area?: string
    segments?: string[]
    services?: string[]
    technologies?: string[]
    faixaPreco?: number
  } | null | undefined,
  demanda: {
    segmento?: string
    servicos?: string[]
    tecnologias?: string[]
    orcamento?: number
  },
): number {
  if (!tags) return 0

  const segmentosStartup = [tags.area, ...(tags.segments ?? [])]
    .filter(Boolean)
    .map((s) => s!.trim().toLowerCase())
  const servicosStartup = (tags.services ?? []).map((s) => s.trim().toLowerCase())
  const tecsStartup = (tags.technologies ?? []).map((t) => t.trim().toLowerCase())

  const segmentoDemanda = demanda.segmento?.trim().toLowerCase()
  const servicosDemanda = (demanda.servicos ?? []).map((s) => s.trim().toLowerCase())
  const tecsDemanda = (demanda.tecnologias ?? []).map((t) => t.trim().toLowerCase())

  // Match de segmento / área
  const matchSegmento = Boolean(
    segmentoDemanda && segmentosStartup.some((seg) => seg === segmentoDemanda),
  )

  // Match de serviços
  const servicosComuns = servicosDemanda.filter((s) => servicosStartup.includes(s))

  // Match de tecnologias
  const tecsComuns = tecsDemanda.filter((t) => tecsStartup.includes(t))

  // Se não coincidir em nada, pontuação é 0 (não é recomendação)
  if (!matchSegmento && servicosComuns.length === 0 && tecsComuns.length === 0) {
    return 0
  }

  // Se houver similaridade real, calcula pontuação proporcional entre 60% e 99%
  let score = 50

  if (matchSegmento) {
    score += 20
  }

  if (servicosDemanda.length > 0) {
    score += Math.round((servicosComuns.length / servicosDemanda.length) * 15)
  } else if (servicosComuns.length > 0) {
    score += 15
  }

  if (tecsDemanda.length > 0) {
    score += Math.round((tecsComuns.length / tecsDemanda.length) * 15)
  } else if (tecsComuns.length > 0) {
    score += 15
  }

  // Inserção do Fator Valor no Score
  score += calcularAjusteFatorPreco(tags.faixaPreco, demanda.orcamento)

  return Math.min(99, Math.max(60, score))
}

/**
 * Lista as oportunidades reais recomendadas para a startup com base no perfil
 * e similaridade com as demandas cadastradas pelas empresas.
 *
 * Não utiliza dados falsos ou simulados: se não houver demandas correspondentes,
 * retorna lista vazia para exibição do estado de busca da plataforma.
 */
export async function listarOportunidades(
  startupId?: string,
  tagsInformadas?: Tags | null,
): Promise<{
  oportunidades: Oportunidade[]
  origem: OrigemDosDados
}> {
  if (startupId && tagsInformadas === undefined) {
    try {
      const [{ data }, demandas] = await Promise.all([
        api.get<
          Array<{
            id: string
            company_id: string
            company_name?: string
            title?: string
            description?: string
            budget?: number | null
            score: number
          }>
        >(`/startup/${startupId}/recommendations`),
        buscarDemandasDisponiveis().catch(() => []),
      ])

      if (Array.isArray(data) && data.length > 0) {
        const porId = new Map(demandas.map((d) => [d.id, d]))
        const oportunidades: Oportunidade[] = data
          .filter((rec) => !inscritas.has(rec.id))
          .map((rec) => {
            const dem = porId.get(rec.id)
            return {
              id: rec.id,
              company_id: rec.company_id,
              empresa: rec.company_name || dem?.empresa_nome || 'Empresa Parceira',
              demanda: rec.description || rec.title || dem?.descricao || dem?.titulo || '',
              compatibilidade: typeof rec.score === 'number' ? rec.score : 0,
              tecnologias: dem?.tecnologias ?? [],
              segmento: dem?.segmento,
              servicos: dem?.servicos,
              orcamento: rec.budget ?? dem?.orcamento,
            }
          })
          .sort((a, b) => b.compatibilidade - a.compatibilidade)

        return { oportunidades, origem: 'api' }
      }
    } catch {
      // Fallback para o cálculo local abaixo caso o endpoint falhe
    }
  }

  let tags: Tags | null = tagsInformadas ?? null
  if (!tags && startupId) {
    try {
      tags = await carregarTagsDaStartup(startupId)
    } catch {
      tags = null
    }
  }

  const demandas = await buscarDemandasDisponiveis()
  const abertas = demandas.filter(
    (d) => (d.status === 'aberta' || d.status === 'open') && !inscritas.has(d.id),
  )

  const recomendadas: Oportunidade[] = []

  for (const dem of abertas) {
    const compatibilidade = calcularCompatibilidadeDemanda(tags, dem)
    if (compatibilidade > 0) {
      recomendadas.push({
        id: dem.id,
        company_id: dem.company_id,
        empresa: dem.empresa_nome || 'Empresa Parceira',
        demanda: dem.descricao || dem.titulo,
        compatibilidade,
        tecnologias: dem.tecnologias ?? [],
        segmento: dem.segmento,
        servicos: dem.servicos,
        orcamento: dem.orcamento,
      })
    }
  }

  // Ordena pelas maiores compatibilidades primeiro
  recomendadas.sort((a, b) => b.compatibilidade - a.compatibilidade)

  return {
    oportunidades: recomendadas,
    origem: 'api',
  }
}

/**
 * Manifesta interesse na oportunidade (candidatura em memória/cache de sessão).
 */
export async function manifestarInteresse(oportunidadeId: string): Promise<void> {
  inscritas.add(oportunidadeId)
}

/**
 * Remove a oportunidade das recomendações da startup na sessão.
 */
export async function ignorarOportunidade(oportunidadeId: string): Promise<void> {
  inscritas.add(oportunidadeId)
}
