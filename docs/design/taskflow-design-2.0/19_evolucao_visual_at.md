# 19 — Evolução Visual e Consolidação: Módulo de Autorizações de Trabalho (AT)

**Branch:** `exp/atividades-visual-evolution` (worktree `task2026_exp_atividades`)  
**Data:** 10/12/2026  
**Escopo:** `ATView` (Tabela full-width, Filtros Avançados `ADD-02B2`, Modo Cards recolhido/expandido, Modal `_mostrarDetalhesAT`), `AtsCalendarView` e `AtsDashboardView`.  
**Checkpoints preservados:** `b61cb30`..`7d9d92f` (Atividades, Notas SAP, Ordens SAP, Equipes, Frota, Gestão de Horas, SI).  
**Ambiente validado:** DEV (Flutter Web `build/web_exp`, 6 ATs em `Abertas` e 128–134 ATs reais em `Todas`, incluindo AT programada `100000158900` vinculada à tarefa `MP SAM do BCS 05H2`, porta `127.0.0.1:8780`) — **Produção intacta**.

---

## 1. Auditoria Técnica e Regras Comprovadas no Código (Sem Alterar Regras)

| Dimensão | Diagnóstico Comprovado no Código / Dados DEV | Ação Tomada |
|---|---|---|
| **Mapeamento de arquivos** | `lib/models/at.dart`, `lib/services/at_service.dart`, `lib/widgets/at_view.dart`, `lib/widgets/ats_calendar_view.dart`, `lib/widgets/ats_dashboard_view.dart`, `lib/widgets/at_selection_dialog.dart`. | Evolução visual aplicada exclusivamente nas 3 views principais (`at_view.dart`, `ats_calendar_view.dart`, `ats_dashboard_view.dart`); zero alteração em models, services, banco ou regras. |
| **ATs `CANC` exibindo badge de atraso na Tabela** | Em `at_view.dart`, `isVencida` verifica `!isConcluida` (`statusUsuario.contains('CONC')`), mas **não exclui `CANC`**. Por isso, as 2 ATs `CANC` (`100000158905` e `100000158495`, `Fim Base = 31/12/2025`) aparecem com badge vermelho na tabela, enquanto no Dashboard `vencidas` exclui `isConc` e `isCanc`. | Regra preservada intacta e documentada para eventual decisão funcional futura. |
| **Coluna `Tipo` duplicando `Status Usuário`** | Na tabela (`at_view.dart`), tanto `Tipo` quanto `Status Usuário` renderizam `at.statusUsuario ?? '-'`. | Ordem e colunas conhecidas preservadas integralmente; registrado como achado de backlog funcional. |
| **Composição do Dashboard (`134 ATs`)** | Em `ats_dashboard_view.dart`, o universo é particionado em 3 conjuntos mutuamente exclusivos: `66 abertas + 61 concluídas + 7 canceladas = 134`. `Em Atraso` (`37`) considera apenas ATs abertas (`37 / 66 = 56% das abertas`; `28%` do total). | Composição tornada explícita na faixa de contexto do topo (`Universo carregado: 134 ATs (66 abertas · 61 concluídas · 7 canceladas)`), no card `Total de ATs` (`7 canceladas`) e em `Em Atraso` (`56% das abertas`). |
| **Status `CRSI` duplicado no gráfico por espaço final** | Nos dados reais DEV (`134 ATs`), `Distribuição por Status do Usuário` exibiu duas entradas `CRSI` (`44 (33%)` e `22 (16%)`), evidenciando variação de espaço em branco (`trim()`) no valor armazenado em `status_usuario`. | Preservado sem alterar lógica de agregação; registrado como oportunidade de saneamento futuro. |
| **Semântica temporal do Calendário** | Em `ats_calendar_view.dart` (`_getATsForMonth`), cada AT é posicionada exclusivamente por **`at.dataFim`** (sem fallback para `dataInicio`), sobre `allAtsList`. | Regra preservada, documentada na legenda sob o mês (`"ATs posicionadas pela Data Fim"`) e removida a paginação falsa (`Página 1 de X`) da barra de contexto no modo Calendário. |
| **Dark Mode quebrado no Calendário e Filtros** | `ats_calendar_view.dart` usava `Colors.white` / `Colors.grey[300]!` e os filtros de `at_view.dart` usavam `Colors.grey[100]` / `Colors.white`. | Substituídos integralmente por tokens `TFColors` e `SapTableStyle`, garantindo contraste AA nos 3 temas (Claro, Escuro e AXIA). |

---

## 2. Evoluções Visuais Aplicadas

