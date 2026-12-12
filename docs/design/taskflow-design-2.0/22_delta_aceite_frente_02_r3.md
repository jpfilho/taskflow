# TaskFlow Design 2.0 — Delta Final para Aceite da Frente 2 (R3)

**Base:** checkpoint `7a046a0` (branch `exp/atividades-visual-evolution`, worktree `task2026_exp_atividades`).  
**Largura mantida:** `1000 px` (`maxDesktopWidth`).  
**Fora de escopo:** **Frente 3A** não iniciada.

## 1. IDs reconciliados (Catálogo v2 × Galeria × Relatório)
| ID real (`02_catalogo_interfaces.json`) | Interface | Arquivo |
|---|---|---|
| `UI-ATIV-010` | Formulário de Tarefa (Criar / Editar) | `lib/widgets/task_form_dialog.dart` |
| `UI-ATIV-010.01` | `TaskFormDialog` — Modo Cadastro vs Edição vs Subtarefa (7 abas) | `lib/widgets/task_form_dialog.dart` |
| `UI-ATIV-011` | Modal de Detalhamento da Tarefa | `lib/widgets/task_view_dialog.dart` |
| `UI-ATIV-012` | Seção de Anexos da Tarefa | `lib/widgets/anexos_section.dart` |
| `UI-ATIV-013` | Seção de Notas SAP na Tarefa | `lib/widgets/task/task_sap_notes_section.dart` |
| `UI-SHARED-006.01` | `TaskSelectionDialog` | `lib/widgets/task_selection_dialog.dart` |
| `UI-SHARED-006.02` | `NotaSAPSelectionDialog` | `lib/widgets/nota_sap_selection_dialog.dart` |
| `UI-SHARED-006.03` | `OrdemSelectionDialog` | `lib/widgets/ordem_selection_dialog.dart` |
| `UI-SHARED-006.04` | `SISelectionDialog` | `lib/widgets/si_selection_dialog.dart` |
| `UI-SHARED-006.05` | `ATSelectionDialog` | `lib/widgets/at_selection_dialog.dart` |
| `UI-SHARED-006.06` | `TagSelectorDialog` | `lib/widgets/tag_selector_dialog.dart` |

Todas as 11 entradas foram atualizadas em `02_catalogo_interfaces.json` e `03_catalogo_interfaces.csv` com o checkpoint `7a046a0`.

## 2. Delta de evidências e testes (`frente2_r3_delta_test.dart` — 3/3 aprovados)
1. **4 seletores (`NotaSAP`, `Ordem`, `SI`, `AT`) com 2 checkboxes efetivamente marcados:** recapturados após `pumpAndSettle()` (corrigindo a animação de fade do 2º checkbox) com asserção `rowValues.where((v) => v == true).length == 2`.
2. **`TagSelectorDialog` (`UI-SHARED-006.06`):** confirmação de escolha na tabela (`ElevatedButton` da coluna `Selecionar`) e retorno validado `{ref_type: 'NOTA', ref_id: 'n-1', ref_label: '100023456'}`.
3. **`AnexosSection` (`UI-ATIV-012`):** estados vazio/preenchido/erro validados deterministicamente sem spinner via `anexoService` injetável; aba `Anexos` dentro do `TaskFormDialog` capturada em `r3d_form_aba_anexos_escuro_1440.png` (sem backend, exibe estado vazio; distinção visual de erro via `SnackBar` vermelho demonstrada em `r3c_anexos_erro_escuro_1440.png`).
4. **`SAP` com vínculos preenchidos (`UI-ATIV-010`):** em modo **Edição** (`task != null`), `_TaskFormDialogState._loadNotasSAP()` ignora `notasSAPIniciais` e consulta diretamente `NotaSAPService`; sem injeção de serviço nem backend autenticado, a captura `r3d_form_sap_notas_preenchido_escuro_1440.png` permaneceu com 0 notas (registrado como limitação transparente de widget test sem alterar regra de negócio).
5. **Capturas antigas em carregamento (R2):** **excluídas da matriz de aceite** desta galeria; permanecem apenas como histórico na pasta `live_audit/frente2/`.

## 3. Acessibilidade da galeria portátil
- Todos os filtros possuem **`<label for="...">` visível** e **`aria-label`**.
- Ampliação por teclado (`Enter`/`Espaço` abre, `Esc` fecha, `←`/`→` navega) move o foco para o botão **`Fechar (Esc)`** ao abrir, mantém foco dentro do modal (`Tab`) e restaura o foco ao card de origem ao fechar.
- Pacote validado: **`63` capturas (`56` únicas por SHA-256)**, **`10.33 MB` HTML**, **`10.61 MB` ZIP (CRC OK)**, **`0` URLs externas**.

