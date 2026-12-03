import PainelConexoes from '@/components/dashboard-empresa/PainelConexoes.tsx'
import type { ContextoSessao } from '@/components/RotaProtegida.tsx'
import { excluirConexaoEmpresa, type Company } from '@/lib/api.ts'
import { listarConvites, type ConviteReuniao } from '@/lib/demandas.ts'
import { useEffect, useState } from 'react'
import { useNavigate, useOutletContext } from 'react-router-dom'

export default function PaginaConexoesEmpresa() {
  const { conta } = useOutletContext<ContextoSessao>()
  const empresa = conta as Company
  const navigate = useNavigate()

  const [convites, setConvites] = useState<ConviteReuniao[]>([])
  const [carregando, setCarregando] = useState(true)

  useEffect(() => {
    if (!empresa?.id) return
    listarConvites(empresa.id)
      .then(setConvites)
      .finally(() => setCarregando(false))
  }, [empresa?.id])

  async function handleRemoverConvite(convite: ConviteReuniao) {
    if (!empresa?.id) return
    try {
      await excluirConexaoEmpresa(empresa.id, convite.startup_id)
      setConvites((prev) => prev.filter((c) => c.id !== convite.id))
    } catch {
      // Falha silenciosa
    }
  }

  return (
    <div className="flex flex-col gap-8">
      <PainelConexoes
        convites={convites}
        carregando={carregando}
        onExplorarRecomendacoes={() => {
          navigate('/dashboard/empresa/recomendacoes')
        }}
        onRemoverConvite={(convite) => void handleRemoverConvite(convite)}
      />
    </div>
  )
}
