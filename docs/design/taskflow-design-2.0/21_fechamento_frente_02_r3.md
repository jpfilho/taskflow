# TaskFlow Design 2.0 — Fechamento da Frente 2 (R3)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência de auditoria:** `58f1a4a`  
**Baseline Frente 1:** `d1d78e0`  
**Status:** Pronto para aceite da Frente 2 (**Frente 3A NÃO iniciada** — depende de autorização específica).

---

## 1. Correções de contraste WCAG AA (≥ 4,5:1)
| Componente | Antes | Depois (token TFDS) | Contraste final |
|---|---|---|---|
| Botões **`Adicionar Nota / Ordem / AT / SI`** (`task_form_dialog.dart`) | Branco sobre `Colors.blue` (`#2196F3`) — `3.12:1` (FAIL) | `TFPrimitiveColors.blue600` (Dark) / `blue700` (Light/AXIA) | **`5.17:1` / `6.70:1` (PASS)** |
| Botão **`Adicionar (N)`** / **`Vincular Selecionados`** nos seletores (Dark) | Branco sobre `blue500` (`#3B82F6`) — `3.68:1` (FAIL) | `TFPrimitiveColors.blue600` (`#2563EB`) no Dark Mode | **`5.17:1` (PASS)** |
| Placeholders da aba **`Básicas`** (`task_form_dialog.dart`) | `slate400` (`#94A3B8`) sobre branco — `2.56:1` (FAIL) | `TFPrimitiveColors.slate500` (`#64748B`) em Claro/AXIA; `slate400` no Dark | **`4.76:1` / `5.71:1` (PASS)** |
| Texto do badge **`Planejamento`** (`task_view_dialog.dart`) | `axiaYellow` (`#F9B50B`) `1.70:1` / `amber600` `2.86:1` (FAIL) | Dot/borda preservados; texto `#92400E` (`amber800`) em Claro/AXIA | **`6.68:1` AXIA / `6.37:1` Claro (PASS)** |

## 2. Resultado de `1000 px` em `1366×768` e zoom `125%`
- **`1440×900` (100%):** toda a aba `Básicas` (`Status *`, `Regional *`, `Divisão`, `Segmento *`, `Tipo *`, `Precisa de SI`, `Locais *`, `Tarefa`, `Apoios Operacionais`) visível sem rolagem, placeholders em 1 linha.
- **`1920×1080` (100%):** excelente respiro horizontal sem esticar excessivamente os campos (`r3c_form_edit_basicas_escuro_1920.png`).
- **`1366×768` com zoom `125%` (`TextScaler.linear(1.25)`):** zero overflow, **`Apoios Operacionais (opcional)`** alcançado via rolagem em Claro e Escuro (`r3c_form_create_basicas_1366_zoom125_claro.png` / `escuro.png`).

