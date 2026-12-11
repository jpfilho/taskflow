# 18 — Evolução Visual do Módulo de Solicitações de Intervenção (SI)

**Branch:** `exp/atividades-visual-evolution` (worktree `task2026_exp_atividades`)  
**Data:** 10/12/2026  
**Escopo:** `SIView` (Tabela, Cards, Calendário, Dashboard e Modal de Detalhes), validação de `SiCalendarView` e `SiDashboardView`.  
**Checkpoints preservados:** `b61cb30` (Atividades), `dee85d2` / `9446305` (SAP), `68564aa` (Equipes), `64e2a4d` / `725ebe7` (Frota), `c876e4b` / `974d1f6` (Gestão de Horas).  
**Ambiente validado:** DEV (Flutter Web `build/web_exp`, 339 SIs reais, porta `127.0.0.1:8780`) — **Produção intacta**.

---

## 1. Inventário Arquitetural e Mapa de Funcionalidades Existentes

| Arquivo | Linhas | Papel Real no Sistema |
|---|---|---|
| `lib/models/si.dart` | 282 | Modelo `SI` com 21 campos (`solicitacao`, `tipo`, `textoBreve`, `local`, `localInstalacao`, `dataCriacao`, `criadoPor`, `dataInicio`, `dataFim`, `horaInicio`, `horaFim`, `statusSistema`, `statusUsuario`, `cntrTrab`, `cen`, `valido`, `atribAT`, `dataImportacao`). |
| `lib/services/si_service.dart` | 764 | Consulta paginada/filtrada na view `sis_com_local`, contagem, importação CSV SAP e consulta de vínculos com tarefas (`_sisProgramadasIds` / `_sisProgramadasInfo`). |
| `lib/widgets/si_view.dart` | ~2.630 | Tela principal com 4 modos (`Tabela`, `Cards`, `Calendário`, `Dashboard`), filtros rápidos (`Abertas`/`Concluídas`/`Todas`), painel de filtros expansível com cache (`ScreenFilterCacheService`), importação CSV, exportação tabular, criação/vinculação de tarefas e modal de detalhes. |
| `lib/widgets/si_calendar_view.dart` | 391 | Calendário mensal de SIs por data (já aderente ao TFDS em Light/Dark/AXIA). |
| `lib/widgets/si_dashboard_view.dart` | 885 | Dashboard gerencial com 6 KPIs (`Total`, `Abertas`, `Concluídas`, `Programadas`, `Não Programadas`, `Em Atraso`), gráfico mensal, Top 7 Locais, Distribuição por Tipo, SIs Críticas em Atraso e rankings (já aderente ao TFDS em Light/Dark/AXIA). |
| `lib/widgets/si_selection_dialog.dart` | 1.236 | Seletor de SI nos formulários de Atividades (preservado intacto). |

---

## 2. Regras de Negócio, Status e Vínculos (Preservados 100%)

- **Status Sistema SAP (`status_sistema`):** códigos técnicos preservados integralmente (`CRI.`, `PREP`, `CONC`, `CANC`, etc.).
- **Status Usuário SAP (`status_usuario`):** códigos técnicos preservados integralmente (`CRSI`, `CRSI ANEX`, `FSER`, `DVMN`, `CONC`, `CANC`, etc.), agora apresentados em badge estruturado legível nos 3 temas.
- **Status de Programação no TaskFlow (`Status`):** diferencia `Programada` (com cor do status da tarefa vinculada e contador `+N` quando há múltiplas tarefas) de `Não Programada`.
- **Regra de Atraso (`_isSiAtrasada`):** considera apenas SIs **abertas** (exclui `CONC`, `CANC`, `ENC`) cuja `dataFim < hoje` — preservada integralmente sem marcar registros históricos encerrados como atraso ativo.
- **Integração com Atividades e ATs:** preservados os 3 comandos diretos por linha (`Visualizar Detalhes`, `Criar Tarefa` pré-preenchida e `Vincular a Tarefa` existente), o link clicável na coluna `Tarefa Vinculada` (com suporte a múltiplas tarefas) e a exibição do campo `Atrib. AT` no modal de detalhes.

---

## 3. Problemas Visuais Encontrados ("Antes") e Melhorias Aplicadas ("Depois")

