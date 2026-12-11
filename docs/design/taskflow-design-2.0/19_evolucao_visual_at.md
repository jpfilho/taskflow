# 19 — Evolução Visual e Consolidação Final: Módulo de Autorizações de Trabalho (AT)

**Branch:** `exp/atividades-visual-evolution` (worktree `task2026_exp_atividades`)  
**Data:** 10/12/2026  
**Checkpoints do módulo AT:**
- `6ccef12` — Evolução visual inicial AT (Tabela full-width, Filtros `ADD-02B2`, Cards, Calendário Dark Mode, Dashboard, Modal).
- `f8d799c` — **Commit 1 (Correções funcionais comprovadas):** filtro `Programadas / Não Programadas` na Tabela + paginação/contadores/exportação, exclusão de `CANC`/`ENCE`/`ENTE` do alerta de atraso, remoção da coluna `Tipo` duplicada, `await _loadFiltros()` contra race condition inicial de `Abertas` e `trim()` de agrupamentos (`CRSI`).
- `99851a5` — **Commit 2 (Refinamentos visuais finais):** Cards recolhidos em 4 zonas horizontais (100% da largura), Cards expandidos em 3 grupos responsivos e Modal `_mostrarDetalhesAT` responsivo (`740px` em 2 colunas).

**Checkpoints preservados:** `b61cb30`..`7d9d92f` (Atividades, Notas SAP, Ordens SAP, Equipes, Frota, Gestão de Horas, SI).  
**Ambiente validado:** DEV (Flutter Web `build/web_exp`, 79 ATs em `Abertas`, 134 ATs em `Todas` — 16 Programadas + 118 Não Programadas — porta `127.0.0.1:8780`) — **Produção intacta**.

---

## 1. Diagnóstico e Correção das 5 Inconsistências Investigadas

### 1.1. Filtro `Todas / Programadas / Não Programadas` (Corrigido em `f8d799c`)
- **Causa raiz comprovada:** `_buildTabelaView` (e `_buildSplitTabelaGanttView`) iterava sobre `_ats` (página crua do backend) em vez da lista filtrada `paginatedList`; além disso, `_totalATs` e `_exportarATs()` ignoravam `_filtroProgramacao`, impedindo encontrar ATs programadas fora da página 1.
- **Correção aplicada:** extraído helper puro `ATView.filtrarPorProgramacao(...)`. Quando `_filtroProgramacao != 'todas'`, Tabela, Cards, contadores (`contextBar`), paginação (`compactPaginationBar`) e exportação (`_exportarATs`) operam sobre `allAtsList` filtrado (paginado localmente de 50 em 50), enquanto Calendário e Dashboard mantêm o universo filtrado completo (`allAtsList`).
- **Evidência ao vivo:** em `Todas`, `Programadas` exibe **`16 ATs • 16 nesta página`** (todas com vínculos reais `CONC`, `PROG`, `CANC`, `RPAR`, `+2`, `+1`) e `Não Programadas` exibe **`118 ATs • 50 nesta página`** (`16 + 118 = 134` exato).

### 1.2. ATs Canceladas (`CANC`) Sinalizadas como Atrasadas (Corrigido em `f8d799c`)
- **Causa raiz comprovada:** em `at_view.dart` (Tabela e Cards), `isVencida` verificava apenas `!statusUsuario.contains('CONC')`, omitindo `CANC`, `ENCE` e `ENTE` — divergindo de `AtsDashboardView` e de `SIView._isSiAtrasada` (**confirmado que SI já exclui `CANC`/`CONC`/`ENC` corretamente e não foi alterado**).
- **Correção aplicada:** criado helper puro `ATView.isAtAtrasada(at)` excluindo `CONC`, `CANC`, `ENCE` e `ENTE` (em `statusUsuario` e `statusSistema`), aplicado uniformemente na Tabela e nos Cards, preservando integralmente datas, horários e status originais.
- **Evidência ao vivo:** ATs `CANC` (`100000158905`, `100000158495`, `100000158490`, etc.) exibem `31/12/2025 17:00` sem badge vermelho; apenas ATs `CRSI` abertas vencidas (`100000158914`, `100000197760`, etc.) recebem o alerta vermelho.

### 1.3. Coluna `Tipo` Duplicando `Status Usuário` (Corrigido em `f8d799c`)
- **Causa raiz comprovada:** auditado `lib/models/at.dart` (221 linhas) e `AT.fromCSVParts` — **não existe campo `tipo` independente no modelo `AT` nem na importação/banco**. A coluna `Tipo` da tabela e a linha `Tipo` do modal renderizavam `at.statusUsuario ?? '-'` (cópia do layout de SI, que possui `si.tipo`).
- **Correção aplicada:** removidas a coluna redundante `Tipo` na tabela (agora com 11 colunas limpas, cabendo integralmente em `1440×900` sem rolagem horizontal) e a linha duplicada `Tipo` no modal `_mostrarDetalhesAT`, sem inventar classificações nem preencher com campo arbitrário.

