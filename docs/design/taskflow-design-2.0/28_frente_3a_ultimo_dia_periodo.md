# TaskFlow Design 2.0 — Frente 3A: Correção do último dia do período (`UI-ATIV-004` — `_getTasksForMonth`)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência base:** `f0e119a`  
**Situação mantida no Catálogo v2:** **`Parcialmente modernizada`** (grade mensal + estrutura do modal + `_buildTaskCard`/mini-Gantt aceitos + correção funcional de `_getTasksForMonth` aguardando aceite).

## 1. Causa raiz reproduzida
Em `_getTasksForMonth`, o cálculo comparava e avançava `DateTime` **com horário**:
- `10/08 18:00 → 11/08 12:00`: o laço avançava `currentDate.add(Duration(days: 1))` para `11/08 18:00`, que já é posterior a `11/08 12:00`, **omitindo o dia 11**.
- Atividade iniciando no último dia do mês após meia-noite (`31/08 08:00 → 31/08 17:00` ou `14:00 → 19:00`): `monthEnd = DateTime(2026, 8, 31)` (meia-noite `00:00`) recortava `endDate` para `31/08 00:00`, **omitindo o dia 31**.

Reprodução no teste `test/widgets/maintenance_calendar_period_days_test.dart` antes da correção:
- **`SEG-10-11`** falhou no dia 11 (`Found 0 widgets` na célula `11`).

## 2. Correção aplicada
- Novo helper privado `_addTaskForCivilPeriod(...)` em `lib/widgets/maintenance_calendar_view.dart` reutilizado tanto por `ganttSegments` quanto pelo fallback (`task.dataInicio` / `task.dataFim`):
  - Descarta intervalos invertidos **antes** da normalização (`if (rawEnd.isBefore(rawStart)) return;`), rejeitando também inversões no mesmo dia por horário (`20/08 18:00 → 20/08 12:00`).
  - Normaliza início e fim para **dias civis** (`DateTime(y, m, d)`), em coerência com o mini-Gantt.
  - Recorta por dia civil ao mês exibido (`monthStart` .. `monthEnd`, inclusivo).
  - Avança com `DateTime(y, m, d + 1)` (sem deriva de horário/DST).
  - Preserva **horários originais** nas instâncias de `Task` e `GanttSegment`, preferência por `ganttSegments`, fallback para `task.dataInicio`/`task.dataFim` e deduplicação por `task.id` + dia.

## 3. Dias exibidos — Antes × Depois (Agosto/2026)
| Cenário | Origem | Antes (`f0e119a`) | Depois |
|---|---|---|---|
| `10/08 18:00 → 11/08 12:00` (`SEG-10-11`) | `ganttSegments` | Apenas **10** (dia 11 omitido) | **10 e 11** (+ abertura da lista do dia 11) |
| `10/08 18:00 → 11/08 12:00` (`FB-10-11`) | fallback `Task` | Apenas **10** (dia 11 omitido) | **10 e 11** (+ abertura da lista do dia 11) |
| `31/08 08:00 → 31/08 17:00` (`SEG-31-NOITE`) | `ganttSegments` | **Nenhum** (dia 31 omitido) | **31** (+ abertura da lista do dia 31) |
| `31/08 14:00 → 31/08 19:00` (`FB-31-TARDE`) | fallback `Task` | **Nenhum** (dia 31 omitido) | **31** (+ abertura da lista do dia 31) |
| `30/07 20:00 → 02/08 09:00` (`VIRADA-MES`) | fallback `Task` | **1 e 2** | **1 e 2** (não inclui 3) |
| Segmentos sobrepostos `14..15` e `15..16` (`SOBREPOSTA`) | `ganttSegments` | **14, 15, 16** (1 entrada no dia 15) | **14, 15, 16** (deduplicado no dia 15) |
| Intervalo invertido entre dias `20/08 → 18/08` (`INVERTIDA`) | fallback `Task` | **Nenhum** | **Nenhum** |
| Intervalo invertido no mesmo dia `20/08 18:00 → 20/08 12:00` (`INVERTIDA-MESMO-DIA-FB` / `-SEG`) | fallback e `ganttSegments` | **Nenhum** (regressão em `c035eba` exibia dia 20) | **Nenhum** (rejeitado antes da normalização) |

## 4. Validação técnica
- `flutter analyze --no-pub lib/widgets/maintenance_calendar_view.dart` → **0 erros** (48 avisos/infos pré-existentes, zero regressões).
- `run_flutter_test_safe.sh` nos 4 arquivos de `UI-ATIV-004` (`maintenance_calendar_period_days_test.dart`, `maintenance_calendar_view_test.dart`, `day_tasks_modal_test.dart`, `day_task_card_test.dart`) → **`8 / 8` aprovados**.

## 5. Fora de escopo e pendências preservadas
- **Intocados:** carrossel de imagens, subdiálogos, ações, dados persistidos e demais cálculos de programação.
- **Pendência preservada:** **zoom real de página a 125% no Chrome DEV** (CDP indisponível).

## 6. Registro de aceite formal
- **Situação:** **Aceito** — `UI-ATIV-004` permanece como **`Parcialmente modernizada`** no Catálogo v2 (**40/114** interfaces com avanço — **35,1%**; **16/114** plenamente consolidadas — **14,0%**).
- **Checkpoints de referência:** `c035eba` (inclusão do último dia por dias civis), `f742253` (rejeição de intervalos invertidos antes da normalização) e `8074b14` / `6b65123` (atualizações do Catálogo v2).
- **Pendências preservadas:** **zoom real de página a 125% no Chrome DEV**, carrossel de imagens, subdiálogos e ações.
- **Próximo passo:** qualquer novo recorte exige **autorização separada**.
