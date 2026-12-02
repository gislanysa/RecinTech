import Botao from '@/components/Botao.tsx'
import { AlertIcon, CheckIcon } from '@/components/icons.tsx'
import PaginaLegal, { ListaLegal, SecaoLegal } from '@/components/layout/PaginaLegal.tsx'
import {
  excluirConta,
  exportarDadosConta,
  tipoDaConta,
  type ContaLogada,
} from '@/lib/api.ts'
import {
  concederConsentimento,
  consultarConsentimento,
  revogarConsentimento,
  type SituacaoDoConsentimento,
} from '@/lib/lgpd.ts'
import { useAuth } from '@/contexts/useAuth.ts'
import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'

function formatarData(iso?: string): string {
  if (!iso) return ''
  const data = new Date(iso)
  if (Number.isNaN(data.getTime())) return ''
  return data.toLocaleDateString('pt-BR', { day: '2-digit', month: 'long', year: 'numeric' })
}

type Carga =
  | { estado: 'carregando' }
  | { estado: 'erro' }
  | { estado: 'ok'; situacao: SituacaoDoConsentimento }

/**
 * "Seus dados": onde a pessoa vê e controla o consentimento.
 *
 * A página é aberta a quem não tem conta, porque o rodapé a oferece a
 * qualquer visitante e ela também explica os direitos. O que exige sessão é
 * só o bloco de consentimento, que sem conta não tem o que mostrar.
 */