### 1.4. Duplicidade Visual de `CRSI` no Dashboard (`44` + `22` → `66`) (Corrigido em `f8d799c`)
- **Causa raiz comprovada:** `ats_dashboard_view.dart` agrupava `at.statusUsuario?.toUpperCase()` sem `.trim()`, separando `'CRSI'` (44) e `'CRSI '` (22) em duas barras/fatias distintas no gráfico `Distribuição por Status do Usuário`.
- **Correção aplicada:** criado helper puro `AtsDashboardView.normalizarChaveAgrupamento(...)` (remove espaços nas extremidades, NBSP/caracteres invisíveis e colapsa espaços internos, apenas na camada visual, sem alterar o banco), aplicado em `porStatusUsr`, `porStatusSis`, `porLocal`, `porCntrTrab` e `abertasPorLocal`.
- **Evidência ao vivo:** `CRSI: 66 (49%)`, `CONC: 61 (46%)`, `CANC: 7 (5%)` — **Total = 134** exato em Claro e Escuro.

### 1.5. Verificação dos Filtros de Situação (`Abertas` exibindo apenas 6 ATs) (Corrigido em `f8d799c`)
- **Causa raiz comprovada:** em `_initAndLoadATs()`, `_loadFiltros()` era disparado **sem `await`** antes de `_loadATs()`. Na carga inicial, `_statusDisponiveis` estava vazio e `_loadATs()` caía no fallback hardcoded `{'PREP', 'LIBE', 'ENCE', 'ENTE'}`, ocultando todas as ATs com `status_sistema = 'CRI.'` / `'CRI. MREL'` (onde estão as 66 ATs `CRSI` abertas!). Além disso, o critério existente de `Abertas` filtra por `status_sistema` sem `ENCE`/`ENTE`, razão pela qual ATs com `PREP`/`CRI.` e `status_usuario = CANC/CONC` continuam incluídas nesse filtro.
- **Correção aplicada:** adicionado `await _loadFiltros()` antes de `_loadATs()` e `_loadTodasATsParaEstatisticas()`, preservando integralmente o critério existente de `Abertas` (`!ENCE && !ENTE`).
- **Evidência ao vivo:** `Abertas` passou de 6 ATs incompletas para **79 ATs reais** (`Página 1 de 2`) já no carregamento inicial.

---

## 2. Refinamentos Visuais Finais (`99851a5`) e Comparação SI × AT

| Componente | Refinamento Aplicado em R2 | Oportunidade de Reaproveitamento SI × AT |
|---|---|---|
| **Cards Recolhidos** | `LayoutBuilder` (`>= 900px`): 4 zonas horizontais (Identificação+Local+SI \| Descrição+Tarefa expandindo \| Status+Programação \| Período alinhado à direita), altura compacta e 100% de aproveitamento horizontal. | Candidato futuro a helper visual compartilhado (`SapSummaryCard`) após aprovação de AT, sem acoplar regras de negócio. |
| **Cards Expandidos** | 3 grupos responsivos (`Identificação e Informações Técnicas` \| `Situação e Período` \| `Programação e Ações`) em 3 colunas (`>= 1240px`), 2 colunas (`>= 820px`) ou empilhados em telas menores. | Padrão de seção (`_buildDetailSectionTitle` + `_buildInfoRow`) diretamente reaproveitável em SI/Ordens/Notas. |
| **Modal `_mostrarDetalhesAT`** | Largura confortável `740px` em desktop (limitada em telas menores), badges de Local e Status no cabeçalho e 2 colunas lado a lado (`>= 560px`), preservando todos os campos reais sem duplicação de `Tipo`. | Mesmo padrão de modal responsivo em 2 colunas pode ser adotado futuramente em `_mostrarDetalhesSI`. |

---

## 3. Validação Técnica, Testes e Artefatos

- **`flutter analyze --no-pub`** em `at_view.dart`, `ats_calendar_view.dart` e `ats_dashboard_view.dart`: **0 erros e 0 warnings**.
- **Testes automatizados (wrapper seguro `sqlite3: source: system`, sem desabilitar TLS):** **163/163 testes aprovados** (zero overflow):
  - `test/widgets/at_views_test.dart`: testes unitários de `ATView.filtrarPorProgramacao`, `ATView.isAtAtrasada` (`CANC`/`CONC`/`ENCE`/`ENTE`/aberta vencida/futura), `AtsDashboardView.normalizarChaveAgrupamento` (`CRSI` com espaços e NBSP), além de widget tests de `ATView`, `AtsCalendarView` e `AtsDashboardView` nos 3 temas e 3 resoluções comprovando unificação de `CRSI`.
  - Suíte completa de regressão preservada (SI, Gestão de Horas, Horas SAP, Frota, Notas SAP e `test/design_system/`).
- **Build Web DEV:** `build/web_exp` compilado em 32,8s e validado ao vivo em Chrome DEV (protocolo anti-cache).
- **Galeria Portátil Final Enxuta (100% offline, 20 imagens Base64, 0 URLs externas):** `docs/design/taskflow-design-2.0/live_audit/galeria_at_final_portatil.html`
- **Pacote ZIP Final:** `docs/design/taskflow-design-2.0/live_audit/galeria_at_final.zip`
- **Limitações / Pendências para eventual decisão funcional futura (fora do escopo visual):**
  - Avaliar com a gestão se o filtro `Abertas` de AT (e de SI) deve continuar filtrando exclusivamente por `status_sistema` (`!ENCE && !ENTE`) ou passar a excluir também `status_usuario` `CONC`/`CANC` no backend.
  - Saneamento futuro na importação CSV/banco para aplicar `.trim()` em `status_usuario` persistido.
- **Rollback:** commits isolados na branch `exp/atividades-visual-evolution` (`f8d799c`, `99851a5` e commit de testes/docs).
