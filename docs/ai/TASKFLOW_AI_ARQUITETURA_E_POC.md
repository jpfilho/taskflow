# TaskFlow AI — Arquitetura, Segurança e PoC (Fase 1)

> **Versão:** 1.0 (Fase 1 — PoC Dados Sintéticos)
> **Módulo:** `backend/taskflow_mcp/`
> **Status:** Implementado e validado localmente; publicação externa em DEV aguardando checkpoint de aprovação.

---

## 1. Arquitetura e Decisões Técnicas

- **Stack:** TypeScript + Node.js (`>=22`), `@modelcontextprotocol/sdk` (`^1.32.2`), `express` (`^5.2.1`), `zod` (`^4.0.0`), `express-rate-limit` (`^8.2.1`).
- **Transporte:** **MCP Streamable HTTP** em modo *stateless* (`StreamableHTTPServerTransport({ sessionIdGenerator: undefined })`), compatível com **Microsoft Copilot Studio** (`POST /mcp` para negociação, descoberta e execução; `GET`/`DELETE /mcp` retornam `405` em modo stateless).
- **Independência de Fornecedor e Banco:**
  - Nenhuma dependência de `@supabase/*`, `pg` ou SDK proprietário de LLM.
  - Na Fase 1, opera exclusivamente sobre `src/data/syntheticActivities.ts` (`data_mode: "synthetic"`).
- **Segregação DEV × PROD:** Container independente, `.env` próprio, zero compartilhamento de chaves com Supabase ou produção.

### Estrutura Modular (`backend/taskflow_mcp/src/`)
- `config/env.ts`: Validação *fail-closed* de variáveis de ambiente via Zod.
- `logging/logger.ts`: Logger JSON estruturado com sanitização automática (`[REDACTED]`) de chaves/tokens.
- `auth/apiKeyAuth.ts`: Autenticação por API Key em header (`x-api-key`) com `crypto.timingSafeEqual` sobre hash SHA-256 + rate limiting (`express-rate-limit`).
- `schemas/toolSchemas.ts`: Contratos Zod estritos (`.strict()`) de entrada e saída.
- `data/syntheticActivities.ts`: 12 atividades sintéticas cobrindo `SUBESTACAO`, `LINHA_TRANSMISSAO` e `OPERACAO`, e status `PROG`, `ANDA`, `CONC`, `CANC`, `RPGR`.
- `services/activityQueryService.ts`: Filtragem, paginação e cálculo determinístico de indicadores.
- `tools/registerTools.ts`: Registro das 3 ferramentas MCP com `readOnlyHint: true`.
- `mcp/createMcpServer.ts`: Fábrica do `McpServer`.
- `app.ts` / `server.ts`: Express com headers defensivos, limite de payload (`64 KB`), timeout (`10s`), `/health` e `/mcp`.

---

## 2. Catálogo de Ferramentas MCP (Fase 1 — Read-Only / Sintético)

| Ferramenta | Finalidade | Parâmetros Principais |
| :--- | :--- | :--- |
| `verificar_conexao` | Healthcheck funcional, versão, ambiente DEV e confirmação de modo sintético. | `echo?` (string até 100 chars) |
| `consultar_atividades` | Consulta paginada de atividades sintéticas. | `data_inicial?`, `data_final?`, `segmento?`, `equipe?`, `status?`, `local?`, `limite` (1–25, padrão 10), `offset` (0–500, padrão 0) |
| `resumo_programacao` | Indicadores determinísticos (totais por status, segmento, equipe, período e horas programadas) consistentes com `consultar_atividades`. | `data_inicial?`, `data_final?`, `segmento?`, `equipe?`, `local?` |

---

## 3. Segurança Implementada na Fase 1

- **Autenticação obrigatória (`fail-closed`):** Serviço não inicia sem `MCP_API_KEY` (>= 16 chars, não placeholder). Todas as rotas `/mcp` exigem `x-api-key` válida (`401` se ausente/inválida).
- **Proteção de borda:** Rate limit configurável (`429`), payload máximo `64 KB` (`413`), timeout `10s` (`504`), headers `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Cache-Control: no-store`.
- **Container sem privilégios:** Usuário não-root (`mcp`), sistema de arquivos `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges: true`, porta exposta apenas em `127.0.0.1:3005`.
- **Zero SQL / Zero Banco:** Sem acesso a PostgreSQL ou Supabase.

---

## 4. Proposta de Auditoria da Segurança Existente do TaskFlow (Fora do Escopo da Fase 1)

