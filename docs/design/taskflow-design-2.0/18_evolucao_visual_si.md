# 18 — Evolução Visual e Consolidação Final: Módulo de Solicitações de Intervenção (SI)

**Branch:** `exp/atividades-visual-evolution` (worktree `task2026_exp_atividades`)  
**Data:** 10/12/2026  
**Escopo:** `SIView` (Tabela full-width, Cards recolhidos/expandidos, Modal de Detalhes), `SiCalendarView` e `SiDashboardView`.  
**Checkpoints preservados:** `b61cb30`..`974d1f6` + `59bc608` (Evolução inicial de SI).  
**Ambiente validado:** DEV (Flutter Web `build/web_exp`, 339–589 SIs reais incluindo página 2 com vínculos `CONC`/`PROG`/`ANDA`, porta `127.0.0.1:8780`) — **Produção intacta**.

---

## 1. Diagnósticos Técnicos Comprovados no Código (Sem Alterar Regras)

### 1.1. Diagnóstico dos 27 registros no Dashboard (`339` vs `73 + 239 = 312`)
- Em `lib/widgets/si_dashboard_view.dart` (linhas 65–74), o cálculo classifica cada SI em **3 categorias mutuamente exclusivas**:
  1. `canceladas` (`status_usuario` ou `status_sistema` contendo `'CANC'`) → **`27` registros**.
  2. `concluidas` (`status_usuario` contendo `'CONC'` ou `status_sistema` contendo `'ENCE'`/`'ENTE'`) → **`239` registros**.
  3. `abertas` (demais registros) → **`73` registros**.
- Soma exata: **`73 + 239 + 27 = 339`**. O valor `stats['canceladas']` já existia, mas não aparecia na UI; agora está explícito na faixa de contexto do topo do Dashboard e no card `Total de SIs`.

### 1.2. Diagnóstico do Escopo dos Filtros no Dashboard
- Quando `Abertas` está ativo na toolbar, `_loadTodasSIsParaEstatisticas` filtra pelo **`status_sistema` diferente de `ENCE`/`ENTE`** (o mesmo universo exibido na Tabela).
- Dentro desse conjunto, o Dashboard contabiliza como `Concluídas` também as SIs cujo **`status_usuario` contém `'CONC'`** (ex.: `PREP` + `CONC ANEX`). Esse comportamento foi preservado intacto e tornado transparente na faixa de contexto do Dashboard.

### 1.3. Diagnóstico das 47 SIs em Atraso
- Comprovado em `si_dashboard_view.dart` (linhas 96–99): `if (!isConc && !isCanc) { if (diffDias < 0) vencidas++; }` — todas as **47 SIs em atraso** pertencem exclusivamente às **73 SIs abertas** (`47 / 73 = 64%` das abertas; `47 / 339 = 14%` do total).
- Mantido o percentual `14%` sobre o total e adicionado o subtítulo discreto **`64% das abertas`** no card `Em Atraso`.

### 1.4. Diagnóstico da Semântica Temporal do Calendário
- Comprovado em `lib/widgets/si_calendar_view.dart` (linhas 204–215): `final date = si.dataFim ?? si.dataInicio;` — o calendário posiciona cada SI em um único dia (**Data Fim**, com fallback para **Data Início**), usando `_todasSIs` (todas as páginas filtradas, não apenas a página atual).
- Essa regra foi preservada sem alterações, documentada na legenda do cabeçalho do calendário (`"SIs posicionadas pela Data Fim (ou Data Início quando sem Data Fim)"`), e removida a paginação falsa (`"Página 1 de 7"`) da barra de contexto no modo Calendário.

### 1.5. Diagnóstico dos Horários `00:00`
- Comprovado em `lib/models/si.dart` (linha 91): `00:00:00` é tratado como valor padrão do SAP quando o horário não foi preenchido. O helper `_formatHoraVisivel` oculta `00:00:00` da exibição secundária na tabela (preservando o valor original no tooltip), destaca horários reais (`08:30`, `08:45`, `12:45`, `16:30`) com maior contraste (`11px`, `w600`, `tabularFigures`) e **passou a exibir também o horário dentro do badge de `Data Fim` em atraso** (`⚠ 08/12/2026 16:30`).

