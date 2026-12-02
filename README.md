# RecInTech

- **Disciplina:** `Projeto Integrador Multidisciplinar`
- **Instituição:** `Faculdade Senac de Pernambuco`
- **Período:** `2026.2`

## O que é o projeto

Plataforma SaaS de matchmaking que conecta **empresas** com demandas de tecnologia às **startups** do ecossistema do Porto Digital (Recife/PE) capazes de resolvê-las.

A empresa publica suas demandas (com orçamento, segmentos, serviços e tecnologias), a startup mantém seu perfil técnico e Business Model Canvas, e a plataforma calcula a compatibilidade entre ambos os lados, gerencia manifestações de interesse, matches e conexões, além de oferecer área administrativa, trilha de auditoria e conformidade com a LGPD.

---

## Tecnologias

**Frontend / PWA**

| Camada | Tecnologia |
| --- | --- |
| Biblioteca de UI | React 19 |
| Build e servidor de desenvolvimento | Vite 8 |
| PWA & Service Worker | `vite-plugin-pwa` (Workbox) |
| Linguagem | TypeScript 6 |
| Estilos | Tailwind CSS 4 |
| Roteamento | React Router 7 |
| Cliente HTTP | Axios (`withCredentials: true`) |
| Testes | Vitest e Testing Library (28 arquivos / 160 testes) |
| Linter | oxlint |

**Backend / Banco de Dados**

| Camada | Tecnologia |
| --- | --- |
| Linguagem | Gleam |
| Runtime | BEAM VM (Erlang), com árvore de supervisão OTP |
| Servidor HTTP | Mist |
| Framework web | Wisp |
| Acesso a dados | `pog` (cliente PostgreSQL) e `squirrel` (SQL tipado) |
| Hash de senha | `argus` (Argon2id) |
| Banco de dados | PostgreSQL (`postgres:19-alpine`) |
| Testes | Gleeunit (`gleam test` — 442 testes) |

**Infraestrutura**

- Docker e Docker Compose (build multi-stage: frontend Vite/PWA + backend Gleam `erlang-shipment`)
- `just` como atalho opcional para tarefas de desenvolvimento

---

## Principais Funcionalidades

- **Perfis e Autenticação (`Startup`, `Empresa`, `Admin`)**: cadastro, login, logout, restauração e renovação de sessão via cookie `SESSION` assinado (`HttpOnly`, `SameSite=Lax`, proteção CSRF).
- **Matchmaking e Ranking**: cálculo de score e justificativas no backend (`GET /api/company/demand/:id/recommendations` e `GET /api/startup/:id/recommendations`) considerando segmentos, serviços, tecnologias, áreas de atuação e localização.
- **Fluxo de Oportunidades e Conexões**: criação/edição/encerramento/exclusão de demandas, candidaturas de startups com orçamento proposto e justificativa, aceite/recusa com atualização em tempo real nos dashboards e gerenciamento de matches.
- **Catálogo e Busca Avançada**: vitrine pública (`/startups`) e mural interno com busca textual, filtros por área, serviço, tecnologia, estágio, destaque patrocinado e faixa orçamentária.
- **Business Model Canvas e Monetização**: editor dos 9 blocos do Canvas para startups, plano Destaque (`startup.is_featured`) e desbloqueio da lista completa de recomendações para empresas (`demand.unlocked_full_list`).
- **Administração, Governança e LGPD**: painel administrativo com métricas reais (`GET /api/admin/metrics`), gestão de contas, trilha de auditoria (`audit_log`), gestão de consentimento (`lgpd_policy`), exportação de dados e exclusão de conta.
- **PWA**: manifesto (`manifest.webmanifest`), ícones instaláveis e precache via Workbox (`sw.js`) servidos diretamente pelo servidor em produção.

---

## Como rodar localmente

### Pré-requisitos

- Docker e Docker Compose
- Node.js 20+ (para rodar ou testar o frontend localmente)
- Gleam e Erlang/OTP (opcional, para rodar testes do backend fora do container)

### 1. Configurar variáveis de ambiente (`.env`)