## 3. Matriz de cobertura (Catálogo v2)
| ID | Interface | Evidências R3 principais | Testes / validações | Status |
|---|---|---|---|---|
| `UI-ATIV-010` | `TaskViewDialog` | `r3_task_view_{claro,escuro,axia}_1440.png`, `r3c_task_view_axia_1440.png` | `task_view_dialog_test.dart` + contraste `Fechar` e `Planejamento` | ✅ Validado (widget) |
| `UI-ATIV-010.01` | `TaskSapNotesSection` | Coberto em `task_view_dialog_test.dart` (Claro/Escuro/AXIA) | `task_view_dialog_test.dart` | ✅ Validado (widget) |
| `UI-ATIV-011` | `TaskFormDialog` (Criação/Edição) | `r3_form_create_*`, `r3_form_edit_*`, `r3_width_{a..d}_*`, `r3c_form_create_basicas_1366_zoom125_*`, `r3c_form_edit_basicas_escuro_1920.png` | `task_form_dialog_test.dart`, `frente2_r3_renders_test.dart`, `frente2_r3_closure_test.dart` | ✅ Validado (widget) / ⏳ Pendente ao vivo com perfil autorizado |
| `UI-ATIV-012` | Subabas SAP (`TaskFormDialog`) | `r3c_form_edit_sap_{notas,ordens,sis,ats}_escuro_1440.png` | Título exclusivo validado nas 4 subabas | ✅ Validado (widget) |
| `UI-ATIV-013` | `AnexosSection` | `r3c_anexos_{vazio,preenchido,erro}_escuro_1440.png` | `anexoService` injetável, **zero spinner**, conteúdo e erro validados | ✅ Validado (widget) |
| `UI-SHARED-006.01` | `TaskSelectionDialog` | `r3_selector_task_*`, `r3c_selector_task_radio_escuro_1440.png` | `Radio<Task>`, contador, botão habilitado e retorno `Task` via `showDialog<Task>` | ✅ Validado (widget) |
| `UI-SHARED-006.02` | `NotaSAPSelectionDialog` | `r3_selector_nota_*`, `r3c_selector_nota_misto_escuro_1440.png` | Estado misto (2 marcados / 2 desmarcados), `Cancelar` + `Adicionar (2)` | ✅ Validado (widget) |
| `UI-SHARED-006.03` | `OrdemSelectionDialog` | `r3_selector_ordem_*`, `r3c_selector_ordem_misto_escuro_1440.png` | Estado misto (2 marcados / 2 desmarcados), `Cancelar` + `Adicionar (2)` | ✅ Validado (widget) |
| `UI-SHARED-006.04` | `SISelectionDialog` | `r3_selector_si_*`, `r3c_selector_si_misto_escuro_1440.png` | Estado misto (2 marcados / 2 desmarcados), `Cancelar` + `Adicionar (2)` em `blue600` | ✅ Validado (widget) |
| `UI-SHARED-006.05` | `ATSelectionDialog` | `r3_selector_at_*`, `r3c_selector_at_misto_escuro_1440.png` | Estado misto (2 marcados / 2 desmarcados), `Cancelar` + `Adicionar (2)` | ✅ Validado (widget) |
| `UI-SHARED-006.06` | `TagSelectorDialog` | `r3_selector_tag_*`, `r3c_selector_tag_{geral,nota,ordem}_escuro_1440.png` | Captura individual das 3 abas (`GERAL`, `NOTA`, `ORDEM`) | ✅ Validado (widget) |

## 4. Comandos e resultados
- `flutter analyze --no-pub lib/widgets/{task_form_dialog,task_view_dialog,si_selection_dialog,nota_sap_selection_dialog,ordem_selection_dialog,at_selection_dialog,task_selection_dialog}.dart` → **0 erros**.
- `run_flutter_test_safe.sh test/widgets/task_view_dialog_test.dart test/widgets/task_form_dialog_test.dart test/widgets/frente2_r3_renders_test.dart test/widgets/frente2_r3_closure_test.dart` → **`25 / 25` aprovados**.
- `build_r3_gallery.py` + `unzip -t` + `grep` → **`61` capturas (`56` únicas por SHA-256)**, **`10.14 MB` HTML**, **`10.43 MB` ZIP (CRC OK)**, **`0` URLs externas**, teclado ativo (`Enter`/`Espaço`/`Esc`/`←`/`→`).
- Pares SHA-256 idênticos (esperados): `r3_form_edit_basicas` = `r3_width_c_1000`, `r3_form_edit_sap_{notas,ordens}` = `r3c_*`, `r3_selector_tag_escuro` = `r3c_selector_tag_geral`, `r3_task_view_axia` = `r3c_task_view_axia`.

## 5. Pendências e lacunas transparentes
- **Aba condicional `PEX/APR`** e captura ao vivo do **`TaskFormDialog`** no Chrome DEV permanecem pendentes de sessão autenticada com perfil **Coordenador/Gerente/Root** autorizado (nenhuma permissão ou login foi simulado).
- **Frente 3A:** aguardando autorização específica após o aceite da Frente 2.