| Problema Comprovado nas Capturas "Antes" | Melhoria Aplicada em `SIView` |
|---|---|
| Toolbar centralizada com vazios laterais e quebra desalinhada em `1366×768` | **Toolbar em 3 grupos** (`width: double.infinity`) idêntica a Notas SAP e Ordens SAP: Grupo 1 (`SIs` + `Abertas/Concluídas/Todas`), Grupo 2 (`Tabela/Cards/Calendário/Dashboard`), Grupo 3 (`Importar CSV/Atualizar/Filtros/Exportar`). |
| Cabeçalho da tabela pálido (`Light`) / quase preto sem hierarquia (`Dark`) | **Cabeçalho Navy corporativo (`SapTableStyle.headerNavy` + `headerTextStyle`)** consistente com Atividades, Notas, Ordens, Equipes, Frota e Horas. |
| Divisórias horizontais muito suaves em Light e Dark | **Divisórias horizontais nítidas (`SapTableStyle.tableBorder` — padrão `GANTT-H06`)** ao longo de todas as 12 colunas. |
| Falta de sinalização rápida por linha sem poluir toda a tabela | **Padrão `ADD-08C`:** indicador lateral discreto de `3px` (cor da tarefa se programada, vermelho se em atraso, neutro se não programada) + fundo semântico suave + hover. |
| Paginação inferior alta (`~70px`) e barra de contexto simples | **`SapTableStyle.contextBar`** + **`SapTableStyle.compactPaginationBar` (`36px`)**, liberando espaço vertical para mais registros. |
| Baixo aproveitamento horizontal em `1440×900` (cortava em `Local Instalação`) | Espaçamento compacto `SapTableStyle` + `Scrollbar` horizontal dedicada (`thumbVisibility: true`): agora exibe `Local Instalação`, `Tarefa Vinculada`, `Data Início` e `Data Fim` em `1440×900` e todas as 12 colunas até em `Zoom 125%`. |
| Horários de intervenção (`horaInicio`/`horaFim`) ocultos na tabela e nos detalhes | Exibição discreta de horários (`HH:mm`, `tabularFigures`) abaixo da data quando preenchidos + tooltip completo + inclusão de `Local`, `Hora Início`, `Hora Fim`, `Atrib. AT` e `Data Criação` no modal de detalhes. |
| `Status Usuário` em texto plano sem destaque | Badge estruturado com borda e superfície semântica preservando o código técnico exato. |

---

## 4. Auditoria Gerencial e Oportunidades Estratégicas Futuras (`taskflow-strategic-intelligence`)

### Perguntas já respondidas pelo módulo
- Quais SIs estão cadastradas, abertas, concluídas, programadas, não programadas e em atraso (Tabela + Dashboard com 6 KPIs).
- Quais instalações/locais e tipos de SI concentram mais demandas (Top 7 Locais, Distribuição por Tipo, Top 5 Subestações e Top 5 Solicitantes).
- Quais períodos e horários de intervenção estão previstos e quais tarefas estão vinculadas (Tabela + Calendário + Links diretos).

### Oportunidades futuras (separadas — não implementadas nesta etapa)
1. **Reativar/evoluir visualização Gantt de SI** (já há infraestrutura comentada `_exibirGantt` em `si_view.dart`) reaproveitando `ActivitySplitLayout` + `GANTT-H06` + modos de escala temporal para visualizar janelas de intervenção lado a lado com Atividades.
2. **Filtro rápido "Programadas / Não Programadas" e "Em Atraso"** na toolbar (espelhando Notas SAP / Ordens SAP) para priorização imediata sem abrir o painel avançado.
3. **Cruzamento automático SI × Período da Atividade Vinculada** para alertar divergências entre a janela autorizada na SI e a data programada da equipe.

---

## 5. Validação Técnica, Testes e Artefatos

- **`flutter analyze --no-pub lib/widgets/si_view.dart`:** **0 erros e 0 warnings**.
- **Testes automatizados (wrapper seguro `sqlite3: source: system`, sem desabilitar TLS):** **103/103 testes aprovados** (zero overflow):
  - **Novo teste dedicado:** `test/widgets/si_views_test.dart` (5 testes cobrindo `SIView` nos 3 temas em `1920×1080`, responsividade `1440×900` e `1366×768`, toggle de filtros, `SiCalendarView` e `SiDashboardView` com fixtures representativas nos 3 temas, e preservação do parse de datas/horários/status em `SI.fromCSVParts`).
  - **Regressão completa preservada (98 testes):** Gestão de Horas, Horas SAP, `SapTableStyle`, Frota, Notas SAP e toda a suíte `test/design_system/`.
- **Build Web DEV:** `build/web_exp` compilado em 32,6s e validado ao vivo em Chrome DEV (339 SIs reais, Light/Dark/AXIA, `1920×1080`, `1440×900`, `1366×768`, `Zoom 125%`, Cards, Calendário e Dashboard).
- **Galeria Portátil (100% offline, Base64, 0 URLs externas):** `docs/design/taskflow-design-2.0/live_audit/galeria_si_evolucao_portatil.html`
- **Pacote ZIP:** `docs/design/taskflow-design-2.0/live_audit/galeria_si_evolucao.zip`
- **Rollback:** commit isolado na branch `exp/atividades-visual-evolution` (`git revert <hash>`).
