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

## 5. Delta de fechamento (contraste dos badges + CSV)
- **Contraste WCAG AA dos badges de status (`_getStatusBadgeTextColor`):** preservando a cor semântica da barra lateral e do fundo do badge (`alpha 0.12` no Claro/AXIA e `0.20` no Escuro).

| Status | Antes Claro/AXIA | Depois Claro/AXIA | Antes Escuro | Depois Escuro |
|---|---|---|---|---|
| `PROG` | `#2196F3` / `#E4F2FE` (**2,74:1**) | `#1D4ED8` / `#E4F2FE` (**5,88:1**) | `5,23:1` | `#93C5FD` / `#1F3F60` (**6,01:1**) |
| `ANDA` | `#FF9800` / `#FFF3E0` (**1,97:1**) | `#9A3412` / `#FFF3E0` (**6,66:1**) | `6,14:1` | `#FDBA74` / `#4B3F2F` (**6,07:1**) |
| `CONC` | `#4CAF50` / `#EAF5EA` (**2,48:1**) | `#166534` / `#EAF5EA` (**6,37:1**) | `5,55:1` | `#86EFAC` / `#27443F` (**7,53:1**) |
| Neutro | `#9E9E9E` / `#F3F3F3` (**2,41:1**) | `#475569` / `#F3F3F3` (**6,83:1**) | `5,73:1` | `#CBD5E1` / `#38404F` (**7,02:1**) |

- **CSV corrigido (`03_catalogo_interfaces.csv`):** linha `UI-ATIV-004` re-serializada via `csv.writer` com aspas corretas em `tipo_avaliacao`. Validada com `csv.reader`: **27 campos**, correspondência exata com `02_catalogo_interfaces.json` em `situacao` (`Parcialmente modernizada`), `tipo_avaliacao`, `checkpoint`, `evidencia_visual` e `proxima_acao`.

## 6. Registro de aceite formal
- **Situação:** **Aceito** como recorte parcial — `UI-ATIV-004` permanece como **`Parcialmente modernizada`** no Catálogo v2 (**40/114** interfaces com avanço — **35,1%**; **16/114** plenamente consolidadas — **14,0%**).
- **Checkpoints de referência:** `019460e` (implementação visual, testes e capturas Antes × Depois), `830172f` (atualização inicial do Catálogo v2) e `eaf152a` (delta de contraste WCAG AA dos badges e correção do CSV).
- **Pendências preservadas:** zoom real de página a 125% no Chrome DEV, carrossel de imagens, subdiálogos, ações e decisão separada sobre o cálculo do último dia dos períodos em `_getTasksForMonth`.
- **Próximo passo:** qualquer novo recorte exige **autorização separada**.
