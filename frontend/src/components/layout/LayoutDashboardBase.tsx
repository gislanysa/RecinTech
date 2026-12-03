import { AvatarDePerfil } from '@/components/FotoDePerfil.tsx'
import Logo from '@/components/Logo.tsx'
import { CloseIcon, LogOutIcon, MenuIcon } from '@/components/icons.tsx'
import type { ContextoSessao } from '@/components/RotaProtegida.tsx'
import { useAuth } from '@/contexts/useAuth.ts'
import { useEffect, useState, type ComponentType, type SVGProps } from 'react'
import { Link, NavLink, Outlet, useLocation, useNavigate, useOutletContext } from 'react-router-dom'

export type ItemNavegacaoDashboard = {
  rotulo: string
  to: string
  Icone: ComponentType<SVGProps<SVGSVGElement>>
  /** Só fica ativo na rota exata (ex.: Dashboard principal, que é prefixo das subpáginas). */
  exato?: boolean
}

export type LayoutDashboardBaseProps = {
  nomeUsuario: string
  itensNavegacao: ItemNavegacaoDashboard[]
  idPrefixo?: 'empresa' | 'startup' | 'admin'
  redirecionarAposLogout?: string
}

/** Como cada tipo de conta aparece embaixo do nome, na sidebar. */
const TIPO_DE_PERFIL = {
  startup: 'Startup',
  empresa: 'Empresa',
  admin: 'Admin',
} as const

/** Rota da foto de cada tipo de conta. */
const TIPO_DE_FOTO = {
  startup: 'startup',
  empresa: 'company',
  admin: 'admin',
} as const

function classeDoItem(ativo: boolean): string {
  return [
    'group relative flex items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-medium transition-colors',
    'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-accent-600',
    ativo
      ? 'bg-brand-100 text-brand-800'
      : 'text-ink-700 hover:bg-brand-50 hover:text-brand-700',
  ].join(' ')
}

function ConteudoDaSidebar({
  nomeUsuario,
  itensNavegacao,
  idPrefixo = 'startup',
  redirecionarAposLogout = '/',
  aoNavegar,
}: {
  nomeUsuario: string
  itensNavegacao: ItemNavegacaoDashboard[]
  idPrefixo?: 'empresa' | 'startup' | 'admin'
  redirecionarAposLogout?: string
  aoNavegar?: () => void
}) {
  const navigate = useNavigate()
  const { conta, logout: encerrarSessao } = useAuth()
  const [saindo, setSaindo] = useState(false)

  async function handleSair() {
    if (saindo) return
    setSaindo(true)
    // Sai da área protegida antes de encerrar a sessão. Na ordem contrária, a
    // rota protegida percebe a saída primeiro e manda para "/entrar".
    navigate(redirecionarAposLogout, { replace: true })
    try {
      await encerrarSessao()
    } catch {
      // A conta já é limpa no AuthContext, mesmo se a API falhar.
    }
  }

  const btnSairId = idPrefixo === 'empresa' ? 'btn-sair-sidebar-empresa' : 'btn-sair-sidebar'

  return (
    <div className="flex h-full flex-col">
      {/* Informações do perfil na sidebar */}
      <div className="border-b border-brand-100 px-5 py-5 pr-12 text-center">
        {conta?.id && (
          <div className="mb-3 flex justify-center">
            <AvatarDePerfil tipo={TIPO_DE_FOTO[idPrefixo]} id={conta.id} nome={nomeUsuario} />
          </div>
        )}
        <p
          className="truncate font-display text-base font-semibold text-ink-900"
          title={nomeUsuario}
        >
          {nomeUsuario}
        </p>
        {/* Diz em qual tipo de perfil a pessoa está logada. */}
        <span className="mt-2 inline-flex items-center rounded-full bg-brand-50 px-2.5 py-0.5 text-xs font-medium text-brand-700">
          <span className="sr-only">Tipo de perfil: </span>
          {TIPO_DE_PERFIL[idPrefixo]}
        </span>
      </div>

      <nav aria-label="Navegação do painel" className="flex-1 overflow-y-auto px-3 py-3">
        <ul className="flex flex-col gap-1">
          {itensNavegacao.map(({ rotulo, to, Icone, exato }) => (
            <li key={to}>
              <NavLink
                to={to}
                end={exato}
                onClick={aoNavegar}
                className={({ isActive }) => classeDoItem(isActive)}
              >
                {({ isActive }) => (
                  <>
                    {/* Indicador visual de página ativa */}
                    <span
                      aria-hidden="true"
                      className={[
                        'absolute inset-y-2 left-0 w-1 rounded-r-full bg-brand-600 transition-opacity',
                        isActive ? 'opacity-100' : 'opacity-0',
                      ].join(' ')}
                    />
                    <Icone className="size-5 shrink-0" />
                    <span className="truncate">{rotulo}</span>
                    {isActive && <span className="sr-only"> (página atual)</span>}
                  </>
                )}
              </NavLink>
            </li>
          ))}
        </ul>
      </nav>

      {/* Botão Sair */}
      <div className="border-t border-brand-100 p-3">
        <button
          id={btnSairId}
          type="button"
          onClick={handleSair}
          disabled={saindo}
          className="flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-medium text-ink-700 transition-colors hover:bg-accent-100 hover:text-accent-700 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-accent-600 disabled:cursor-not-allowed disabled:opacity-60"
        >
          <LogOutIcon className="size-5 shrink-0" />
          {saindo ? 'Saindo…' : 'Sair'}
        </button>
      </div>
    </div>
  )
}

