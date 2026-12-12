# TaskFlow Design 2.0 — Frente 3A: Apresentação visual de `_buildTaskCard` (`UI-ATIV-004` — Recorte Parcial 3)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência base:** `1ba0d32`  
**Situação mantida no Catálogo v2:** **`Parcialmente modernizada`** (grade mensal + estrutura do modal “Atividades do dia” + apresentação visual de `_buildTaskCard` / mini-Gantt; carrossel de imagens, subdiálogos, ações, serviços, permissões, vínculos SAP e `_getTasksForMonth` permanecem fora deste recorte).

## 1. Causas raiz corrigidas
- **Blocos sólidos nos chips de recursos (`_buildResourceChip`):** `RichText` não herda `DefaultTextStyle` (perdendo `fontFamily: 'Roboto'` nos testes e gerando blocos). Substituído por `Text.rich(...)` com `typography.bodySmall` e `colors.textPrimary`.
- **Overflow horizontal de 236 px em valores longos (`_buildResourceChip`):** `Row` sem `Flexible` estourava a largura do modal com listas longas de executores. `Text.rich` agora fica em `Flexible(child: Text.rich(..., softWrap: true))`.
- **Superfícies claras fixas no tema Escuro (`_buildTaskCard` e `_buildMiniGanttTimeline`):** migradas para tokens TFDS (`colors.surfaceElevated` no card em Dark Mode, `colors.background` no painel do mini-Gantt, `colors.surface` / `colors.surfaceSecondary` nos dias, `SapTableStyle.enabledBorderColor`, `colors.textPrimary` / `colors.textSecondary`, `typography.cardTitle` / `labelSmall` / `bodySmall`).
- **Badges, ícones de comando e `Observações:`:** cores ajustadas para manter contraste em **Claro**, **Escuro** e **AXIA**, preservando a semântica de tipo, status, `Subtarefa`, segmentos (`Execução`, `Deslocamento`, `Planejamento`) e foco do dia selecionado.

## 2. Comparação Antes × Depois
| Aspecto | Antes (`1ba0d32`) | Depois (Recorte 3) |
|---|---|---|
| **Superfície do card e mini-Gantt no Dark Mode** | `Colors.white` / `#F8FAFC` fixos | Camadas TFDS (`surfaceElevated` / `background` / `surface` / `surfaceSecondary`) |
| **Chips de recursos (`Local`, `Equipe`, `Executores`, `Frota`, `Coord.`, `Regional/Divisão`)** | Blocos sólidos (`RichText` sem herdar fonte) + **`RenderFlex overflowed by 236 px`** | Texto nítido e legível (`Text.rich` + `Flexible`), zero overflow inclusive com nomes longos |
| **Observações e badges (`PROG`, `ANDA`, `CONC`, `Subtarefa`)** | Fundo âmbar claro fixo / contraste reduzido no Dark Mode | Tema âmbar adaptado no Dark Mode e contraste reforçado nos badges semânticos |

Evidências em `docs/design/taskflow-design-2.0/live_audit/frente3a_day_task_card/{antes,depois}/`:
- `card_multi_claro_1440.png`
- `card_multi_escuro_1440.png`
- `card_multi_axia_1440.png`
- `card_single_escuro_1440.png`
- `card_multi_escuro_1366_escala125.png`

## 3. Validação técnica
- `flutter analyze --no-pub lib/widgets/maintenance_calendar_view.dart` → **0 erros** (48 warnings/infos pré-existentes, zero regressões).
- `run_flutter_test_safe.sh --dart-define=PHASE=depois test/widgets/day_task_card_test.dart` → **`2 / 2` aprovados**, cobrindo:
  - Claro, Escuro e AXIA (`1440×900`) com tarefa multi-segmento, recursos longos e observações;
  - Tarefa de 1 dia (`1 dia`, `Dia 1 de 1`);
  - `1366×768` com **escala de texto `1.25`** sem overflow;
  - Presença textual legível de locais, equipes, executores e coordenador;
  - Navegação de **avanço (`1 → 2 → 3`) e retorno (`3 → 2 → 1`)** no modal, confirmando associação correta de cada card e abertura do menu de comandos (`Editar`, `Duplicar`, `Inserir Subtarefa`, `Excluir`) + botão `Abrir chat da tarefa`.

## 4. Separação escala × zoom real Chrome DEV e pendências
- **Escala de texto (`TextScaler.linear(1.25)` em widget test):** validada em `1366×768`.
- **Zoom real de página a 125% no Chrome DEV:** **pendente** (CDP indisponível nesta execução).
- **Fora deste recorte (pendente de autorização separada):** carrossel de imagens, subdiálogos, ações, serviços, permissões, vínculos SAP e decisão separada sobre o último dia de períodos com horários diferentes em `_getTasksForMonth`.