| Área | Melhorias Consolidadas |
|---|---|
| **Toolbar em 3 Grupos (`at_view.dart`)** | Largura total (`double.infinity`) com `Grupo 1` (`ATs` + `Todas/Abertas/Concluídas` + `Todas/Programadas/Não Programadas`), `Grupo 2` (`Tabela/Cards/Calendário/Dashboard`) e `Grupo 3` (`Atualizar/Filtros/Exportar`) usando `SapTableStyle`. Linha única equilibrada em `1920×1080` e quebra limpa por grupos completos em `1440×900` e `1366×768` (zero botão órfão). |
| **Filtros Avançados (`ADD-02B2`)** | Campos `Status Sistema`, `Local`, `Status Usuário`, `Data Início`, `Data Fim`, `Ano (Data Fim)`, `Mês (Data Fim)` e `Limpar` padronizados via `SapTableStyle.filterFieldDecoration`, 100% compatíveis com Dark Mode e destaque de filtros ativos. |
| **Tabela Full-Width (`at_view.dart`)** | `LayoutBuilder` + `Scrollbar` horizontal + `ConstrainedBox(minWidth: constraints.maxWidth)` + `SapTableStyle.wrapDataTable` + `tableBorder` (`GANTT-H06`) + cabeçalho navy + indicador lateral `ADD-08C` (3px) + fundo semântico suave em ATs programadas + badges de Local adaptados ao Dark Mode + `tabularFigures` em `AT`, `Início Base` (+ `validoDesde`), `Fim Base` (+ `validoAte`, inclusive dentro do badge de atraso) + paginação compacta (`36px`). |
| **Modo Cards (`at_view.dart`)** | Cabeçalho horizontal rico com indicador lateral `ADD-08C`, número AT + copiar, Local adaptado ao tema, `Status Sistema` + `Status Usuário`, badge de programação, `SI` vinculada (quando preenchida), período `Início → Fim` (com alerta de atraso), `Texto Breve` e chip da tarefa vinculada; expansão estruturada preservando `Ver Detalhes`, `Criar Tarefa`, `Vincular a Tarefa` e lista de tarefas vinculadas. |
| **Modal `_mostrarDetalhesAT`** | Passou a exibir também `Local`, horários `Válido Desde`/`Válido Até` junto às datas, `CntrTrab`, `Criado Por` e `Data Criação` (16 campos), mantendo total legibilidade em Claro e Escuro. |
| **Calendário (`ats_calendar_view.dart`)** | Dark Mode corrigido com `TFColors`, finais de semana (`Dom`/`Sáb`) diferenciados, pill do dia atual, segmentos `10.5px` (`tabularFigures`) exibindo `AT · Local` + dot colorido de tarefa vinculada + tooltip completo, legenda temporal e abertura de detalhes ao clicar no card do dia. |
| **Dashboard (`ats_dashboard_view.dart`)** | Faixa de contexto do universo carregado, 6 KPIs em 100% da largura (`>= 1020px`), subtítulos `canceladas` e `% das abertas`, barras proporcionais na distribuição por status do usuário, rodapé orientativo em `ATs Críticas em Atraso` quando `> 6` e empilhamento responsivo nos rankings em mobile. |

---

## 3. Oportunidades Estratégicas Identificadas (`taskflow-strategic-intelligence`)

1. **Alinhar critério de atraso entre Tabela e Dashboard para ATs `CANC`**: avaliar com a gestão se `isVencida` na tabela deve excluir `statusUsuario.contains('CANC')` como já ocorre no Dashboard.
2. **Normalizar `status_usuario.trim()` na importação/agregação**: evita a duplicação visual de `CRSI` (`44` + `22`) no gráfico de distribuição.
3. **Diferenciar coluna `Tipo` ou consolidar com `Status Usuário`**: hoje ambas exibem `at.statusUsuario`; se não houver campo `tipo` distinto na tabela `ats`, avaliar em etapa funcional futura se a coluna redundante pode dar lugar ao **`Código SI`** vinculado.
4. **Habilitar filtragem local de `Programadas / Não Programadas` também na Tabela**: atualmente `paginatedList` (filtrado por `_filtroProgramacao`) é aplicado em Cards, enquanto `_buildTabelaView` itera sobre `_ats`; vale padronizar em futura rodada funcional.

---

## 4. Validação Técnica, Testes e Artefatos

- **`flutter analyze --no-pub`** em `at_view.dart`, `ats_calendar_view.dart` e `ats_dashboard_view.dart`: **0 erros e 0 warnings**.
- **Testes automatizados (wrapper seguro `sqlite3: source: system`, sem desabilitar TLS):** **160/160 testes aprovados** (zero overflow):
  - Novo `test/widgets/at_views_test.dart`: `ATView` (3 temas × `1920`/`1440`/`1366` + toggle de filtros), `AtsCalendarView` (3 temas + legenda temporal), `AtsDashboardView` (3 temas × 3 resoluções + composição com `canceladas` e `% das abertas`) e `AT.fromMap`.
  - Suíte completa de regressão preservada (SI, Gestão de Horas, Horas SAP, Frota, Notas SAP e `test/design_system/`).
- **Build Web DEV:** `build/web_exp` compilado em 32,7s e validado ao vivo em Chrome DEV com inspeção direta de todas as capturas PNG.
- **Galeria Portátil (100% offline, 24 imagens Base64, 0 URLs externas):** `docs/design/taskflow-design-2.0/live_audit/galeria_at_evolucao_portatil.html`
- **Pacote ZIP:** `docs/design/taskflow-design-2.0/live_audit/galeria_at_evolucao.zip`
- **Rollback:** commit isolado na branch `exp/atividades-visual-evolution` (`git revert <hash>`).
