# 17 — Plano Detalhado de Execução: Frente 2 (`TaskViewDialog` e `TaskFormDialog`)

**Status:** **Concluída com ressalva de validação visual ao vivo no Chrome DEV (CDP `127.0.0.1:9222` offline durante 2D).**  
**Worktree / Branch:** `task2026_exp_atividades` (`exp/atividades-visual-evolution`).  
**Checkpoints:**
- `13409aa` — Subetapa 2A (`TaskViewDialog`, `AnexosSection`, `TaskSapNotesSection` + `test/widgets/task_view_dialog_test.dart`)
- `b6a091a` — Subetapa 2B.1 (`TaskFormDialog`: shell externo, header navy, `TabBar`, footer e helpers compartilhados)
- `f60d0ba` — Subetapa 2B.2 (`TaskFormDialog`: abas `Básicas`, `Respons.` e `Frota`)
- `c02dc7c` — Subetapa 2B.3 (`TaskFormDialog`: aba `Datas` e seções de períodos com `GANTT-H06` sem alterar cálculos)
- `38544d3` — Subetapa 2C (`TaskFormDialog`: abas `Obs.`, `Anexos`, `PEX/APR`, `Grupo SAP` + validação dos 6 seletores da Frente 1)
- Subetapa 2D — Validação integrada (`165/165` testes passando, `flutter analyze --no-pub` com `0` erros, `build/web_exp` compilado, galeria portátil `galeria_frente_02_portatil.html` + `frente_02_evidencias_png.zip`, Catálogo v2 atualizado para `37/114`).
**Objetivo:** Modernizar visualmente e eliminar quebras de Dark Mode/contraste nos dois modais centrais de operação do TaskFlow (**41 pontos de abertura** no sistema), preservando integralmente todas as abas, validações, cálculos de horas, vínculos SAP/SI/AT/PEX/APR, anexos e sincronização offline-first.

---

## 1. Diagnóstico Real do Código (Baseline `d1d78e0`)

| Arquivo | Linhas | `Colors.white` | `Colors.grey[...]` | Uso TFDS atual | Risco |
|---|---:|---:|---:|---:|---|
| `lib/widgets/task_view_dialog.dart` | 2.599 | 22 | 8 | Parcial (20 refs) | Médio |
| `lib/widgets/anexos_section.dart` | 640 | 6 | 7 | 0 | Baixo |
| `lib/widgets/task/task_sap_notes_section.dart` | — | — | — | Parcial | Baixo |
| `lib/widgets/task_form_dialog.dart` | 8.289 | 43 | 56 | 0 | Alto |

---

## 2. Subetapas da Frente 2 (3 Checkpoints Independentes)

### Subetapa 2A — `TaskViewDialog`, `AnexosSection` e `TaskSapNotesSection`
- **IDs do Catálogo:** `UI-ATIV-008`, `UI-ATIV-008.01`..`04`, `UI-SHARED-003` (`AnexosSection`).
- **Arquivos alvo:**
  - `lib/widgets/task_view_dialog.dart` — migrar cabeçalho para navy corporativo consistente, superfícies/cards internos para `TFColors`, corrigir `22` `Colors.white` e `8` `Colors.grey[...]` (incluindo submodais de detalhes SAP/SI/AT), aplicar divisórias `GANTT-H06` nas listagens internas.
  - `lib/widgets/anexos_section.dart` — migrar cards de anexos, zona de upload/visualização e estados vazios para `TFColors` (beneficiando `TaskViewDialog` e `TaskFormDialog`).
  - `lib/widgets/task/task_sap_notes_section.dart` — harmonizar badges, divisórias e contraste nos 3 temas (Claro, Escuro, AXIA).
- **Esforço / Risco:** `M` / **Médio** (somente leitura / visualização; não altera persistência).
- **Testes:** `test/widgets/task_view_dialog_test.dart` (novo, 3 temas × `1920`/`1440`/`1366` + verificação WCAG + renderização com fonte real Roboto) + regressão completa (**132+ testes**).
- **Evidências:** Captura Antes × Depois de `TaskViewDialog` (Claro, Escuro, AXIA) em Chrome DEV + renderizações de teste com fonte real.

### Subetapa 2B — `TaskFormDialog` (Estrutura, Cabeçalho, Rodapé e Abas Principais)
- **IDs do Catálogo:** `UI-ATIV-007`, `UI-ATIV-007.01`..`04`.
- **Arquivo alvo:** `lib/widgets/task_form_dialog.dart` (primeira metade — sem refatoração destrutiva das regras de negócio).
- **Escopo:**
  - Cabeçalho navy corporativo, barra de abas (`TabBar`) com contraste WCAG nos 3 temas e rodapé de ações padronizado (`Cancelar` / `Salvar`).
  - Abas **Informações Básicas**, **Responsáveis / Equipes**, **Frota** e **Datas / Segmentos Gantt** migradas para `TFColors`, `ADD-02B2` nos inputs/seletores e zero `Colors.white`/`Colors.grey[...]` quebrando Dark Mode.
  - Preservar 100% dos validadores, preenchimento automático de regional/divisão/local, conflitos de executor/frota e fluxo de salvamento SQLite + Supabase.
- **Esforço / Risco:** `G` / **Alto**.
- **Testes:** `test/widgets/task_form_dialog_test.dart` (novo, abertura em modo criação e edição nos 3 temas, navegação entre abas principais, contraste WCAG, zero gravação real em banco).

### Subetapa 2C — `TaskFormDialog` (Abas Avançadas + Validação ao Vivo dos 6 Seletores da 1C)
- **IDs do Catálogo:** `UI-ATIV-007.05`..`08` + validação ao vivo de `UI-SHARED-006.01`..`06`.
- **Arquivo alvo:** `lib/widgets/task_form_dialog.dart` (abas avançadas: **Observações**, **Anexos**, **PEX/APR**, **Grupo SAP — Notas, Ordens, SI e AT**).
- **Integração com a Frente 1:**
  - Validar ao vivo no Chrome DEV os **6 seletores de entidades** (`NotaSAPSelectionDialog`, `OrdemSelectionDialog`, `SISelectionDialog`, `ATSelectionDialog`, `TagSelectorDialog` e `TaskSelectionDialog`) abertos a partir dos seus pontos reais de utilização em `TaskFormDialog` e `Notas/Ordens/SI/AT`, encerrando as ressalvas visuais da subetapa 1C sem retrabalho.
- **Esforço / Risco:** `G` / **Médio–Alto**.
- **Testes:** Extensão de `test/widgets/task_form_dialog_test.dart` (abas avançadas + abertura dos seletores nos 3 temas) + regressão completa (**132+ testes**).

---

## 3. Critérios de Aceitação e Estratégia de Rollback
- **Critérios:** `flutter analyze --no-pub` = 0 erros/warnings; 100% dos testes novos (incluindo contraste WCAG 2.1 e renderizações com fonte real Roboto) + suíte de regressão aprovados via wrapper seguro `sqlite3: source: system`; build `build/web_exp` limpo; capturas reais Antes × Depois no Chrome DEV (com login manual se sessão expirar, sem nunca salvar tela de login como evidência); **zero operações reais de gravação em banco** durante validação de formulários.
- **Rollback:** 3 checkpoints Git independentes (`2A`, `2B`, `2C`) na branch `exp/atividades-visual-evolution`, reversíveis individualmente via `git revert <hash>`.
