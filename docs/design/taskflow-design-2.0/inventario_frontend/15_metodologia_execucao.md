# 15 — Metodologia Permanente de Execução e Subetapas das 7 Frentes

**Skill coordenadora:** `.agents/skills/taskflow-frontend-evolution/SKILL.md`  
**Worktree & Branch:** `task2026_exp_atividades` (`exp/atividades-visual-evolution`)  
**Fonte única de verdade:** `docs/design/taskflow-design-2.0/inventario_frontend/02_catalogo_interfaces.json`

---

## 1. Sequência Estratégica Definitiva (Aprovada)

| Frente | Escopo | Subetapas Planejadas (Checkpoints Independentes) | Esforço | Risco |
|---:|---|---|---:|---|
| **1** | **Componentes Compartilhados e Configurações** | **1A:** Barrel TFDS + `MultiSelectFilterDialog` + `SyncStatusWidget` + Tooltips · **1B:** `ConfiguracaoView` + `ColorPickerDialog` + Preferências · **1C:** Shell compartilhado para os 6 Seletores (`Task`/`NotaSAP`/`Ordem`/`SI`/`AT`/`Tag`) · **1D:** Ajustes pontuais nos 4 `*FormDialog` de cadastros com cores residuais (`Segmento`, `Status`, `TipoAtividade`, `StatusAlbum`) | M | Baixo–Médio |
| **2** | **`TaskFormDialog` e `TaskViewDialog`** | **2A:** `TaskViewDialog` (Dark Mode + `AnexosSection` + `TaskSapNotesSection` + submodais SAP) · **2B:** `TaskFormDialog` — estrutura de abas, Dark Mode e responsividade (Básicas, Respons., Frota, Datas) · **2C:** `TaskFormDialog` — abas avançadas (Obs., Anexos, PEX/APR, Grupo SAP) | GG | Alto |
| **3** | **Visualizações Secundárias de Atividades e SAP** | **3A:** `MaintenanceCalendarView` + `NotasSAPCalendarView` + `OrdemCalendarView` (padrão Calendário SI/AT) · **3B:** `TaskCardsView` + `PlannerView` + `ActivityReportView` · **3C:** `TaskTable` (Dark Mode) + `GanttChart` (alinhamento `GANTT-H06`) · **3D:** `OrdemVisaoMensalView` + `NotasSAPDashboardView` + `OrdemDashboardView` + `Dashboard` (Atividades) | GG | Médio |
| **4** | **Planejamento Macro, Backlog e Análise Técnica SAP** | **4A:** `PlanejamentoMacroView` + `CapacidadeBalanceamentoPanel` + `PrevisaoDialog` · **4B:** `NotaAnaliseWorkspace` (orquestrador + abas Visão Geral, Materiais, Discussão, Vínculo, Tags) · **4C:** `NotaWorkspaceAnalysisTab` + `NotaSimilaridadePanel` + `NotaWorkspaceAttachmentsTab` (barras/Dark Mode sem tocar no canvas) | GG | Médio–Alto |
| **5** | **Comunicação, Apoios e Módulos Operacionais** | **5A:** `CentralApoiosView` + `GanttIntegradoDialog` + `WarningsDetailPanel` (W1–W5) · **5B:** `ChatView`/`ChatScreen` (tokens/Dark Mode preservando Telegram intacto) + `ChatFeedback` · **5C:** `SupressaoVegetacaoView` (`SapTableStyle`) + `MediaAlbumsGalleryPage` (`TFStatusBadge`) | GG | Médio–Alto |
| **6** | **Mobile e Experiência de Campo** | **6A:** Validação e refinamento do fluxo ativo (`HomeShortcutsScreen` + Footbars + Drawer mobile) · **6B:** Decisão arquitetural e convergência de `lib/mobile/` (58 arquivos, `enableMobileShellV2 = false`) para TFDS *(somente após aprovação específica)* | GG | Alto |
| **7** | **Auditoria Transversal** | **7A:** `HeaderBar` (100% TFDS/Dark) + `PerfilUsuarioView` + `LoginScreen` + `AppDownloadQrDialog` · **7B:** Pendências pontuais de Equipes/Frota/Horas/SI (`_ExecutorDetailsModal`, `_FleetDetailsModal`, `_mostrarDetalhesHora`, `ConfirmacaoFormDialog`) · **7C:** Módulos condicionais (`GTD`, `LT`/`KMZ`), revisão de telas `isRoot`/órfãs *(mediante autorização)* e higiene de arquivos `.bak`/`.xlsx` | M | Baixo |

---

## 2. Protocolo Padrão por Subetapa
1. **Pré-execução:** ler `02_catalogo_interfaces.json`, `14_mapa_pontos_acesso.md` e `06_pendencias_e_inconsistencias.md`; auditar consumidores diretos/indiretos; capturar evidência "Antes" (protocolo anti-cache).
2. **Implementação incremental:** aplicar tokens TFDS e padrões oficiais aprovados sem alterar regras de negócio, banco, APIs ou permissões.
3. **Validação obrigatória:** `flutter analyze --no-pub` (0 erros/warnings) + testes unitários/widget + regressão dos consumidores via wrapper seguro `sqlite3: source: system` (**sem desabilitar TLS**) + `flutter build web --dart-define=ENVIRONMENT=dev -o build/web_exp` + validação visual no Chrome DEV (Claro, Escuro, AXIA; `1920`, `1440`, `1366`).
4. **Encerramento:** atualizar `02_catalogo_interfaces.json`, `03_catalogo_interfaces.csv`, `catalogo_frontend_portatil.html` + `inventario_frontend.zip`, criar checkpoint Git isolado na branch `exp/atividades-visual-evolution` e entregar o **Relatório Padronizado de 13 Itens**.
5. **Rollback:** cada subetapa corresponde a um commit isolado reversível via `git revert <hash>`.
