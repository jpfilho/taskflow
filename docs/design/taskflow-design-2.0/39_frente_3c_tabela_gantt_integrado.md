# 39 — Frente 3C: Legibilidade de TAREFA e ALERTAS na Tabela Integrada ao Gantt

- **Status:** Checkpoint local reversível (sem homologação/aceite, sem catálogos, sem push/merge)
- **Branch:** `exp/taskflow-3c-task-table`
- **Base:** `5f63c13`
- **Arquivos no recorte:**
  - `lib/widgets/activity_gantt_view.dart`
  - `test/features/task_table/activity_gantt_table_cells_test.dart`
  - `docs/design/taskflow-design-2.0/39_frente_3c_tabela_gantt_integrado.md`

## 1. Escopo da melhoria

Recorte focado exclusivamente na legibilidade das colunas **`TAREFA`** e **`ALERTAS`** do painel esquerdo de `ActivityGanttView` (rota desktop principal em `main.dart`), corrigindo textos escuros fixos (`Colors.black87` e `Colors.grey[600]`) sobre superfícies semânticas escuras e ativando o contraste temático no badge de alertas.

- **Reuso de tokens e apresentação da `TaskTable`:**
  - Reaproveitamento de `TaskTableHierarchyTitle` e `TaskTableRowKind` a partir de `lib/widgets/task_table.dart` via `import ... show`, sem modificar `task_table.dart`.
  - Extração da apresentação em widgets puros e montáveis offline em `lib/widgets/activity_gantt_view.dart`: `ActivityGanttTaskTitleCell` e `ActivityGanttAlertasCell`.
- **Contraste e legibilidade nos 3 temas TFDS (Claro, Escuro e AXIA):**
  - Títulos principais, subtarefas, linhas de período por executor e frota e respectivos períodos passam a usar os tokens semânticos TFDS, atingindo contraste WCAG `>= 4.5:1` contra a superfície semântica de linha nos pares representativos (`PROG`, `ANDA`, `CONC`, `CANC`).
  - `WarningsBadge` na coluna `ALERTAS` passa a usar `useThemeColors: true`, garantindo contraste `>= 4.5:1` no contador e `>= 3.0:1` nos ícones (incluindo estado vazio `Icons.check_circle_outline` sobre o fundo efetivo da linha).
- **Comportamento e geometria preservados:**
  - Altura fixa de `50 px`, larguras de coluna desktop/mobile (`TaskTableColumn.tarefa` e `TaskTableColumn.alertas`) e recuo hierárquico por nível preservados.
  - Textos e fallbacks de executor/frota (`executor`/`frota` → `tarefa`), formatação de período, clique (`onTap` e seleção de linha), `Tooltip` de título principal quando `task.tarefa.length > 34` com `550 ms` e tooltips de hierarquia (`Subtarefa`, `Período por executor`, `Período por frota`) mantidos sem regressão.
  - Expansão, divisão redimensionável, scroll unificado, cálculos, serviços, lista de colunas, painel do Gantt à direita e `main.dart` inalterados.

## 2. Validação técnica e evidências visuais

### Evidências visuais independentes (galeria temporária)

- **Endereço:** `http://localhost:8780/previas/task-table-gantt/` (HTTP 200 e PNGs conferidos).
- **Conjunto determinístico:** mesmos 4 registros fictícios nas capturas **Antes Escuro** e **Depois Escuro / Claro / AXIA**.
- **Nota de escopo visual:** a galeria temporária exibe apenas o recorte do painel esquerdo; a coluna de tipo `LINHA` presente nas prévias é estritamente didática para identificação dos níveis.

### Validação automatizada e análise estática

- **Widget tests:** `15/15` aprovados — 5 testes offline deste recorte (`test/features/task_table/activity_gantt_table_cells_test.dart`, sem montar `ActivityGanttView` completo e sem inicializar Supabase) e 10 testes de regressão de linhas.
- **Análise estática (`flutter analyze`):** 0 erros, mantendo exatamente os mesmos 10 avisos e 41 infos da base `5f63c13`, sem diagnósticos novos.
- **Acessibilidade e geometria offline:** escala de texto `1.25` (`TextScaler.linear(1.25)`) e geometria fixa validadas sem overflow nos 3 temas.

## 3. Pendências e limites

- Validação com **zoom real 125%** e inspeção em **tela completa em sessão DEV** continuam pendentes.
- Este documento registra apenas um checkpoint técnico local reversível — não constitui homologação, aceite nem atualização de catálogos.
