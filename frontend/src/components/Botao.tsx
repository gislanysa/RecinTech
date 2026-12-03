import type { ReactNode } from 'react'
import { Link } from 'react-router-dom'

type TipoBotao = 'button' | 'submit'

/**
 * Botão padrão do site. O visual vem das classes `btn` do `index.css`, as
 * mesmas usadas pelos demais botões.
 */
export default function Botao({
  children,
  to,
  type = 'button',
  disabled,
  onClick,
  bloco,
  id,
  'aria-label': ariaLabel,
  variante = 'primario',
}: Readonly<{
  children: ReactNode
  /** Com `to` vira link de navegação; sem `to`, vira `<button>` de formulário. */
  to?: string
  type?: TipoBotao
  disabled?: boolean
  onClick?: () => void
  /** Ocupa a largura toda e centraliza — é como os formulários usam. */
  bloco?: boolean
  id?: string
  'aria-label'?: string
  /** `secundario` para ações de apoio, como editar ou ver mais. */
  variante?: 'primario' | 'secundario'
}>) {
  const estilo = `btn btn-${variante}`
  const classe = bloco ? `${estilo} w-full justify-center` : estilo

  if (to) {
    return (
      <Link id={id} to={to} className={classe} aria-label={ariaLabel}>
        {children}
      </Link>
    )
  }

  return (
    <button
      id={id}
      type={type}
      disabled={disabled}
      onClick={onClick}
      className={classe}
      aria-label={ariaLabel}
    >
      {children}
    </button>
  )
}