---

## 2. Refinamentos Visuais Finais (Rodada 2)

| Área | Melhoria Aplicada |
|---|---|
| **Tabela Full-Width (`si_view.dart`)** | `LayoutBuilder` + `ConstrainedBox(minWidth: constraints.maxWidth)` — elimina completamente as margens vazias laterais em `1920×1080` preservando a rolagem horizontal em `1440×900`, `1366×768` e `Zoom 125%`. Largura de `Texto Breve` ampliada para `280px` com tooltip. |
| **Cores de Locais no Dark Mode (`si_view.dart`)** | `_getLocalColor` / `_getLocalTextColor` adaptados ao tema escuro (superfícies translúcidas + textos claros de alto contraste), mantendo o mapeamento semântico intacto no Light e AXIA. |
| **Modo Cards (`si_view.dart`)** | Cabeçalho recolhido redesenhado horizontalmente com indicador lateral `ADD-08C`, número da SI + copiar, Tipo, Local adaptado ao tema, Status Sistema + Status Usuário, situação da programação, período completo (`Início → Fim` com alerta de atraso), tarefa vinculada e Texto Breve — preservando expansão/recolhimento e todas as ações. |
| **Calendário (`si_calendar_view.dart`)** | Segmentos ampliados de `8px` para `10.5px` (`tabularFigures`) exibindo `SI · Local` com borda semântica lateral e tooltip completo, destaque de finais de semana (`Dom`/`Sáb`), pill azul no dia atual e legenda da regra temporal. |
| **Dashboard (`si_dashboard_view.dart`)** | Faixa de contexto do universo carregado, 6 KPIs ocupando 100% da largura em desktop largo (`>= 1020px`), `27 canceladas` no card Total, `64% das abertas` em `Em Atraso`, legenda compacta próxima ao donut em `Distribuição por Tipo` com barras proporcionais e rodapé orientativo em `SIs Críticas em Atraso`. |

---

## 3. Validação Técnica, Testes e Artefatos

- **`flutter analyze --no-pub`** em `si_view.dart`, `si_calendar_view.dart` e `si_dashboard_view.dart`: **0 erros e 0 warnings**.
- **Testes automatizados (wrapper seguro `sqlite3: source: system`, sem desabilitar TLS):** **103/103 testes aprovados** (zero overflow):
  - `test/widgets/si_views_test.dart`: `SIView` nos 3 temas e resoluções `1920`/`1440`/`1366`, toggle de filtros, `SiCalendarView` (incluindo legenda temporal) e `SiDashboardView` (validando composição com `canceladas` nos 3 temas e 3 resoluções), além de `SI.fromCSVParts`.
  - Suíte completa de regressão preservada (Gestão de Horas, Horas SAP, `SapTableStyle`, Frota, Notas SAP e `test/design_system/`).
- **Build Web DEV:** `build/web_exp` compilado em 32,7s e validado ao vivo em Chrome DEV (incluindo página 2 com SIs programadas `CONC`, `PROG`, `ANDA` e tarefas vinculadas reais).
- **Galeria Portátil Final (100% offline, 24 imagens Base64, 0 URLs externas):** `docs/design/taskflow-design-2.0/live_audit/galeria_si_final_portatil.html` (inclui Seção 7 com capturas reais do modal `_mostrarDetalhesSI` nos temas Claro e Escuro).
- **Pacote ZIP Final:** `docs/design/taskflow-design-2.0/live_audit/galeria_si_final.zip`
- **Status:** **Aprovado pelo usuário e encerrado** (Tabela, Cards, Calendário, Dashboard e Modal de Detalhes).
- **Rollback:** commit isolado na branch `exp/atividades-visual-evolution` (`git revert <hash>`).
