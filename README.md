<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="frontend/public/logo-white.png">
  <img src="frontend/public/logo.png" alt="RecInTech" width="320">
</picture>

<br>
<br>

**Empresas publicam o que precisam. Startups do Porto Digital respondem.**

<p>
  <a href="https://github.com/gislanysa/RecinTech/actions/workflows/backend-test.yml"><img alt="Testes do backend" src="https://img.shields.io/github/actions/workflow/status/gislanysa/RecinTech/backend-test.yml?branch=main&label=backend-test&style=flat-square&labelColor=162334&color=3B82C4"></a>
  <img alt="Gleam" src="https://img.shields.io/badge/Gleam-1.19-162334?style=flat-square&logo=gleam&logoColor=FFAFF3">
  <img alt="React" src="https://img.shields.io/badge/React-19-162334?style=flat-square&logo=react&logoColor=61DAFB">
  <img alt="TypeScript" src="https://img.shields.io/badge/TypeScript-6-162334?style=flat-square&logo=typescript&logoColor=3178C6">
  <img alt="Tailwind CSS" src="https://img.shields.io/badge/Tailwind-4-162334?style=flat-square&logo=tailwindcss&logoColor=38BDF8">
  <img alt="PostgreSQL" src="https://img.shields.io/badge/PostgreSQL-19-162334?style=flat-square&logo=postgresql&logoColor=4169E1">
  <img alt="PWA" src="https://img.shields.io/badge/PWA-Workbox-162334?style=flat-square&logo=pwa&logoColor=5A0FC8">
  <img alt="Licença MIT" src="https://img.shields.io/badge/licenca-MIT-162334?style=flat-square">
</p>

<a href="#como-funciona">Como funciona</a> · <a href="#rodando-o-projeto">Rodando o projeto</a> · <a href="#api">API</a> · <a href="#testes">Testes</a> · <a href="#equipe">Equipe</a>

</div>

<br>

## Sobre

RecInTech conecta empresas que têm uma demanda de tecnologia às startups do ecossistema do Porto Digital, em Recife.

A empresa descreve a demanda com orçamento, segmentos, serviços e tecnologias. A startup mantém um perfil técnico e o Business Model Canvas. O backend cruza os dois lados, calcula um score de compatibilidade com justificativa e acompanha a relação da candidatura até a conexão.

> Projeto Integrador Multidisciplinar · Faculdade Senac de Pernambuco · 2026.2

<br>

## Como funciona

```mermaid
flowchart LR
    E["Empresa"]:::brand --> D["Demanda<br/>aberta"]:::plain
    D --> M["Matchmaking<br/>score e justificativa"]:::accent
    M --> S["Startup"]:::brand
    S -->|candidatura| A["Aceite ou recusa"]:::plain
    A --> C["Conexão"]:::accent
    E -.->|convite pelo catálogo| C

    classDef brand fill:#162334,stroke:#162334,color:#ffffff
    classDef accent fill:#3B82C4,stroke:#3B82C4,color:#ffffff
    classDef plain fill:#EEF3F8,stroke:#3B82C4,color:#162334
```

Existem dois caminhos até a conexão:

1. **Pela demanda.** A empresa publica, a startup encontra a vaga no mural, se candidata com orçamento proposto e justificativa, e a empresa aceita ou recusa.
2. **Pelo catálogo.** A empresa encontra a startup na vitrine pública e envia um convite direto, sem demanda no meio.

O ranking não é calculado no navegador. Ele vem de `GET /api/company/demand/:id/recommendations` para a empresa e de `GET /api/startup/:id/recommendations` para a startup, considerando segmentos, serviços, tecnologias, áreas de atuação e localização.

<br>

## Funcionalidades