## 4. Separação explícita de escala, zoom real e perfil Root
| Dimensão | Situação atual |
|---|---|
| **Escala de texto (widget test)** | Validado em `1366×768` com `TextScaler.linear(1.25)` (`Claro` e `Escuro`), sem overflow, `Apoios Operacionais (opcional)` alcançado via rolagem. |
| **Zoom real no Chrome DEV** | Servidor ativo em `http://localhost:8780` (`build/web_exp` do checkpoint `7a046a0`, `Cache-Control: no-store`) para verificação visual manual do zoom 125% do navegador. |
| **Perfil Root (`PEX/APR`)** | **Lacuna registrada:** não há sessão Root/Coordenador autenticada nesta execução automatizada; nenhuma permissão ou login foi simulado. |


## 5. Encerramento da rodada de capturas e pendências de aceite integral
- **Classificações corrigidas na galeria:**
  - `r3_form_edit_anexos_*.png` e `r3d_form_aba_anexos_escuro_1440.png` → **`AnexosSection — Histórico/Vazio (UI-ATIV-012)`** (sem backend; não usadas como evidência de preenchido).
  - `r3d_form_sap_notas_preenchido_escuro_1440.png` → **`TaskFormDialog — SAP Vazio (UI-ATIV-010)`** (0 notas vinculadas em teste sem backend).
- **Sessão Chrome DEV:** CDP (`127.0.0.1:9222/json/list`) indisponível nesta execução. Servidor local **`http://localhost:8780`** segue ativo (`build/web_exp`, `no-store`) para verificação manual.
- **Rodada de capturas encerrada** com as seguintes **pendências formais de aceite integral** (também gravadas em `pendencias_aceite` no `02_catalogo_interfaces.json`, junto com `evidencias_r3` nas 11 entradas):
  1. Edição ao vivo no Chrome DEV com tarefa contendo **anexos reais e vínculos SAP preenchidos**.
  2. Verificação visual do **zoom real 125%** no Chrome DEV.
  3. Validação da aba condicional **`PEX/APR`** com sessão **Root** autorizada.
- **Frente 3A:** segue fora desta autorização até aceite e liberação específica.


## 6. Registro oficial de validação Chrome DEV (checkpoint `94a05c5`)
- **Status da Frente 2:** **Consolidada com ressalvas**.
- **Largura máxima padrão do formulário:** **`1000 px`** (`maxDesktopWidth`).
- **Build em execução:** `build/web_exp` (checkpoint `7a046a0`, código idêntico ao `94a05c5`), servido em `http://localhost:8780` (`HTTP 200`, `Cache-Control: no-store`).
- **Chrome CDP (`127.0.0.1:9222/json/list`):** indisponível nesta execução — nenhum dado foi gravado e nenhum código/permissão/integração foi alterado.

| Cenário | Checkpoint | Perfil | Tema | Resolução / Zoom | Evidência | Situação |
|---|---|---|---|---|---|---|
| Edição de tarefa com **anexos reais** e **vínculos SAP preenchidos** | `94a05c5` | Coordenador / Gerente | Claro / Escuro / AXIA | `1440×900` / `100%` | Pendente | **Bloqueado** — sem sessão Chrome DEV autorizada via CDP |
| Rolagem até **`Apoios Operacionais`**, leitura das abas e rodapé | `94a05c5` | Coordenador / Gerente | Claro / Escuro | `1366×768` / **zoom de página `125%`** | Pendente | **Bloqueado** — sem sessão Chrome DEV autorizada via CDP |
| Aba condicional **`PEX/APR`** | `94a05c5` | **Root** | Claro / Escuro | `1440×900` / `100%` | Pendente | **Bloqueado** — sem sessão Root autorizada |

**Encerramento:** rodada encerrada aguardando aceite da Frente 2. **Frente 3A exige autorização separada.**


## 7. Aceite formal da Frente 2 R3
- **Decisão:** **Frente 2 R3 ACEITA — consolidada com ressalvas**.
- **Data do aceite:** `2026-12-12`.
- **Referência das evidências:** checkpoint `94a05c5` (`exp/atividades-visual-evolution`, worktree `task2026_exp_atividades`).
- **Largura máxima padrão do `TaskFormDialog`:** **`1000 px`** (`maxDesktopWidth`).
- **Pendências preservadas para validação ao vivo (quando houver sessão DEV autorizada):**
  1. Edição com **anexos reais** e **vínculos SAP preenchidos**.
  2. **Zoom de página de 125%** em `1366×768` no Chrome DEV (rolagem até `Apoios Operacionais`, leitura das abas e rodapé).
  3. Aba condicional **`PEX/APR`** com sessão DEV **Root** autorizada.
- **Próximo passo:** rodada encerrada. **A Frente 3A continua aguardando autorização específica.**
