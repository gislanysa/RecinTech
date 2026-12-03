import { AvatarDePerfil, CapaSobreGradiente } from '@/components/FotoDePerfil.tsx'
import Botao from '@/components/Botao.tsx'
import {
  SecaoCanvasStartup,
  SidebarResumoStartup,
} from '@/components/PerfilStartupCompartilhado.tsx'
import { CheckIcon, CloseIcon } from '@/components/icons.tsx'
import { useModalPerfilStartup } from '@/hooks/useModalPerfilStartup.ts'
import { enviarConviteReuniao, type Demanda } from '@/lib/demandas.ts'
import {
  calcularTempoAtuacao,
  normalizarUrlSite,
  traduzirEstagioStartup,
} from '@/lib/formatadores.ts'
import type { StartupCatalogo } from '@/lib/startups.ts'
import { useState, type SyntheticEvent } from 'react'

export default function ModalPerfilStartup({
  startup,
  demandas,
  demandaSugeridaId,
  companyId,
  aoFechar,
  onConviteEnviado,
}: Readonly<{
  startup: StartupCatalogo | null
  demandas: readonly Demanda[]
  demandaSugeridaId?: string
  companyId: string
  aoFechar: () => void
  onConviteEnviado?: () => void
}>) {
  if (!startup) return null
  return (
    <ConteudoModalPerfilStartup
      key={startup.id}
      startup={startup}
      demandas={demandas}
      demandaSugeridaId={demandaSugeridaId}
      companyId={companyId}
      aoFechar={aoFechar}
      onConviteEnviado={onConviteEnviado}
    />
  )
}

function ConteudoModalPerfilStartup({
  startup,
  demandas,
  demandaSugeridaId,
  companyId,
  aoFechar,
  onConviteEnviado,
}: Readonly<{
  startup: StartupCatalogo
  demandas: readonly Demanda[]
  demandaSugeridaId?: string
  companyId: string
  aoFechar: () => void
  onConviteEnviado?: () => void
}>) {
  const [conviteSucesso, setConviteSucesso] = useState(false)
  const [mostrarFormReuniao, setMostrarFormReuniao] = useState(false)
  const { canvas, carregandoCanvas, aba, setAba } = useModalPerfilStartup(startup.id, aoFechar)

  const estagioCurto = traduzirEstagioStartup(startup.stage)
  const urlSite = normalizarUrlSite(startup.website)
  const podeConvidar = !conviteSucesso && !mostrarFormReuniao

  return (
    <dialog
      open
      aria-modal="true"
      aria-labelledby="perfil-startup-titulo"
      className="fixed inset-0 z-50 m-0 flex h-full w-full max-h-none max-w-none items-center justify-center border-0 bg-transparent p-3 sm:p-6"
    >
      <button
        type="button"
        aria-label="Fechar perfil"
        onClick={aoFechar}
        className="fixed inset-0 bg-ink-900/60 backdrop-blur-sm transition-opacity cursor-default"
      />

      <div className="relative z-10 flex max-h-[92vh] w-full max-w-4xl flex-col overflow-hidden rounded-2xl bg-surface shadow-2xl ring-1 ring-brand-100">
        <div className="flex-1 overflow-y-auto">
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

          <div className="border-b border-brand-100 px-6 pb-0">
            <div className="relative -mt-12 mb-3 flex justify-center">
              <AvatarDePerfil tipo="startup" id={startup.id} nome={startup.name} className="size-24 text-3xl ring-4" />
            </div>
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
                {podeConvidar && (
                  <button
                    type="button"
                    onClick={() => setMostrarFormReuniao(true)}
                    className="btn btn-secundario btn-sm"
                  >
                    Convidar para reunião
                  </button>
                )}
              </div>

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

          <div className="grid gap-6 bg-surface-2/40 p-6 lg:grid-cols-3">
            <div className="space-y-6 rounded-xl border border-brand-100 bg-surface p-6 lg:col-span-2">
              {conviteSucesso && (
                <output className="flex items-center gap-3 rounded-xl bg-emerald-50 p-4 text-sm text-emerald-800 ring-1 ring-emerald-200">
                  <div className="grid size-6 shrink-0 place-items-center rounded-full bg-emerald-600 text-white">
                    <CheckIcon className="size-4" />
                  </div>
                  <div>
                    <p className="font-semibold">Convite para reunião enviado com sucesso!</p>
                    <p className="text-xs text-emerald-700">
                      A startup foi notificada e o convite está registrado na aba de Conexões.
                    </p>
                  </div>
                </output>
              )}

              {mostrarFormReuniao && !conviteSucesso && (
                <FormularioConviteStartup
                  startup={startup}
                  demandas={demandas}
                  demandaSugeridaId={demandaSugeridaId}
                  companyId={companyId}
                  aoCancelar={() => setMostrarFormReuniao(false)}
                  aoConfirmar={() => {
                    setConviteSucesso(true)
                    setMostrarFormReuniao(false)
                    onConviteEnviado?.()
                  }}
                />
              )}

              {aba === 'perfil' ? (
                <AbaPerfilEmpresa startup={startup} />
              ) : (
                <SecaoCanvasStartup canvas={canvas} carregando={carregandoCanvas} />
              )}
            </div>

            <SidebarResumoStartup startup={startup} urlSite={urlSite} rotuloEstagio={estagioCurto} />
          </div>
        </div>

        <div className="flex items-center justify-between border-t border-brand-100 bg-surface-2/40 p-4 sm:p-5">
          <button
            type="button"
            onClick={aoFechar}
            className="btn btn-fantasma"
          >
            Fechar
          </button>

          {podeConvidar && (
            <Botao onClick={() => setMostrarFormReuniao(true)}>
              Convidar para reunião
            </Botao>
          )}
        </div>
      </div>
    </dialog>
  )
}