Crie um arquivo `.env` na raiz do projeto (ignorado pelo Git) para habilitar o seed inicial do administrador:

```env
ADMIN_EMAIL=admin@recintech.com
ADMIN_PASSWORD=SuaSenhaSeguraAqui
```

### 2. Subir a stack completa (PostgreSQL + Backend + Frontend PWA + Docs)

```bash
git clone https://github.com/gislanysa/RecinTech.git
cd RecinTech
docker compose up -d --build
```

Para confirmar que subiu:

```bash
curl http://localhost:8000/api/healthcheck
```

### 3. Modo de desenvolvimento do frontend (opcional)

```bash
cd frontend
npm install
npm run dev
```

O Vite faz proxy de `/api` para `http://localhost:8000`.

### Serviços e Portas

| Serviço | URL |
| --- | --- |
| Aplicação (Frontend PWA + API em produção) | http://localhost:8000 |
| Frontend (Vite dev server) | http://localhost:5173 |
| Documentação da API | http://localhost:8080 |
| PostgreSQL | localhost:5432 |

### Variáveis de ambiente principais

| Variável | Descrição |
| --- | --- |
| `DATABASE_URL` | String de conexão do PostgreSQL |
| `SECRET_KEY` | Chave usada pelo Wisp para assinar cookies de sessão |
| `ADMIN_EMAIL` | E-mail do administrador inicial (definido no `.env` local) |
| `ADMIN_PASSWORD` | Senha do administrador inicial (definida no `.env` local) |
| `VITE_API_URL` | URL base da API no frontend em deploys separados (padrão: `/api`) |

---

## Testes e Qualidade

**Frontend (`frontend/`):**

```bash
npm run lint          # oxlint
npm run build         # checagem TypeScript (tsc -b) + build Vite/PWA
npm test -- --run     # suíte Vitest (28 arquivos / 160 testes)
```

**Backend (`backend/`):**

```bash
gleam format --check src/ test/
gleam check
DATABASE_URL="postgres://aluno:123@localhost:5432/senac" gleam test   # 442 testes
```

---

## Arquitetura e Estrutura

```text
RecinTech/
├── Dockerfile               # Build multi-stage (Frontend Vite/PWA + Backend Gleam)
├── docker-compose.yaml      # PostgreSQL, Backend/PWA (8000) e Docs (8080)
├── backend/
│   ├── database/schema/     # Schema SQL (00_tables.sql, 01_seed.sql)
│   ├── src/server/          # Módulos Gleam: web, matchmaking, admin, lgpd, demand, startup, company
│   └── test/                # Testes automatizados Gleeunit
└── frontend/
    ├── src/components/      # Componentes de UI, dashboards, modais e formulários
    ├── src/pages/           # Páginas públicas, catálogo, dashboards e admin
    ├── src/lib/             # Clientes de API, hooks e utilitários
    └── src/test/            # Testes automatizados Vitest + Testing Library
```

---

## Contribuindo

### Branches

```text
main              # código estável
develop           # integração do time
feat/<nome>       # nova funcionalidade
fix/<nome>        # correção
refactor/<nome>   # refatoração
docs/<nome>       # documentação
```

Antes de abrir Pull Request, execute os checks de lint, tipagem e testes no frontend e no backend.

---

## Equipe

| Nome | Responsabilidade |
| --- | --- |
| [Bianca Guimarães](https://github.com/BiancagscCabral) | Desenvolvedora Front-end · Pesquisa e Melhoria Contínua |
| [Eduardo Pereira](https://github.com/edudxs) | Documentação Técnica · Gestão de Projeto (Trello, Docs e Apresentações) |
| [Gislany Araujo](https://github.com/gislanysa) | Desenvolvedora Front-end · Owner do Repositório |
| [João Marcos](https://github.com/jmtmds) | Desenvolvedor Front-end · Documentação Técnica |
| [Pedro Ayres](https://tangled.org/kacaii.dev) | Desenvolvedor Back-end |
| [Reideclildon Paulo](https://github.com/kiing12) | Desenvolvedor Back-end |

---

## Licença

Distribuído sob a licença MIT. Ver [LICENSE](LICENSE).