export default function SeusDados() {
  const { conta, estado: sessao, logout } = useAuth()
  const tipo = conta ? tipoDaConta(conta) : null
  const [exportando, setExportando] = useState(false)
  const [confirmandoExclusao, setConfirmandoExclusao] = useState(false)
  const [excluindo, setExcluindo] = useState(false)
  const [avisoTitular, setAvisoTitular] = useState<string | null>(null)

  async function handleExportarDados() {
    if (!conta || (tipo !== 'startup' && tipo !== 'company') || exportando) return
    setExportando(true)
    setAvisoTitular(null)
    try {
      const dados = await exportarDadosConta(tipo, conta.id, conta)
      const blob = new Blob([JSON.stringify(dados, null, 2)], { type: 'application/json' })
      const url = URL.createObjectURL(blob)
      const link = document.createElement('a')
      link.href = url
      link.download = `recintech-dados-${tipo}-${conta.id.slice(0, 8)}.json`
      link.click()
      URL.revokeObjectURL(url)
      setAvisoTitular('Seus dados foram exportados em JSON.')
    } catch {
      setAvisoTitular('Não foi possível exportar os dados agora.')
    } finally {
      setExportando(false)
    }
  }

  async function handleExcluirConta() {
    if (!conta || (tipo !== 'startup' && tipo !== 'company') || excluindo) return
    setExcluindo(true)
    setAvisoTitular(null)
    try {
      await excluirConta(tipo, conta.id)
      await logout()
    } catch {
      setAvisoTitular(
        'A exclusão automatizada ainda não foi habilitada no servidor; solicite pelo repositório oficial que atenderemos em até 15 dias.',
      )
      setConfirmandoExclusao(false)
    } finally {
      setExcluindo(false)
    }
  }

  const blocoConsentimento = renderizarBlocoConsentimento(sessao, conta, tipo)

  return (
    <PaginaLegal
      titulo="Seus dados"
      resumo="Veja o que a plataforma guarda sobre você, controle seu consentimento e saiba como exercer os seus direitos."
    >
      {blocoConsentimento}

      <SecaoLegal titulo="O que guardamos sobre você">
        <p>
          A lista completa, campo por campo, está na{' '}
          <Link
            to="/privacidade"
            className="font-medium text-brand-600 underline-offset-4 hover:underline"
          >
            política de privacidade
          </Link>
          . Em resumo: os dados do cadastro, as marcações de área, serviço, tecnologia e segmento,
          e o conteúdo que você escreveu no perfil ou nas necessidades.
        </p>
        <p>
          Sua senha não está guardada em lugar nenhum de forma legível. O que existe é um hash, e
          nem a equipe do projeto consegue voltar dele para a senha original.
        </p>
      </SecaoLegal>

      <SecaoLegal titulo="Seus direitos">
        <ListaLegal
          itens={[
            'Confirmar que tratamos seus dados e acessá-los',
            'Corrigir o que estiver errado ou desatualizado',
            'Pedir a exclusão dos dados e da conta',
            'Revogar o consentimento, o que você faz nesta página',
            'Saber com quem compartilhamos, que hoje é ninguém fora da plataforma',
          ]}
        />
        <p>
          A correção dos dados do cadastro já pode ser feita por você, em Meu perfil. Você também
          pode exportar uma cópia dos seus dados em JSON ou solicitar o encerramento definitivo da
          conta abaixo.
        </p>

        {sessao === 'autenticado' && conta && (tipo === 'startup' || tipo === 'company') && (
          <div className="mt-4 flex flex-col gap-3 rounded-card border border-brand-100 bg-surface p-4">
            <div className="flex flex-wrap items-center gap-3">
              <Botao disabled={exportando} onClick={() => void handleExportarDados()}>
                {exportando ? 'Exportando…' : 'Exportar meus dados (JSON)'}
              </Botao>

              {!confirmandoExclusao ? (
                <button
                  type="button"
                  onClick={() => setConfirmandoExclusao(true)}
                  className="rounded-xl border border-red-200 px-4 py-2 text-sm font-medium text-red-700 hover:bg-red-50"
                >
                  Excluir minha conta
                </button>
              ) : (
                <div className="flex flex-wrap items-center gap-2">
                  <button
                    type="button"
                    disabled={excluindo}
                    onClick={() => void handleExcluirConta()}
                    className="rounded-xl bg-red-600 px-4 py-2 text-sm font-semibold text-white hover:bg-red-700 disabled:opacity-60"
                  >
                    {excluindo ? 'Excluindo…' : 'Confirmar exclusão definitiva'}
                  </button>
                  <button
                    type="button"
                    onClick={() => setConfirmandoExclusao(false)}
                    className="rounded-xl border border-brand-200 px-3 py-2 text-sm text-ink-700 hover:bg-brand-50"
                  >
                    Cancelar
                  </button>
                </div>
              )}
            </div>

            {avisoTitular && (
              <output className="block text-sm font-medium text-ink-700">
                {avisoTitular}
              </output>
            )}
          </div>
        )}
      </SecaoLegal>
    </PaginaLegal>
  )
}