Conforme identificado na Fase 0 (sem alteração nesta etapa), recomenda-se auditoria dedicada antes da Fase 3 (dados reais):
1. **Políticas RLS:** Inventariar todas as políticas `USING (true)` para `anon` e definir plano de migração para autenticação verificada server-side.
2. **Comunicação HTTP:** Mapear todas as chamadas `http://` em `lib/config/supabase_config.dart` e `ad_auth.js` (LDAP porta 389) e validar transição para HTTPS/LDAPS.
3. **Validação de Permissões no Frontend:** Auditar telas `forRootOnly` sem guarda em `lib/main.dart`, `ConfiguracaoView`, auto-edição em `PerfilUsuarioView` e comportamento *fail-open* de `UsuarioService`.

---

## 5. Investigação Futura — Produção e Conectividade Corporativa

Manter produção completamente isolada até validação formal com TI/Segurança corporativa das seguintes opções:
- **Microsoft On-premises Data Gateway (OPDG)** + **Conectores REST personalizados** (OPDG não suporta roteamento nativo de MCP Streamable HTTP).
- **Azure API Management (Self-Hosted Gateway)**.
- **Microsoft Entra Application Proxy** / **Microsoft Entra Private Access**.
- **Compatibilidade com Zscaler** (inspeção TLS e liberação de endpoints Microsoft/Azure).
- **OAuth 2.0 (Entra ID)** com autorização individual por usuário (`regional_id`, `divisao_id`, `segmento_id`).
- **Licenciamento e consumo de créditos** do Microsoft Copilot Studio.

---

## 6. Infraestrutura DEV, Inicialização e Rollback

### Inicialização Local (Testes Isolados)
```bash
cd backend/taskflow_mcp
cp .env.example .env   # preencher MCP_API_KEY com openssl rand -hex 32
npm install
npm run build
npm test
npm start
```

### Inicialização em Container (Após Aprovação de Checkpoint)
```bash
cd backend/taskflow_mcp
docker compose up -d --build
curl -s http://127.0.0.1:3005/health
```

### Procedimento de Rollback
1. **Container:** `cd backend/taskflow_mcp && docker compose down` (remove apenas o container e a rede isolada `taskflow_mcp_net`, sem afetar Supabase, Node `3001` ou n8n).
2. **Nginx (se aplicado após checkpoint):** Remover o bloco `location = /mcp` do virtual host, validar com `nginx -t` e recarregar `systemctl reload nginx`.
3. **Copilot Studio:** Remover ou desativar a tool `TaskFlow AI MCP (DEV)` no agente em rascunho.

---

## 7. Histórico de Evolução

| Versão | Data | Descrição |
| :--- | :--- | :--- |
| `0.1` | 2026-12-11 | Fase 0: Auditoria técnica e arquitetura aprovada com condicionantes. |
| `1.0` | 2026-12-11 | Fase 1: Implementação modular `backend/taskflow_mcp`, 3 tools sintéticas, suíte de testes e documentação permanente. |

---

## 8. Registro da Publicação Controlada em DEV (Fase 1B — 2026-12-11)

- **Endpoint HTTPS publicado:** `https://api.taskflowv3.com.br/mcp`
- **Container:** `taskflow-mcp-server` (`127.0.0.1:3005:3005`, `mem_limit: 256m`, `cpus: 0.50`, `read_only: true`, usuário `mcp`).
- **Certificado TLS:** Renovado via `certbot certonly --nginx -d api.taskflowv3.com.br` (válido até `2027-03-11`).
- **Nginx:** Backup salvo em `/etc/nginx/sites-available/supabase.bak.20261211`; adicionada apenas a rota exata `location = /mcp` antes do bloco `location /`, validada com `nginx -t` e aplicada com `systemctl reload nginx`.
- **Evidências de Validação Externa (2026-12-11):**
  - `POST https://api.taskflowv3.com.br/mcp` sem chave e com chave inválida: `401`.
  - Acesso direto à porta `3005`: bloqueado (`127.0.0.1` + `ufw`).
  - `StreamableHTTPClientTransport` (`@modelcontextprotocol/sdk`): `listTools()` retornou `verificar_conexao`, `consultar_atividades` e `resumo_programacao`; execução das 3 tools retornou `dados_sinteticos: true` e consistência matemática (`4` atividades / `72h` em `LINHA_TRANSMISSAO`).
  - Serviços existentes preservados: Flutter Web (`8080/task2026/` -> `200`), Supabase Kong (`401` esperado sem `apikey`), Node (`3001` ativo) e todos os containers Supabase/n8n `Up`.