/**
 * Componente base compartilhado entre os layouts dos dashboards (Empresa e Startup).
 * Centraliza topbar, sidebar fixa desktop, drawer móvel responsivo e ciclo de encerramento de sessão.
 */
export default function LayoutDashboardBase({
  nomeUsuario,
  itensNavegacao,
  idPrefixo = 'startup',
  redirecionarAposLogout,
}: LayoutDashboardBaseProps) {
  const contexto = useOutletContext<ContextoSessao>()
  const { pathname } = useLocation()
  const [menuAberto, setMenuAberto] = useState(false)

  const [prevPathname, setPrevPathname] = useState(pathname)
  if (prevPathname !== pathname) {
    setPrevPathname(pathname)
    setMenuAberto(false)
  }

  useEffect(() => {
    if (!menuAberto) return
    const aoTeclar = (e: KeyboardEvent) => e.key === 'Escape' && setMenuAberto(false)
    window.addEventListener('keydown', aoTeclar)
    return () => window.removeEventListener('keydown', aoTeclar)
  }, [menuAberto])

  const btnAbrirId = idPrefixo === 'empresa' ? 'btn-abrir-menu-empresa' : 'btn-abrir-menu'
  const menuMobileId = idPrefixo === 'empresa' ? 'menu-mobile-empresa' : 'menu-mobile'

  return (
    <div className="min-h-screen bg-canvas">
      {/* Topbar da aplicação */}
      <header className="sticky top-0 z-30 flex h-16 items-center justify-between border-b border-brand-100 bg-surface/85 px-4 backdrop-blur-xl sm:px-6">
        <div className="flex items-center gap-3">
          <button
            id={btnAbrirId}
            type="button"
            onClick={() => setMenuAberto(true)}
            aria-label="Abrir menu"
            aria-expanded={menuAberto}
            aria-controls={menuMobileId}
            className="grid size-10 place-items-center rounded-lg text-ink-700 transition-colors hover:bg-brand-50 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-accent-600 lg:hidden"
          >
            <MenuIcon className="size-6" />
          </button>
          <Link to="/" className="flex shrink-0 items-center gap-2.5">
            <Logo />
          </Link>
        </div>

      </header>

      {/* Sidebar fixa desktop */}
      <aside className="fixed bottom-0 left-0 top-16 z-20 hidden w-64 border-r border-brand-100 bg-surface lg:block">
        <ConteudoDaSidebar
          nomeUsuario={nomeUsuario}
          itensNavegacao={itensNavegacao}
          idPrefixo={idPrefixo}
          redirecionarAposLogout={redirecionarAposLogout}
        />
      </aside>

      {/* Gaveta responsiva tablet/celular */}
      <div
        className={[
          'fixed inset-0 z-50 transition-[visibility] duration-0 lg:hidden',
          menuAberto ? 'visible' : 'invisible pointer-events-none delay-300',
        ].join(' ')}
        aria-hidden={!menuAberto}
      >
        <div
          onClick={() => setMenuAberto(false)}
          className={[
            'absolute inset-0 bg-ink-900/40 transition-opacity duration-300',
            menuAberto ? 'opacity-100' : 'opacity-0',
          ].join(' ')}
        />
        <aside
          id={menuMobileId}
          className={[
            'absolute inset-y-0 left-0 w-72 max-w-[85%] bg-surface shadow-xl transition-transform duration-300',
            menuAberto ? 'translate-x-0' : '-translate-x-full',
          ].join(' ')}
        >
          <button
            type="button"
            onClick={() => setMenuAberto(false)}
            aria-label="Fechar menu"
            className="absolute right-3 top-3 grid size-9 place-items-center rounded-lg text-ink-500 transition-colors hover:bg-brand-50 hover:text-ink-900 focus-visible:outline-2 focus-visible:outline-accent-600"
          >
            <CloseIcon className="size-5" />
          </button>
          <ConteudoDaSidebar
            nomeUsuario={nomeUsuario}
            itensNavegacao={itensNavegacao}
            idPrefixo={idPrefixo}
            redirecionarAposLogout={redirecionarAposLogout}
            aoNavegar={() => setMenuAberto(false)}
          />
        </aside>
      </div>

      <main className="lg:pl-64">
        <div className="mx-auto max-w-5xl px-4 py-8 sm:px-6 lg:px-10 lg:py-10">
          <Outlet context={contexto} />
        </div>
      </main>
    </div>
  )
}
