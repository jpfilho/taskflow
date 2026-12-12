# TaskFlow Design 2.0 — Frente 3A: Calendário de Manutenção (`UI-ATIV-004` — Recorte Parcial: Grade Mensal)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência base:** `a53aed8`  
**Cobertura deste recorte:** **PARCIAL** — somente cabeçalho mensal, navegação, grade, células, destaque de hoje (`isToday`) e legibilidade das pílulas na grade mensal. **Fora do escopo:** conteúdo do modal, ações de tarefa, serviços, vínculos SAP, permissões e `_getTasksForMonth`.

## 1. Alterações realizadas
- Aplicados tokens do TFDS (`context.tfColors`, `context.tfTypography`, `SapTableStyle.enabledBorderColor`, `TFPrimitiveColors.blue600`) em `_buildMonthNavigator`, `_buildCalendar`, `_buildWeekdayHeaders`, `_buildCalendarGrid` e `_buildDayCell`.
- Cabeçalho padronizado: tooltips `Mês anterior` / `Próximo mês` e subtítulo **`Atividades posicionadas pelos períodos programados`**.
- `LayoutBuilder` movido para dentro do `Expanded` (garantindo 6ª semana inteira em meses de 6 linhas).
- `SingleChildScrollView` adicionado nas células de dia (eliminou o **`RenderFlex overflowed by 15 pixels`** em `1366×768` escala `1.25`).
- Pílulas de status com fundo suave + borda semântica + texto `colors.textPrimary` (preservando `_getStatusColor`).
- Contratos dos 2 pontos de entrada em `main.dart`, lista filtrada, fallback `TaskService.getAllTasks()`, deduplicação por tarefa/dia e abertura do modal na data selecionada **100% preservados**.

## 2. Comparação Antes × Depois (Agosto/2026 — 6 semanas)
| Aspecto | Antes (`a53aed8`) | Depois (Recorte 1) |
|---|---|---|
| **Cabeçalho Dark Mode** | `Colors.grey[50]` com título `Agosto 2026` **invisível** | Superfície TFDS escura com contraste nítido e subtítulo |
| **Células Dark Mode** | Fundo `Colors.white` hardcoded | Superfície TFDS escura com bordas `SapTableStyle` |
| **Dia 15 em `1366×768` escala `1.25`** | **`RenderFlex overflowed by 15 pixels`** | **Zero overflow** (3 pílulas + `+2` + rolagem interna) |
| **6ª semana (`30` e `31`)** | Espaço estimado manualmente | Área real via `LayoutBuilder` (`day31CellRect.bottom <= gridRect.bottom + 0.5`) |

## 3. Achado preexistente documentado (não alterado)
- Em **`_getTasksForMonth`** (`L2829-2869`), quando `segmentStart` possui hora posterior à hora de `segmentEnd` no último dia (ex.: início dia 10 `18:00`, fim dia 11 `12:00`), o passo `currentDate.add(const Duration(days: 1))` ultrapassa `segmentEnd` e pode omitir o último dia. Mantido intacto para decisão separada.

## 4. Validação técnica
- `flutter analyze --no-pub lib/widgets/maintenance_calendar_view.dart` → **0 erros** (49 infos/warnings pré-existentes fora do recorte).
- `run_flutter_test_safe.sh --dart-define=PHASE=depois test/widgets/maintenance_calendar_view_test.dart` → **`2 / 2` aprovados** (3 temas, 6 semanas com célula inteira do dia 31, deduplicação de segmentos sobrepostos, cruzamento Jul→Ago nos dias `1..4`, tarefa sem segmentos no dia `31`, e abertura da lista em `31/08/2026`).
- **Evidências:** `docs/design/taskflow-design-2.0/live_audit/frente3a_maintenance_calendar/{antes,depois}/`.

## 5. Separação escala × zoom real Chrome DEV
- **Escala de texto (`TextScaler.linear(1.25)` em widget test):** validada em `1366×768`, zero overflow e 6ª semana inteira.
- **Zoom real de página a 125% no Chrome DEV:** **pendente** (CDP indisponível nesta execução).

## 6. Próximo passo
Aguardando aceite deste recorte parcial da **grade mensal de `UI-ATIV-004`** antes de avançar aos diálogos internos.


## 7. Aceite formal do recorte da grade mensal (`UI-ATIV-004`)
- **Decisão:** recorte da grade mensal de **`UI-ATIV-004` ACEITO — `Parcialmente modernizada`** (*grade mensal aceita, diálogos pendentes*).
- **Data do aceite:** `2026-12-12`.
- **Checkpoints registrados:**
  - **`3f90bcf`** — implementação da grade mensal e evidências Antes × Depois.
  - **`c2892d1`** — atualização inicial do catálogo.
- **Progresso do Catálogo v2:** **40/114 interfaces com avanço (35,1%)**, com **16/114 (14,0%)** plenamente consolidadas.
- **Comportamento visual no dia denso (`1366×768`, escala de texto `125%`):** exibe **duas pílulas visíveis e `+2`**; a terceira pílula fica acessível na rolagem interna da célula, sem overflow.
- **Pendências preservadas:**
  1. **Zoom real de página a 125%** no Chrome DEV.
  2. Evolução dos **diálogos internos** (lista do dia e ações).
  3. Decisão separada sobre o **último dia de períodos com horários diferentes** em `_getTasksForMonth`.
- **Próximo passo:** rodada encerrada. A evolução dos diálogos e qualquer mudança no cálculo de períodos exigem autorização separada.