### Licenciamento e Consumo (Referência Microsoft — Fase 1B)
- **Modelo oficial Microsoft:** Cobrança por **Copilot Credits** (substituiu "messages"); *Agent action* (chamada de ferramenta/MCP) consome **5 Copilot Credits** por ação, além de **2 Credits** por resposta generativa (regras gerais Microsoft).
- **Isenção M365 Copilot:** Usuários internos autenticados com licença **Microsoft 365 Copilot** ativa em canais corporativos (Teams, M365 Copilot Chat) possuem isenção para ações/respostas padrão segundo a documentação geral; chamadas em canais externos/custom apps ou usuários sem licença consomem créditos do pool do tenant.
- **Condição a validar no tenant corporativo:** Verificar com TI/Licenciamento se há pool de Copilot Credits ativo, quais políticas DLP restringem conectores/MCP customizados e se o uso no Preview consome créditos do ambiente.


---

## 9. Fase 2 — Gateway Multi-Provedor de IA (DEV Gemini / Proxy Compatível → PROD Copilot Studio)

Implementado em `backend/taskflow_mcp/src/ai/` e integrado ao frontend Flutter em `lib/features/ai_assistants/`:

### 9.1 Arquitetura Unificada (Zero Alteração de Frontend ao Promover para Produção)
- **Contrato HTTP único para o Flutter (`/api/ai`):**
  - `GET /api/ai/status`: Retorna provedor ativo, modelo padrão, resumo do escopo organizacional do usuário (`userScope`: `regionais`, `divisoes`, `segmentos`, `centros_trabalho_permitidos`), contagem de memórias do usuário (`memoryFactsCount`), status de configuração (apenas dica mascarada, **nunca** segredos), modo de dados e catálogo das ferramentas deterministas.
  - `POST /api/ai/dev-config`: Exclusivo para `TASKFLOW_ENV=dev` (retorna `403` em `prod`/`test`); permite alternar em tempo real entre `gemini`, `openai_compatible` e `copilot` gravando segredos somente em `backend/taskflow_mcp/.env` (`0600`).
  - `POST /api/ai/chat`: Exige `X-Taskflow-User-Id` válido e ativo (*fail-closed* `401`/`403`), aplica no servidor o escopo organizacional do usuário (`Regional / Divisão / Segmentos`), injeta a memória persistente exclusiva daquele usuário e transmite resposta JSON ou streaming SSE token a token em tempo real (`stream: true`, consumido via `window.fetch` `ReadableStream` no Flutter Web sem buffer de XHR).
  - `GET/POST/DELETE /api/ai/memory` e `/api/ai/memory/conversations/:assistantId`: Memória de longo prazo (`facts`) e histórico de conversas estritamente isolados por `userId` (`0600`), incluindo a tool `salvar_memoria_usuario`.

### 9.2 Ferramentas Deterministas Read-Only Compartilhadas (`DATA_MODE=supabase_readonly`)
As mesmas **7 ferramentas operacionais** atendem simultaneamente ao Function Calling em DEV (`Gemini` / `OpenAI-Compatible`) e ao endpoint `POST /mcp` consumido pelo **Microsoft Copilot Studio** em Produção:
1. `resumo_operacional`: Contagens e agregações exatas de Tarefas, Notas SAP, Ordens, ATs e SIs.
2. `consultar_tarefas`: Filtros por busca textual, status, divisão, local, prioridade e janela de datas.
3. `consultar_notas_sap`: Filtros por número, texto, `local_instalacao`, `sala`, `equipamento`, tipo, prioridade e centro de trabalho.
4. `detalhar_nota_sap`: Retorna a Nota SAP completa, análise técnica (`notas_sap_analises`), anexos originais (`notas_sap_anexos`) e histórico de recorrência do mesmo equipamento.
5. `consultar_ordens_sap`: Consulta Ordens de Manutenção SAP abertas ou históricas.
6. `consultar_ats`: Consulta Autorizações de Trabalho (`ats`).
7. `consultar_sis`: Consulta Solicitações de Impedimento (`sis`).

### 9.3 Como Alternar para o Microsoft Copilot Studio em Produção (`10.140.50.12`)
Nenhuma alteração de código Flutter é necessária. No arquivo `.env` do servidor `taskflow_mcp` em Produção:
```env
NODE_ENV=production
TASKFLOW_ENV=prod
DATA_MODE=supabase_readonly
SUPABASE_REST_URL=http://10.140.50.12:8000/rest/v1
SUPABASE_ANON_KEY=<anon_key_prod>
AI_PROVIDER=copilot
AI_DEFAULT_MODEL=copilot-studio-agent
COPILOT_TOKEN_ENDPOINT=<url_token_endpoint_directline_do_agente_copilot_studio>
# (ou COPILOT_DIRECTLINE_SECRET=<segredo_directline>)
```
E exponha `/api/ai` no proxy reverso da API (`:3001` / Nginx) apontando para `http://127.0.0.1:3005/api/ai`, enquanto o Agente no Copilot Studio consome `POST /mcp` autenticado via `x-api-key`.
