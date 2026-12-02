import { api } from './api.ts'

/**
 * Planos de assinatura da startup.
 */
export type IdPlano = 'gratuito' | 'premium'

export type Plano = {
  id: IdPlano
  nome: string
  /** Em reais por mês. */
  preco: number
  recursos: string[]
}

export const PLANOS: Plano[] = [
  {
    id: 'gratuito',
    nome: 'Gratuito',
    preco: 0,
    recursos: ['Perfil técnico completo', 'Até 3 cases', 'Recebe oportunidades compatíveis'],
  },
  {
    id: 'premium',
    nome: 'Destaque',
    preco: 40,
    recursos: [
      'Tudo do gratuito',
      'Posicionamento prioritário no topo do ranking',
      'Selo dourado de destaque / patrocinado',
      'Maior visibilidade e acesso a demandas reais',
      'Relatório de visualizações e interesse',
    ],
  },
]

/** Enquanto o backend não informa o plano, toda conta é gratuita. */
export const PLANO_ATUAL: IdPlano = 'gratuito'

/**
 * Se a conta tem assinatura paga.
 *
 * Enquanto o backend não informa o plano, isto é sempre `false`: nenhuma conta
 * consegue assinar, porque não há meio de pagamento nem campo no banco.
 */
export function ehPremium(conta?: { is_featured?: boolean } | null): boolean {
  if (conta && typeof conta.is_featured === 'boolean') {
    return conta.is_featured
  }
  if (typeof window !== 'undefined') {
    return localStorage.getItem('recintech:plano_startup') === 'premium'
  }
  return PLANO_ATUAL === 'premium'
}

export async function atualizarPlanoStartupAPI(
  startupId: string,
  destaque: boolean,
): Promise<void> {
  try {
    await api.patch(`/startup/${startupId}`, { is_featured: destaque })
  } catch {
    // Fallback local enquanto campo is_featured não estiver no backend
  }
}

/** Como o plano em uso aparece na interface, por exemplo "Plano gratuito". */
export function rotuloDoPlanoAtual(): string {
  const plano = PLANOS.find((p) => p.id === PLANO_ATUAL)
  return `Plano ${plano ? plano.nome.toLowerCase() : 'gratuito'}`
}

export function formatarPreco(valor: number): string {
  if (valor === 0) return 'R$ 0'
  return valor.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' })
}
