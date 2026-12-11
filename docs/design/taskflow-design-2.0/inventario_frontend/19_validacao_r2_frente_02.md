# 19 — Validação Visual R2, Matriz de Cobertura e Auditoria Crítica da Frente 2

**Baseline anterior:** `d1d78e0` (porta `8781` na worktree temporária `task2026_baseline_d1d78e0`)  
**Versão Frente 2:** `d17c838` + guards `mounted` em `_loadNotasSAP` / `_loadOrdens` / `_loadATs`  
**Galeria Portátil R2:** `docs/design/taskflow-design-2.0/galeria_frente_02_r2_portatil.html` (`44` PNGs em Base64)  
**Pacote ZIP R2:** `docs/design/taskflow-design-2.0/frente_02_r2_evidencias_png.zip`

---

## 1. Matriz de Cobertura Visual (Item 10)

| ID Catálogo | Interface | Aba / Seção | Estado | Tema | Resolução | Evidência Anterior (`d1d78e0`) | Evidência Posterior | Testes Associados | Classificação Real | Pendências |
|---|---|---|---|---|---|---|---|---|---|---|
| `UI-ATIV-011` | `TaskViewDialog` | Modal completo + Chat + Cronograma + Scroll SAP/Apoios/Anexos | Visualização | Claro | `1920×1080`, `1440×900`, `1366×768` | `antes_8781_task_view_*.png` (DEV ao vivo) | `depois_8780_task_view_*.png` (DEV ao vivo) + `r2_task_view_*_1440.png` (Fonte real) | `task_view_dialog_test.dart` (completo nos 3 temas) | **Validada ao vivo (Claro) + Render Fonte Real (Claro/Escuro/AXIA)** | Captura ao vivo de `TaskViewDialog` nos temas Escuro/AXIA e submodais SAP abertos com dados vinculados |
| `UI-ATIV-012` | `AnexosSection` | Upload, estado vazio, lista com `GANTT-H06` | Embutido | Claro, Escuro, AXIA | `1440×900`, `1366×768` | — | `depois_8780_task_view_scroll_1920.png` (ao vivo) + `2d_frente2_componentes_*.png` | `task_view_dialog_test.dart` (WCAG AA + sem overflow) | **Validada ao vivo (estado vazio) + Render Fonte Real** | Captura ao vivo com arquivos anexados |
| `UI-ATIV-013` | `TaskSapNotesSection` | Card colapsado, expandido, análise, materiais, discussão | Embutido | Claro, Escuro, AXIA | `1440×900`, `1366×768` | — | `2d_frente2_componentes_*.png` (Fonte real) | `task_view_dialog_test.dart` + `task_sap_notes_section_test.dart` | **Validada somente por renderização de teste + testes funcionais** | Captura ao vivo em atividade com Nota SAP vinculada |
| `UI-ATIV-010` / `.01` | `TaskFormDialog` | Criação (`Básicas`) | Criação | Claro, Escuro, AXIA | `1440×900` | Bloqueado no DEV (`canEditTasks == false`) | `r2_form_create_basicas_*_1440.png` (Fonte real) | `task_form_dialog_test.dart` (abertura, navegação em todas as abas, cancelamento em `1366×768`) | **Validada somente por renderização de teste + testes integrados** | Captura ao vivo com usuário perfil Coordenador/Gerente |
| `UI-ATIV-010` / `.01` | `TaskFormDialog` | Edição (`Básicas`, `Respons.`, `Frota`, `Datas`, `Obs.`, `Anexos`, `Grupo SAP`) | Edição | Claro, Escuro | `1920×1080`, `1440×900`, `1366×768` | Bloqueado no DEV (`canEditTasks == false`) | `r2_form_edit_*_1440.png` + `r2_form_edit_basicas_escuro_1366/1920.png` (Fonte real) | `task_form_dialog_test.dart` (edição + preservação de estado entre abas + WCAG AA) | **Validada somente por renderização de teste + testes integrados** | Captura ao vivo com usuário perfil Coordenador/Gerente; aba `PEX/APR` (condicional `_isUserRoot`) auditada apenas por código |
| `UI-SHARED-006.01..06` | 6 Seletores (1C) | `Task`, `NotaSAP`, `Ordem`, `SI`, `AT`, `Tag` | Seleção/Filtros | Claro, Escuro | `1440×900` | — | `r2_selector_*_{claro,escuro}_1440.png` (Fonte real) | `entity_selectors_test.dart` (busca, seleção, retorno, WCAG AA) | **Validada somente por renderização de teste + testes funcionais** | Abertura ao vivo a partir de `TaskFormDialog` e telas SAP/SI/AT com perfil editor |