function BlocoDeConsentimento({ conta }: { conta: ContaLogada }) {
  const tipo = tipoDaConta(conta)
  const [carga, setCarga] = useState<Carga>({ estado: 'carregando' })
  const [enviando, setEnviando] = useState(false)
  const [aviso, setAviso] = useState<string | null>(null)

  useEffect(() => {
    if (!tipo) return
    let ativo = true

    consultarConsentimento(tipo, conta.id)
      .then((situacao) => {
        if (ativo) setCarga({ estado: 'ok', situacao })
      })
      .catch(() => {
        if (ativo) setCarga({ estado: 'erro' })
      })

    return () => {
      ativo = false
    }
  }, [tipo, conta.id])

  async function alternar(conceder: boolean) {
    if (!tipo || enviando) return
    setEnviando(true)
    setAviso(null)

    try {
      if (conceder) {
        await concederConsentimento(tipo, conta.id)
      } else {
        await revogarConsentimento(tipo, conta.id)
      }
      setCarga({ estado: 'ok', situacao: await consultarConsentimento(tipo, conta.id) })
      setAviso(conceder ? 'Consentimento registrado.' : 'Consentimento revogado.')
    } catch {
      setAviso('Não foi possível concluir. Tente novamente em instantes.')
    } finally {
      setEnviando(false)
    }
  }

  if (carga.estado === 'carregando') {
    return (
      <section aria-busy="true" className="h-40 animate-pulse rounded-card bg-brand-100" />
    )
  }

  if (carga.estado === 'erro') {
    return (
      <SecaoLegal titulo="Consentimento">
        <p>Não foi possível consultar o seu consentimento agora. Recarregue a página.</p>
      </SecaoLegal>
    )
  }

  const { concedido, atualizadoEm } = carga.situacao

  return (
    <section
      className={[
        'rounded-card border p-6',
        concedido ? 'border-brand-200 bg-surface-2' : 'border-accent-300 bg-accent-100',
      ].join(' ')}
    >
      <div className="flex items-start gap-3">
        {concedido ? (
          <CheckIcon className="mt-1 size-5 shrink-0 text-brand-600" />
        ) : (
          <AlertIcon className="mt-1 size-5 shrink-0 text-accent-700" />
        )}
        <div className="min-w-0">
          <h2 className="text-xl font-semibold tracking-tight">
            {concedido ? 'Você autorizou o tratamento dos seus dados' : 'Falta o seu consentimento'}
          </h2>
          <p className="mt-2 leading-relaxed text-ink-700">
            {concedido
              ? `Autorização registrada${atualizadoEm ? ` em ${formatarData(atualizadoEm)}` : ''}. Você pode revogar quando quiser, sem precisar justificar.`
              : 'A plataforma guarda dados da sua conta e precisa da sua autorização explícita para isso. Enquanto você não autorizar, o tratamento segue sem a base legal do consentimento.'}
          </p>
        </div>
      </div>

      {!concedido && (
        <p className="mt-4 leading-relaxed text-ink-700">
          Ao autorizar, você declara que leu a{' '}
          <Link
            to="/privacidade"
            className="font-medium text-brand-600 underline-offset-4 hover:underline"
          >
            política de privacidade
          </Link>{' '}
          e concorda com o tratamento descrito nela.
        </p>
      )}

      {concedido && (
        <p className="mt-4 text-sm leading-relaxed text-ink-500">
          Revogar não apaga sua conta nem seus dados. Significa que você retira a autorização, e a
          equipe precisa parar o tratamento que depende dela. Para apagar de vez, peça a exclusão
          da conta.
        </p>
      )}

      <div className="mt-5 flex flex-wrap items-center gap-3">
        <Botao disabled={enviando} onClick={() => void alternar(!concedido)}>
          {obterRotuloBotaoConsentimento(enviando, concedido)}
        </Botao>

        {aviso && (
          <output className="text-sm font-medium text-ink-700">
            {aviso}
          </output>
        )}
      </div>
    </section>
  )
}


function renderizarBlocoConsentimento(
  sessao: string,
  conta: ContaLogada | null,
  tipo: string | null,
) {
  if (sessao !== 'autenticado' || !conta) {
    return (
      <SecaoLegal titulo="Consentimento">
        <p>
          Entre na sua conta para ver e alterar o seu consentimento. Sem sessão, não temos como
          saber de quem são os dados.
        </p>
        <div className="mt-2">
          <Botao to="/entrar">Entrar na minha conta</Botao>
        </div>
      </SecaoLegal>
    )
  }
  if (tipo === 'admin') {
    return (
      <SecaoLegal titulo="Consentimento">
        <p>
          Contas administrativas possuem acesso de governança e moderação e são gerenciadas na área
          interna de administração.
        </p>
      </SecaoLegal>
    )
  }
  return <BlocoDeConsentimento conta={conta} />
}


function obterRotuloBotaoConsentimento(enviando: boolean, concedido: boolean): string {
  if (enviando) return 'Enviando…'
  return concedido ? 'Revogar meu consentimento' : 'Autorizar o tratamento'
}