| Área | O que faz |
| --- | --- |
| Contas e sessão | Cadastro e login de startup, empresa e admin. Cookie `SESSION` assinado, `HttpOnly`, `SameSite=Lax`, com proteção CSRF. |
| Demandas | Criação, edição, mudança de status, orçamento e exclusão. Demanda fechada sai do mural. |
| Matchmaking | Score e justificativa calculados no backend para os dois lados. |
| Candidaturas | A startup se candidata e pode desistir. A empresa aceita ou recusa. |
| Conexões | Convite direto da empresa, resposta da startup e desfazimento pelos dois lados. |
| Catálogo | Vitrine pública em `/startups` e mural interno com busca, filtros e faixa orçamentária. |
| Canvas | Editor dos nove blocos do Business Model Canvas da startup. |
| Monetização | Plano Destaque da startup e desbloqueio da lista completa de recomendações da empresa. |
| Administração | Painel com métricas reais, gestão de contas e trilha de auditoria. |
| LGPD | Política versionada, registro de consentimento dos dois lados, exportação de dados e exclusão de conta. |
| PWA | Manifesto, ícones instaláveis e precache via Workbox, servidos pelo próprio backend em produção. |

<br>

## Stack

**Frontend**

| Camada | Tecnologia |
| --- | --- |
| UI | React 19 |
| Build e dev server | Vite 8 |
| Linguagem | TypeScript 6 |
| Estilos | Tailwind CSS 4 |
| Rotas | React Router 7 |
| HTTP | Axios com `withCredentials` |
| PWA | `vite-plugin-pwa` (Workbox) |
| Testes | Vitest e Testing Library |
| Lint | oxlint |

**Backend**

| Camada | Tecnologia |
| --- | --- |
| Linguagem | Gleam 1.19 |
| Runtime | BEAM (Erlang/OTP 29) com árvore de supervisão |
| Servidor HTTP | Mist |
| Framework web | Wisp |
| Banco | PostgreSQL 19 |
| Acesso a dados | `pog` com SQL tipado por `squirrel`, sem ORM |
| Senhas | `argus` (Argon2id) |
| Identificadores | `youid` (UUIDv7) |
| Testes | Gleeunit |

**Infraestrutura**

Docker e Docker Compose, com build multi-stage: o Vite gera o bundle, o Gleam gera um `erlang-shipment` e a imagem final serve a API e o PWA na mesma porta. O `just` é um atalho opcional para as tarefas de desenvolvimento.

<br>

## Rodando o projeto

### Pré-requisitos

| Ferramenta | Quando precisa |
| --- | --- |
| Docker e Docker Compose | Sempre. É o caminho recomendado. |
| Node.js 20 ou mais recente | Só para rodar o frontend em modo dev fora do container. |
| Gleam 1.19 e Erlang/OTP 29 | Só para rodar os testes do backend fora do container. |

### 1. Variáveis do administrador inicial

Crie um `.env` na raiz do projeto. Ele é ignorado pelo Git e habilita o seed do admin.

```env
ADMIN_EMAIL=admin@recintech.com
ADMIN_PASSWORD=SuaSenhaSeguraAqui
```

### 2. Subir a stack

```bash
git clone https://github.com/gislanysa/RecinTech.git
cd RecinTech
docker compose up -d --build
```

Para confirmar que subiu:

```bash
curl http://localhost:8000/api/healthcheck
```

### 3. Frontend em modo de desenvolvimento (opcional)

```bash
cd frontend
npm install
npm run dev
```

O Vite faz proxy de `/api` para `http://localhost:8000`, então não há CORS no dev.

### Portas

| Serviço | Endereço |
| --- | --- |
| Aplicação completa, API e PWA | http://localhost:8000 |
| Frontend em modo dev | http://localhost:5173 |
| Documentação da API | http://localhost:8080 |
| PostgreSQL | localhost:5432 |

### Variáveis de ambiente

