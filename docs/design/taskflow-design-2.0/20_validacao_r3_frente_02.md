# TaskFlow Design 2.0 — Validação R3 da Frente 2 (Controle de Qualidade Visual)

**Branch:** `exp/atividades-visual-evolution`  
**Worktree:** `task2026_exp_atividades`  
**Status:** Pronto para aprovação visual (sem consolidação definitiva da largura nem início da Frente 3).

## 1. Checkpoints desta rodada
- `79b02e7` — **R3-1:** Correção de contraste dos botões **`Fechar`** (`TaskViewDialog`) e **`Cancelar`** (`TaskSelectionDialog`).
- `d41c068` — **R3-2:** Refinamentos em `TaskFormDialog` (`maxDesktopWidth` opcional com padrão `1000px`, correção de sobreposição em `Status *`, `Segmento *` + `Tipo *` lado a lado em desktop largo, padding vertical compacto em `height < 820`, aba `SAP ▾` sem truncamento, herança de `fontFamily` do tema nos helpers/dropdowns, `_buildPeriodoCard` horizontal no desktop) e padronização de **`Cancelar`** nos outros 5 seletores.
- **R3-3 (este commit):** Correção de `fontFamily` em `OutlinedButton.styleFrom(textStyle: ...)` dos 5 seletores (detectado na inspeção visual dos PNGs!), substituição do glifo `→` por `-` em `TaskViewDialog` (eliminando `▯` no Roboto local), suíte confiável `frente2_r3_renders_test.dart`, galeria portátil HTML (Base64 offline) e ZIP CRC-validado.

## 2. Causas raiz corrigidas
| # | Problema R2 | Causa raiz | Correção aplicada |
|---|---|---|---|
| 1–2 | Tema claro/AXIA vazando em capturas Escuro | `MaterialApp` reaproveitado sem `ValueKey` única no loop de testes | `_mountIsolated` desmonta com `SizedBox.shrink()`, usa `ValueKey` única e exige `expect(Theme.of(ctx).brightness, expectedBrightness)` antes de salvar cada PNG |
| 3–4 | `Respons.` e `Grupo SAP` capturando aba errada | `SAP` fica dentro de `PopupMenuButton`; `tap('SAP')` apenas abria o menu | `_selectSapSubTab` abre o menu, toca em `'Notas SAP'` / `'Ordens'` e valida o título esperado antes da captura |
| 5 | `Status *` sobrepondo placeholder | `Padding` duplicado no `dropdownBuilder` + `hintText` duplicado | Removido `Padding`/`hintText` duplicado e adicionado `floatingLabelBehavior: FloatingLabelBehavior.always` |
| 6 | Aba `SAP` truncada (`S... ▼`) | `TabAlignment.fill` em `700px` com `Flexible` apertado | `isScrollable: isMobile \|\| dialogWidth < 820`, `labelPadding: horizontal 10`, e `Text('SAP', softWrap: false)` |
| 7 | Blocos sólidos Ahem em `Datas` e em `Cancelar` dos seletores | `TextStyle` literal sem `fontFamily` em `DropdownButtonFormField` e em `OutlinedButton.styleFrom(textStyle: ...)` | Herança explícita de `Theme.of(context).textTheme.bodyMedium` / `labelLarge` |
| 8 | Glifo `▯` nas datas de `TaskViewDialog` | `Roboto-Regular.ttf` local sem glifo `→` (`\u2192`) | Substituído por `-` nas linhas 834 e 1187 de `task_view_dialog.dart` |

## 3. Experimento controlado de largura (`TaskFormDialog`)
| Variante | Largura | `1366×768` | `1440×900` | Observação |
|---|---|---|---|---|
| `FORM-R3-A` | `700px` | `r3_width_a_700_escuro_1366.png` | `r3_width_a_700_escuro_1440.png` | Aba `SAP` não trunca mais (`isScrollable`), porém placeholder `"Digite para buscar regional..."` quebra em 2 linhas e exige rolagem |
| `FORM-R3-B` | `900px` | `r3_width_b_900_escuro_1366.png` | `r3_width_b_900_escuro_1440.png` | Bom equilíbrio em notebooks |
| `FORM-R3-C` | `1000px` (padrão atual) | `r3_width_c_1000_escuro_1366.png` | `r3_width_c_1000_escuro_1440.png` | Recomendado: toda a aba `Básicas` (incluindo `Locais *`, `Tarefa` e `Apoios Operacionais`) visível sem rolagem em `1440×900`, placeholders em 1 linha |
| `FORM-R3-D` | `1100px` | `r3_width_d_1100_escuro_1366.png` | `r3_width_d_1100_escuro_1440.png` | Mais espaço horizontal, porém próximo do limite visual em `1366×768` |

## 4. Evidências e validação
- **Galeria portátil:** `docs/design/taskflow-design-2.0/live_audit/frente2_r3/galeria_frente_02_r3_portatil.html` (**7.32 MB**, **0 URLs externas**, **42 capturas / 41 imagens únicas**, sendo `r3_form_edit_basicas_escuro_1440.png` idêntica a `r3_width_c_1000_escuro_1440.png` por usar a largura padrão de `1000px`).
- **Pacote ZIP:** `docs/design/taskflow-design-2.0/live_audit/frente2_r3/frente_02_r3_evidencias_png.zip` (**7.58 MB**, CRC válido via `unzip -t`).
- **Testes automatizados:** `21 / 21` testes da Frente 2 (`task_view_dialog_test.dart`, `task_form_dialog_test.dart`, `frente2_r3_renders_test.dart`) aprovados via `run_flutter_test_safe.sh`.
- **Inspeção visual direta (PNG):** verificados `TaskViewDialog` (Escuro), `TaskFormDialog` Criação (`Básicas` Claro, Escuro, AXIA), Edição (`Datas` e `SAP -> Notas SAP` Escuro), `FORM-R3-A` (`700px` `1366×768`) e `FORM-R3-D` (`1100px` `1440×900`), e seletores `Task`, `NotaSAP` e `SI` (Escuro).

## 5. Limitações transparentes
- Capturas `R3` foram geradas em suíte de widget tests com fontes reais (`Roboto`), **não** em sessão Chrome DEV autenticada, pois as contas disponíveis na sessão anterior (`Pereira` e `taskflow_user_teste`) não tinham permissão de Coordenador/Gerente para abrir o `TaskFormDialog` ao vivo.
- A aba condicional **`PEX/APR`** (visível apenas para usuário root) permanece dependente de perfil autorizado para captura dedicada.
- As alterações permanecem isoladas na branch `exp/atividades-visual-evolution` (sem merge em `main`, sem deploy em produção).
