# TaskFlow Design 2.0 — Frente 3A: Modal “Atividades do dia” (`UI-ATIV-004` — Recorte Parcial 2)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência base:** `cb16d4e`  
**Situação mantida no Catálogo v2:** **`Parcialmente modernizada`** (grade mensal + estrutura do modal “Atividades do dia”; **conteúdo do `_buildTaskCard`**, subdiálogos, ações de tarefa, serviços, vínculos SAP e `_getTasksForMonth` permanecem fora deste recorte).

## 1. Alterações realizadas
- **`_showDayTasks` (`Dialog`):** `backgroundColor: colors.surface` e borda TFDS no Dark Mode.
- **`_DayTasksModal`:**
  - Cabeçalho TFDS nos 3 temas (**Claro**, **Escuro**, **AXIA**): ícone, título **`Atividades do dia X`** em `colors.textPrimary`, data completa em `colors.textSecondary`, contador **`X de N`** em `colors.surfaceSecondary` com borda `SapTableStyle`, e botão **`Fechar`** em `colors.textPrimary`.
  - Divisórias sutis separando cabeçalho, conteúdo e rodapé.
  - **Indicador adaptativo no rodapé:** `<= 10` tarefas mantém pontos TFDS dentro de `SingleChildScrollView(horizontal)`; `> 10` tarefas exibe **`Página X / N`** — eliminou o **`RenderFlex overflowed by 93 pixels`** reproduzido com 25 tarefas em `520×700`.
  - Preservados: `PageView`, ordem das atividades, `Anterior` / `Próxima` e rolagem interna do conteúdo.

## 2. Comparação Antes × Depois
| Aspecto | Antes (`cb16d4e`) | Depois (Recorte 2) |
|---|---|---|
| **Título no Dark Mode** | `Color(0xFF0F172A)` — **invisível** | `colors.textPrimary` — alto contraste |
| **Contador e `Fechar`** | Pill branca hardcoded / ícone cinza fraco | Tokens TFDS (`surfaceSecondary`, `textPrimary`, `SapTableStyle`) |
| **Rodapé com 25 tarefas em `520×700`** | **`RenderFlex overflowed by 93 px`** | **`Página 1 / 25`**, zero overflow |

Evidências em `docs/design/taskflow-design-2.0/live_audit/frente3a_day_tasks_modal/{antes,depois}/` (capturadas com `RepaintBoundary` fora do `MaterialApp`, incluindo sobreposição real do modal).

## 3. Validação técnica
- `flutter analyze --no-pub lib/widgets/maintenance_calendar_view.dart` → **0 erros** (48 warnings/infos pré-existentes).
- `run_flutter_test_safe.sh --dart-define=PHASE=depois test/widgets/day_tasks_modal_test.dart` → **`2 / 2` aprovados** (1 tarefa sem rodapé, 5 tarefas nos 3 temas e em `1366×768` escala `1.25`, 25 tarefas em `520×700` com `Página 1 / 25`, navegação `Anterior`/`Próxima` de `1 de 5` até `5 de 5`, estados desabilitados e `Fechar`).

## 4. Separação escala × zoom real Chrome DEV e pendências
- **Escala de texto (`TextScaler.linear(1.25)` em widget test):** validada em `1366×768`.
- **Zoom real de página a 125% no Chrome DEV:** **pendente** (CDP indisponível nesta execução).
- **Fora deste recorte (pendente de autorização separada):** conteúdo do `_buildTaskCard` (ainda claro no Dark Mode), subdiálogos, ações de tarefa, serviços, vínculos SAP e `_getTasksForMonth`.