| Variável | Onde é lida | Descrição |
| --- | --- | --- |
| `DATABASE_URL` | backend | String de conexão do PostgreSQL. |
| `SECRET_KEY` | backend | Chave usada pelo Wisp para assinar o cookie de sessão. |
| `ADMIN_EMAIL` | backend | E-mail do administrador criado no primeiro start. |
| `ADMIN_PASSWORD` | backend | Senha desse administrador. |
| `VITE_API_URL` | frontend | Base da API quando o front é publicado separado. O padrão é `/api`. |

<br>

## API

Todas as rotas vivem sob `/api` e são declaradas em [`backend/src/server/web.gleam`](backend/src/server/web.gleam), que é a fonte de verdade do contrato. A especificação está em [`backend/docs/openapi.yaml`](backend/docs/openapi.yaml) e sobe junto com a stack em `http://localhost:8080`.

| Grupo | Prefixo |
| --- | --- |
| Saúde do servidor | `GET /api/healthcheck` |
| Autenticação | `/api/auth` |
| Startup, tags e Canvas | `/api/startup` |
| Empresa | `/api/company` |
| Demandas, candidaturas e recomendações | `/api/company/demand` |
| Conexões | `/api/company/:id/connection` e `/api/startup/:id/connection` |
| Catálogos de segmento, serviço, tecnologia e atuação | `/api/segment`, `/api/service`, `/api/technology`, `/api/expertise` |
| Consentimento LGPD | `/api/lgpd/policy/current` e `/api/{startup,company}/:id/lgpd` |
| Administração | `/api/admin` |

Caminhos desconhecidos sob `/api` devolvem `404`. Qualquer outro caminho devolve o documento da SPA, para o roteador do frontend resolver.

<br>

## Testes

**Frontend**, em `frontend/`:

```bash
npm run lint          # oxlint
npm run build         # tsc -b e build do Vite
npm test -- --run     # 160 testes em 28 arquivos
```

**Backend**, em `backend/`:

```bash
gleam format --check src/ test/
gleam check
DATABASE_URL="postgres://aluno:123@localhost:5432/senac" gleam test   # 448 testes
```

O workflow `backend-test` roda `gleam test` contra um PostgreSQL real a cada push em `main` e `develop` e em todo Pull Request que toque o backend. Quando ele passa em `main`, o `docker-build` publica a imagem no GHCR.

<br>

## Estrutura

```text
RecinTech/
├── Dockerfile               # build multi-stage do frontend e do backend
├── docker-compose.yaml      # PostgreSQL, aplicação (8000) e documentação (8080)
├── backend/
│   ├── database/schema/     # 00_tables.sql e 01_seed.sql, aplicados no primeiro start
│   ├── docs/                # api.md e openapi.yaml
│   ├── src/server/          # web, matchmaking, admin, lgpd, demand, startup, company, connection
│   └── test/                # Gleeunit
└── frontend/
    ├── src/components/      # UI, dashboards, modais e formulários
    ├── src/pages/           # páginas públicas, catálogo, dashboards e admin
    ├── src/lib/             # clientes de API, hooks e utilitários
    └── src/test/            # Vitest e Testing Library
```

<br>

## Contribuindo

```text
main              código estável
develop           integração do time
feat/<nome>       nova funcionalidade
fix/<nome>        correção
refactor/<nome>   refatoração
docs/<nome>       documentação
```

Rode lint, checagem de tipos e testes nos dois lados antes de abrir o Pull Request.

<br>

## Equipe

| Pessoa | Frente |
| --- | --- |
| [Bianca Guimarães](https://github.com/BiancagscCabral) | Front-end, pesquisa e melhoria contínua |
| [Eduardo Pereira](https://github.com/edudxs) | Documentação técnica e gestão de projeto |
| [Gislany Araujo](https://github.com/gislanysa) | Front-end e owner do repositório |
| [João Marcos](https://github.com/jmtmds) | Front-end e documentação técnica |
| [Pedro Ayres](https://tangled.org/kacaii.dev) | Back-end |
| [Reideclildon Paulo](https://github.com/kiing12) | Back-end |

<br>

## Licença

MIT. Ver [LICENSE](LICENSE).
