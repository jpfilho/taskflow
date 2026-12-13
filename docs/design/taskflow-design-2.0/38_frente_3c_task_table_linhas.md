# Checkpoint Técnico Candidato — Frente 3C: Linhas da Tabela de Atividades (`UI-ATIV-002`)

## Identificação
- **Frente / Recorte**: Frente 3C — evolução visual das linhas da Tabela de Atividades (`UI-ATIV-002 TaskTable`)
- **Branch**: `exp/taskflow-3c-task-table`
- **Commit base**: `072b8b9` (checkpoint candidato da faixa superior da tabela)
- **Status**: **Candidato técnico local em worktree independente** — não constitui aceite formal nem homologação; não incorpora entregas da Frente 3B e não consolida a interface inteira (sem merge, push ou deploy)

## Escopo Implementado
- **Superfície opaca e contraste das linhas (`TaskTableRowSurface`)**:
  - Reaproveitamento de `ActivityTableStyle.statusRowBackground` com a cor de status cadastrada em `_statusMap` e o fallback existente (`TaskTableRowSurface.fallbackStatusColor`), eliminando fundos claros fixos e translúcidos no tema Escuro.
  - Contraste do título da linha `PROG` no repouso no tema Escuro elevado de **`1,05:1` para `17,06:1`** (`#F8FAFC` sobre `#FFFFFF` → `#F8FAFC` sobre `#0F172A`).
  - Estados interativos de hover, pressionamento e foco visível com tokens TFDS (`hover`, `selected`, `borderFocus`), mantendo seleção da linha e ativação por clique e teclado.
- **Hierarquia e período (`TaskTableHierarchyTitle`)**:
  - Diferenciação visual preservada e harmonizada nos 3 temas para linhas principais (`main`), subtarefas (`subtask`), períodos por executor (`executor`) e períodos por frota (`frota`), com borda lateral de `4 px` em tokens TFDS (`info`, `warning`, `success`), badges semânticos com contraste adequado, tooltips e exibição de `Período: ...` em `textSecondary`.
- **Contadores e recursos (`TaskTableResourceCounterCell`)**:
  - Números e ícones de `Frota`, `Chat`, `Anexos`, `Nota`, `Ordem`, `AT` e `SI` harmonizados com tokens TFDS (`textPrimary` nos contadores e tons semânticos legíveis nos ícones), preservando integralmente callbacks, condições de clique, `SapToleranciaIcon`, regras de contagem e modais existentes.
- **Alertas (`WarningsBadge` com opt-in exclusivo da tabela)**:
  - Integração do opt-in `useThemeColors: true` exclusivamente no `WarningsBadge` dentro de `_buildAlertasCell` em `lib/widgets/task_table.dart`.
  - A aparência padrão legada (`useThemeColors: false`) permanece preservada por padrão em `lib/features/warnings/presentation/widgets/warnings_badge.dart` para o `Gantt` e demais pontos fora da tabela.
- **Preservações estruturais**:
  - Altura fixa de `50 px` por linha e `1 px` na divisória de agrupamento (agora com token TFDS `borderStrong`).
  - Faixa superior e cabeçalho inferior de `072b8b9` (`25 px` / `50 px`, `TaskTableHeaderBar` e `ActivityTableStyle.columnHeaderContainer`), larguras e ordem das colunas, controladores horizontais/verticais, ordenação, hierarquia e ações de menu preservados.

## Arquivos no Commit Candidato
- `lib/widgets/task_table.dart`
- `test/features/task_table/task_table_rows_test.dart`
- `lib/features/warnings/presentation/widgets/warnings_badge.dart`
- `docs/design/taskflow-design-2.0/38_frente_3c_task_table_linhas.md`

## Evidências de Verificação

### 1. Widget tests offline (**18/18 passando**)
- **8/8** testes da faixa superior (`test/features/task_table/task_table_header_test.dart`);
- **10/10** testes das linhas e alertas (`test/features/task_table/task_table_rows_test.dart`).
- **Cobertura verificada** (sem inicializar `TaskTable` completa, serviços, `.env` ou Supabase):
  - Temas **Claro**, **Escuro** e **AXIA**;
  - Contraste mensurado nos pares configurados em teste (textos primários/secundários e números de recurso `>= 4,5:1`; indicadores acionáveis, badges hierárquicos, borda de foco e `WarningsBadge` `HIGH`/`MEDIUM`/`LOW` `>= 3:1` nos pares cobertos), incluindo caso neutro `PROG`, status padrão e status customizados representativos;
  - Fundo opaco no tema Escuro e diferenciação visual entre status e níveis hierárquicos;
  - Navegação sintética, clique na linha e em células clicáveis, foco por teclado (`Tab`/`Enter`), hover e preservação de `useThemeColors: false` em `WarningsBadge`;
  - Escala tipográfica `TextScaler.linear(1.25)` em largura estreita (`320 px` / colunas mobile) e preservação das alturas `50 px` (linha) e `1 px` (divisória de grupo).

### 2. Análise estática (`flutter analyze --no-pub`)
- **0 erros**;
- **5 warnings** anteriores preservados;
- **49 infos** (redução ante **50** na base `072b8b9`);
- **Nenhum diagnóstico novo** introduzido pelo recorte.

### 3. Comparação visual no navegador (prévias locais na porta `8780`)
Comparação realizada com os mesmos **sete registros sintéticos**:
- **Antes (tema Escuro)**: `http://localhost:8780/previas/task-table-rows-antes/?tema=escuro` (`/previas/task-table-rows-antes/?tema=escuro`)
- **Depois (tema Escuro)**: `http://localhost:8780/previas/task-table-rows/?tema=escuro` (`/previas/task-table-rows/?tema=escuro`)
- **Nota sobre as prévias**: são builds temporários de verificação visual; a prévia **Depois** monta os mesmos componentes reais da `TaskTable` utilizados nas linhas (`TaskTableRowSurface`, `TaskTableHierarchyTitle`, `TaskTableResourceCounterCell` e `WarningsBadge` com `useThemeColors: true`).

## Pendências e Limitações
- Falta validar a `TaskTable` completa integrada ao `GanttChart` em sessão DEV autorizada.
- Falta validar o zoom real de página a `125%` no navegador.
- Falta aceite formal pelo proprietário do produto/projeto.
- A suíte legada `test/features/task_table/task_table_test.dart` inicializa Supabase e permaneceu fora desta execução offline.
- Este documento registra apenas um candidato técnico reversível na branch `exp/taskflow-3c-task-table`, sem declaração de aceite, homologação, merge ou publicação em produção.