---

## 2. Comparação Antes × Depois (`d1d78e0` × `d17c838` ao vivo)
- **Familiaridade operacional:** 100% preservada em `TaskViewDialog` (layout em 2 colunas + painel lateral `Chat da Atividade`, botões `Editar Tarefa` / `Fechar` na mesma posição).
- **Legibilidade e hierarquia:** Seções inferiores (`Anexos`, `Vínculos SAP`, `Apoios Operacionais`) mantêm divisórias suaves e hierarquia clara; botão `Adicionar arquivo` alinhado ao TFDS (`primary` / `#1D4ED8` no Dark Mode).
- **Preservação de campos e cliques:** Zero remoção de campos, zero aumento de cliques e rolagem equivalente.
- **Limitação registrada:** A comparação ao vivo de `TaskFormDialog` ficou bloqueada porque ambas as sessões autenticadas no DEV (`Pereira` em `8781` e `taskflow_user_teste` em `8780`) estavam sem perfil Coordenador/Gerente (`"Apenas coordenador ou gerente pode criar/editar tarefas"`).

---

## 3. Auditoria Visual Crítica (Item 7)
1. **Média (Layout) — `TaskFormDialog` / Aba `Básicas` (`Status *`):** Quando `selectedItem == null`, o placeholder em 3 linhas (`"Digite para buscar status..."`) colide visualmente com o `labelText: 'Status *'`.
2. **Média (Legibilidade) — `TaskFormDialog` / `TabBar` (`Grupo SAP`):** Na largura fixa de `700px` no desktop com `TabAlignment.fill`, o item `SAP` trunca para **`S... ▼`**.
3. **Baixa (Densidade) — `TaskFormDialog` em `1366×768`:** O padding vertical de `24px` + espaçamento de `16px` entre cards empurra `Locais *` e `Tarefa` para baixo da dobra.
4. **Baixa (Contraste) — `TaskSelectionDialog` no Tema Escuro:** Botões desabilitados no rodapé (`Cancelar` / `Vincular Selecionados`) apresentam contraste baixo quando desabilitados.

---

## 4. Cobertura Efetiva dos Testes (Item 11)
- **Modelos e serialização:** `Task.copyWith` (períodos `DESLOCAMENTO`/`EXECUCAO`, horas previstas/executadas, múltiplos executores, locais, `notaSapIdsParaVincular`), `SI.fromCSVParts`, modelos `NotaSapAnalise`.
- **Componentes isolados e WCAG AA:** `AnexosSection`, `TaskSapNotesSection`, `TFSwitch`, `TFModalDialog`, `MultiSelectFilterDialog`, `EntitySelectorDialogShell` + 6 seletores, `ConfiguracaoView`, `ColorPickerDialog`, `ClusterAtivosView`, `SIView`, `ATView`, `GestaoHoras`.
- **Formulário e Visualização completos (adicionados na R2):**
  - `TaskViewDialog` completo nos 3 temas (`1440×900`, zero overflow).
  - `TaskFormDialog` completo em modo **Criação** (`1366×768`, abertura via botão, navegação por `Básicas`, `Respons.`, `Frota`, `Datas`, `Obs.`, `Anexos`, validação do estado `"Salve a tarefa primeiro"` e fechamento via `Cancelar`).
  - `TaskFormDialog` completo em modo **Edição** (`1920×1080`, `Editar Tarefa`, `Salvar`, preenchimento de `Observações`, troca para `Datas` e retorno para `Obs.` validando preservação de estado).
- **Lacunas conhecidas:** Fluxo de submissão real (`_save`) até SQLite/Supabase e aba `PEX/APR` (`_isUserRoot == true`) não foram executados contra o backend real para respeitar a regra de zero escrita em banco.