function FormularioConviteStartup({
  startup,
  demandas,
  demandaSugeridaId,
  companyId,
  aoCancelar,
  aoConfirmar,
}: Readonly<{
  startup: StartupCatalogo
  demandas: readonly Demanda[]
  demandaSugeridaId?: string
  companyId: string
  aoCancelar: () => void
  aoConfirmar: () => void
}>) {
  const [demandaSelecionada, setDemandaSelecionada] = useState(
    demandaSugeridaId ?? demandas[0]?.id ?? '',
  )
  const [mensagem, setMensagem] = useState('')
  const [enviando, setEnviando] = useState(false)
  const [erroEnvio, setErroEnvio] = useState('')

  async function handleEnviarConvite(e: SyntheticEvent<HTMLFormElement>) {
    e.preventDefault()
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
      aoConfirmar()
    } catch {
      setErroEnvio('Erro ao enviar convite. Tente novamente.')
    } finally {
      setEnviando(false)
    }
  }

  return (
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
          onClick={aoCancelar}
          disabled={enviando}
          className="btn btn-fantasma btn-sm"
        >
          Cancelar
        </button>
        <Botao type="submit" disabled={enviando}>
          {enviando ? 'Enviando convite…' : 'Confirmar convite'}
        </Botao>
      </div>
    </form>
  )
}

function AbaPerfilEmpresa({ startup }: Readonly<{ startup: StartupCatalogo }>) {
  const descricao =
    startup.description ||
    startup.tagline ||
    'Nenhuma descrição detalhada informada pela startup.'

  return (
    <>
      <div>
        <h3 className="text-base font-bold text-ink-900">Sobre</h3>
        <p className="mt-2 whitespace-pre-line text-sm leading-relaxed text-ink-700">
          {descricao}
        </p>
      </div>

      <GrupoChipsPerfil titulo="Serviços" itens={startup.services} vazio="Nenhum serviço listado" />
      <GrupoChipsPerfil titulo="Tecnologias" itens={startup.technologies} vazio="Nenhuma tecnologia listada" />
      <GrupoChipsPerfil titulo="Segmentos de atuação" itens={startup.segments} vazio="Nenhum segmento listado" />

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
  )
}

function GrupoChipsPerfil({
  titulo,
  itens,
  vazio,
}: Readonly<{
  titulo: string
  itens: readonly string[]
  vazio: string
}>) {
  return (
    <div>
      <h3 className="text-sm font-semibold text-ink-900">{titulo}</h3>
      <div className="mt-2.5 flex flex-wrap gap-2">
        {itens.length > 0 ? (
          itens.map((item) => (
            <span
              key={item}
              className="inline-flex items-center rounded-full border border-brand-200 bg-surface-2/70 px-3 py-1 text-xs font-medium text-ink-700"
            >
              {item}
            </span>
          ))
        ) : (
          <span className="text-xs text-ink-500">{vazio}</span>
        )}
      </div>
    </div>
  )
}
