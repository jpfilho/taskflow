# 01 — Inventário Completo do Frontend do TaskFlow

**Branch de referência:** `exp/atividades-visual-evolution` (`HEAD bacdd94`)  
**Data do Censo:** 2026-12-10  
**Natureza:** Investigação 100% somente leitura (zero alteração em widgets, regras, banco ou produção).

---

## 1. Dimensão Real do Frontend (Comprovada no Código-Fonte)

| Métrica | Valor Comprovado | Denominador / Critério |
|---|---:|---|
| Total de arquivos `.dart` em `lib/` | **614** | Todos os diretórios de `lib/` |
| Arquivos de UI (total) | **366** | `309` de produto + `57` do TFDS (`design_system/`) |
| Classes Widget (`Stateful`/`Stateless`) | **378** | Extraídas via AST/regex sobre `lib/` |
| Linhas de código de UI | **233,812** | Soma das linhas dos `366` arquivos de UI |
| Adoção atual do TFDS (produto) | **135/309 (43.7%)** | Arquivos fora de `design_system/` que consomem tokens/componentes TFDS |
| Arquivos com cores light hardcoded | **155/309 (50.2%)** | Contêm `Colors.white`, `Colors.grey[...]`, `Colors.black87`, etc. |
| Arquivos com diálogos/modais/sheets | **154** | `showDialog`, `AlertDialog`, `Dialog`, `showModalBottomSheet`, `showMenu` |
| Arquivos com formulários | **46** | `Form(` ou `*_form_*` (24 usam `TFFormDialog`) |
| Arquivos Mobile V2 (`lib/mobile/`) | **58** | Desativados via `enableMobileShellV2 = false` |
| Evidências visuais já capturadas (`live_audit/`) | **358 PNGs** | Capturas reais em Chrome DEV (protocolo anti-cache) |
| **Entradas únicas no Catálogo Central** | **79** | Distribuídas em **25 módulos/grupos**, sem dupla contagem de componentes compartilhados |

---

## 2. Inventário Hierárquico por Módulo

### Shell & Autenticação (6 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-AUTH-001` | Tela de Login | Tela Principal | `lib/widgets/login_screen.dart` | Público (_azureLoginEnabled=true) | Auditada apenas por código | 3 | **P3** |
| `UI-AUTH-002` | Shell Principal (Sidebar + HeaderBar + Drawer) | Tela Principal | `lib/main.dart` | Autenticado | Consolidada com ressalvas | 4 | **P2** |
| `UI-AUTH-003` | Atalhos Iniciais Mobile | Tela Principal | `lib/widgets/home_shortcuts_screen.dart` | Autenticado | Auditada apenas por código | 3 | **P2** |
| `UI-AUTH-004` | Meu Perfil do Usuário | Subtela | `lib/widgets/perfil_usuario_view.dart` | Autenticado | Auditada apenas por código | 2 | **P2** |
| `UI-AUTH-005` | QR Code Instalar no Celular | Modal/Pop-up | `lib/widgets/app_download_qr_dialog.dart` | Autenticado | Auditada apenas por código | 2 | **P3** |
| `UI-AUTH-006` | Modal Exportar Programação (Sidebar) | Modal/Pop-up | `lib/main.dart` | Autenticado | Auditada apenas por código | 3 | **P3** |

### Atividades (15 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-ATIV-001` | Programação — Tabela + Gantt (Split Desktop) | Visualização | `lib/widgets/activity_gantt_view.dart` | Todos (edição: canEditTasks) | Consolidada e validada visualmente | 5 | **P4** |
| `UI-ATIV-002` | Tabela de Atividades (Mobile / Fallback) | Visualização | `lib/widgets/task_table.dart` | Todos | Parcialmente modernizada | 3 | **P1** |
| `UI-ATIV-003` | Gantt Isolado (Mobile / Fallback) | Visualização | `lib/widgets/gantt_chart.dart` | Todos | Não avaliada | 2 | **P1** |
| `UI-ATIV-004` | Calendário de Manutenção | Visualização | `lib/widgets/maintenance_calendar_view.dart` | Todos | Não avaliada | 1 | **P1** |
| `UI-ATIV-005` | Feed / Cards de Atividades | Visualização | `lib/widgets/task_cards_view.dart` | Todos | Não avaliada | 1 | **P1** |
| `UI-ATIV-006` | Planner / Kanban de Atividades | Visualização | `lib/widgets/planner_view.dart` | Todos | Não avaliada | 2 | **P2** |
| `UI-ATIV-007` | Dashboard de Atividades | Visualização | `lib/widgets/dashboard.dart` | Todos | Auditada apenas por código | 3 | **P2** |
| `UI-ATIV-008` | Relatório de Impressão (PDF / Excel) | Visualização | `lib/widgets/activity_report_view.dart` | Todos | Não avaliada | 2 | **P3** |
| `UI-ATIV-009` | Calendário Horário (Hourly) | Visualização | `lib/widgets/hourly_calendar_view.dart` | Todos | Não avaliada | 2 | **P3** |
| `UI-ATIV-010` | Formulário de Tarefa (Criar / Editar) | Formulário | `lib/widgets/task_form_dialog.dart` | canEditTasks | Não avaliada | 1 | **P0** |
| `UI-ATIV-011` | Modal de Detalhamento da Tarefa | Modal/Pop-up | `lib/widgets/task_view_dialog.dart` | Todos | Auditada apenas por código | 3 | **P1** |
| `UI-ATIV-012` | Seção de Anexos da Tarefa | Componente Embutido | `lib/widgets/anexos_section.dart` | Todos | Não avaliada | 2 | **P2** |
| `UI-ATIV-013` | Seção de Notas SAP na Tarefa | Componente Embutido | `lib/widgets/task/task_sap_notes_section.dart` | Todos | Não avaliada | 2 | **P2** |
| `UI-ATIV-014` | Modais de Aceite de Conflito | Modal/Pop-up | `lib/widgets/conflict_acceptance_dialog.dart` | Todos | Não avaliada | 2 | **P2** |
| `UI-ATIV-015` | Regras de Ordenação e Seletor de Colunas | Modal/Pop-up | `lib/widgets/common/task_table_column_picker_dialog.dart` | Todos | Auditada apenas por código | 4 | **P3** |

### Equipes (3 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-EQUIPE-001` | Programação de Equipes (Tabela + Gantt) | Tela Principal | `lib/widgets/team_schedule_view.dart` | Todos | Consolidada com ressalvas | 4 | **P3** |
| `UI-EQUIPE-002` | Cadastro de Equipes (Lista + Form) | Formulário | `lib/widgets/equipe_list_view.dart` | canEditTasks | Auditada apenas por código | 4 | **P3** |
| `UI-EQUIPE-003` | Cadastro de Executores e Funções (Listas + Forms) | Formulário | `lib/widgets/executor_list_view.dart` | canEditTasks | Auditada apenas por código | 4 | **P4** |

### Frota (2 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-FROTA-001` | Programação de Frota (Tabela + Gantt) | Tela Principal | `lib/widgets/fleet_schedule_view.dart` | Todos | Consolidada com ressalvas | 4 | **P3** |
| `UI-FROTA-002` | Cadastro de Frota (Lista + Form) | Formulário | `lib/widgets/frota_list_view.dart` | canEditTasks | Auditada apenas por código | 4 | **P4** |

### Gestão de Horas (4 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-HORAS-001` | Metas e Painel Gerencial de Horas | Visualização | `lib/widgets/horas_metas_view.dart` | Todos | Consolidada e validada visualmente | 5 | **P3** |
| `UI-HORAS-002` | Tabela de Horas SAP (IW47) | Visualização | `lib/widgets/horas_sap_view.dart` | Todos | Consolidada com ressalvas | 4 | **P3** |
| `UI-HORAS-003` | Confirmação de Ordens (IW41 — Confirmações e SAP) | Tela Principal | `lib/widgets/confirmacao_ordens_view.dart` | Todos | Consolidada e validada visualmente | 5 | **P4** |
| `UI-HORAS-004` | Formulário de Confirmação IW41 | Formulário | `lib/widgets/confirmacao_form_dialog.dart` | Todos | Auditada apenas por código | 3 | **P2** |

### Notas SAP (7 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-SAP-001` | Notas SAP — Tabela e Cards | Visualização | `lib/widgets/notas_sap_view.dart` | Todos | Consolidada e validada visualmente | 5 | **P4** |
| `UI-SAP-002` | Planejamento Macro & Carteira / Backlog | Visualização | `lib/widgets/planejamento_macro/planejamento_macro_view.dart` | Todos | Auditada apenas por código | 2 | **P1** |
| `UI-SAP-003` | Painel de Capacidade & Balanceamento (What-If) | Visualização | `lib/widgets/planejamento_macro/capacidade_balanceamento_panel.dart` | Todos | Auditada apenas por código | 2 | **P1** |
| `UI-SAP-004` | Calendário de Notas SAP | Visualização | `lib/widgets/notas_sap_calendar_view.dart` | Todos | Não avaliada | 2 | **P2** |
| `UI-SAP-005` | Dashboard de Notas SAP (+ Seção Análise Técnica) | Visualização | `lib/widgets/notas_sap_dashboard_view.dart` | Todos | Auditada apenas por código | 3 | **P2** |
| `UI-SAP-006` | Workspace de Análise Técnica de Notas (7 abas + 23 subcomponentes) | Subtela | `lib/widgets/nota_analise_workspace.dart` | Todos | Auditada apenas por código | 2 | **P1** |
| `UI-SAP-007` | Modal de Previsão (Individual e Lote) | Modal/Pop-up | `lib/widgets/previsao_dialog.dart` | Todos | Não avaliada | 2 | **P2** |

### Ordens SAP (4 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-SAP-008` | Ordens SAP — Tabela e Cards | Visualização | `lib/widgets/ordem_view.dart` | Todos | Consolidada e validada visualmente | 5 | **P4** |
| `UI-SAP-009` | Ordens SAP — Visão Mês a Mês | Visualização | `lib/widgets/ordem_visao_mensal_view.dart` | Todos | Não avaliada | 2 | **P2** |
| `UI-SAP-010` | Ordens SAP — Calendário | Visualização | `lib/widgets/ordem_calendar_view.dart` | Todos | Não avaliada | 2 | **P2** |
| `UI-SAP-011` | Ordens SAP — Dashboard | Visualização | `lib/widgets/ordem_dashboard_view.dart` | Todos | Auditada apenas por código | 3 | **P2** |

### Solicitações de Intervenção (SI) (2 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-SI-001` | SI — Tabela, Cards e Modal de Detalhes | Tela Principal | `lib/widgets/si_view.dart` | Todos | Consolidada e validada visualmente | 5 | **P4** |
| `UI-SI-002` | SI — Calendário e Dashboard | Visualização | `lib/widgets/si_calendar_view.dart` | Todos | Consolidada e validada visualmente | 5 | **P4** |

### Autorizações de Trabalho (AT) (2 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-AT-001` | AT — Tabela, Cards (4 zonas / 3 grupos) e Modal (2 colunas) | Tela Principal | `lib/widgets/at_view.dart` | Todos | Consolidada e validada visualmente | 5 | **P4** |
| `UI-AT-002` | AT — Calendário e Dashboard | Visualização | `lib/widgets/ats_calendar_view.dart` | Todos | Consolidada e validada visualmente | 5 | **P4** |

### Apoios Operacionais (3 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-APOIO-001` | Central de Apoios Operacionais (5 abas + Painel Detalhe) | Tela Principal | `lib/features/apoios_operacionais/presentation/views/central_apoios_view.dart` | Todos | Auditada apenas por código | 4 | **P2** |
| `UI-APOIO-002` | Dashboard Gerencial de Apoios & Gantt Integrado | Visualização | `lib/features/apoios_operacionais/presentation/widgets/gantt_integrado_apoios_widget.dart` | Todos | Auditada apenas por código | 4 | **P2** |
| `UI-APOIO-003` | Modais de Apoio (Solicitar, Vincular, Mensagens, Reauth) e Cadastro Tipos | Formulário | `lib/features/apoios_operacionais/presentation/widgets/task_apoio_solicitar_dialog.dart` | Todos (cadastro: canEditTasks) | Auditada apenas por código | 4 | **P3** |

### Comunicação & Chat (2 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-CHAT-001` | Chat Bidirecional (Comunidades, Grupos e Mensagens) | Tela Principal | `lib/widgets/chat_screen.dart` | Todos | Não avaliada | 1 | **P1** |
| `UI-CHAT-002` | Chat Feedback (Formulário e Seletor Notas/Ordens) | Formulário | `lib/features/chat_feedback/presentation/widgets/chat_feedback_item_picker.dart` | Todos | Não avaliada | 2 | **P2** |

### Notificações & Alertas (2 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-NOTIF-001` | Painel e Preferências de Notificações | Modal/Pop-up | `lib/features/notificacoes/presentation/widgets/notificacoes_panel_dialog.dart` | Todos | Auditada apenas por código | 4 | **P4** |
| `UI-NOTIF-002` | Painel de Alertas/Warnings de Tarefas (W1–W5) | Modal/Pop-up | `lib/features/warnings/presentation/widgets/warnings_detail_panel.dart` | Todos | Auditada apenas por código | 3 | **P2** |

### Documentos (1 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-DOC-001` | Gestão de Documentos (Feature Nova — Lista, Detalhe, Upload, Status) | Tela Principal | `lib/features/documents/presentation/pages/documents_page.dart` | isRoot (sem guarda no switch) | Auditada apenas por código | 4 | **P3** |

### Álbuns de Mídia (1 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-ALBUM-001` | Galeria, Detalhe, Upload e Editor de Anotações de Álbuns | Tela Principal | `lib/features/media_albums/presentation/pages/gallery_page.dart` | Todos | Auditada apenas por código | 3 | **P2** |

### Supressão de Vegetação & Mapas (2 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-MAPA-001` | Supressão de Vegetação (Tabela de Vãos + Modais) | Tela Principal | `lib/widgets/supressao_vegetacao_view.dart` | showGtdAndSupressao (isRoot ou email específico) | Não avaliada | 1 | **P2** |
| `UI-MAPA-002` | Linhas de Transmissão & Visualizador KMZ/KML | Tela Principal | `lib/widgets/linhas_transmissao_view.dart` | isRoot (LT) / canEditTasks (KMZ/Estruturas) | Não avaliada | 2 | **P3** |

### GTD (1 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-GTD-001` | Sistema GTD (8 Abas + 43 Modais) | Tela Principal | `lib/modules/gtd/presentation/screens/gtd_home_page.dart` | showGtd (isRoot ou email específico) | Não avaliada | 2 | **P3** |

### Melhorias e Bugs (1 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-MBUG-001` | Gestão de Melhorias, Bugs e Roadmap (2 Abas + Versões) | Tela Principal | `lib/modules/melhorias_bugs/presentation/screens/melhorias_bugs_home_screen.dart` | Todos | Auditada apenas por código | 4 | **P4** |

### Demandas (Oculto) (1 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-DEM-001` | Gestão de Demandas (Lista, Detalhe, Formulário) | Tela Principal | `lib/features/demandas/presentation/screens/demandas_screen.dart` | Oculto (forRootOnly) | Oculta ou desativada | 4 | **P4** |

### Projetos (Oculto) (1 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-PROJ-001` | Projetos & Cronograma WBS/Gantt (4 Abas + 4 Forms) | Tela Principal | `lib/features/projetos/presentation/screens/projetos_home_screen.dart` | Oculto | Oculta ou desativada | 4 | **P4** |

### Assistentes IA (Oculto) (1 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-IA-001` | Assistentes IA (Lista, Editor de Prompts, Teste, Histórico) | Tela Principal | `lib/features/ai_assistants/presentation/screens/ai_assistants_list_screen.dart` | Oculto | Oculta ou desativada | 1 | **P3** |

### Configurações & Cadastros (3 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-CONF-001` | Hub de Configurações (Tema, Densidade, Cores e 20 Cadastros) | Tela Principal | `lib/widgets/configuracao_view.dart` | canEditTasks (Header) | Auditada apenas por código | 1 | **P1** |
| `UI-CONF-002` | Cadastros Corporativos TFDS (Regionais, Divisões, Locais, Empresas, Segmentos, Centros Trab., Feriados, Status, Tipos Ativ., Regras Prazo, Status Álbuns) | Formulário | `lib/widgets/regional_list_view.dart` | canEditTasks | Auditada apenas por código | 4 | **P3** |
| `UI-CONF-003` | Clusterização de Ativos | Subtela | `lib/widgets/cluster_ativos_view.dart` | canEditTasks | Não avaliada | 2 | **P3** |

### Mobile V2 (Desativado) (1 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-MOB-001` | Mobile Shell V2 (Hoje, Atividades, Feed, Mais, Ações de Campo, Agenda, Detalhe Tarefa) | Tela Principal | `lib/mobile/shell/mobile_shell.dart` | Feature flag desativada | Oculta ou desativada | Sem nota | **P2** |

### Componentes Compartilhados (8 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-SHARED-001` | SapTableStyle (Estilo Unificado SAP/Horas/SI/AT) | Componente Compartilhado | `lib/widgets/common/sap_table_style.dart` | Compartilhado | Consolidada e validada visualmente | 5 | **P4** |
| `UI-SHARED-002` | ActivityTableStyle & ActivitySplitLayout | Componente Compartilhado | `lib/widgets/common/activity_table_style.dart` | Compartilhado | Consolidada e validada visualmente | 5 | **P4** |
| `UI-SHARED-003` | FilterBar (Barra de Filtros Atividades/Equipes/Frota) | Filtro/Seletor | `lib/widgets/filter_bar.dart` | Compartilhado | Consolidada com ressalvas | 4 | **P1** |
| `UI-SHARED-004` | SyncStatusWidget (Indicador Offline/Sync) | Estado de Interface | `lib/widgets/sync_status_widget.dart` | Compartilhado | Auditada apenas por código | 2 | **P2** |
| `UI-SHARED-005` | MultiSelectFilterDialog (Seletor Multi-Filtro Global) | Filtro/Seletor | `lib/widgets/multi_select_filter_dialog.dart` | Compartilhado | Não avaliada | 1 | **P0** |
| `UI-SHARED-006` | Seletores de Entidades SAP/Operação (Tarefa, Nota, Ordem, SI, AT, Tag) | Filtro/Seletor | `lib/widgets/nota_sap_selection_dialog.dart` | Compartilhado | Não avaliada | 1 | **P1** |
| `UI-SHARED-007` | Tooltips Customizados (TaskFlowTooltip / CalendarMarkerTooltip) | Componente Compartilhado | `lib/widgets/common/taskflow_tooltip.dart` | Compartilhado | Não avaliada | 2 | **P2** |
| `UI-SHARED-008` | ResizablePanel | Componente Compartilhado | `lib/widgets/resizable_panel.dart` | Compartilhado | Auditada apenas por código | 3 | **P3** |

### Design System (TFDS) (4 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-TFDS-001` | Foundations, 3 Temas (Light/Dark/AXIA) e Densidades | Design System | `lib/design_system/taskflow_design_system.dart` | Global | Consolidada com ressalvas | 4 | **P1** |
| `UI-TFDS-002` | Galeria Interna do Design System (/debug/design-system) | Design System | `lib/design_system/gallery/design_system_gallery.dart` | kDebugMode | Auditada apenas por código | 4 | **P3** |
| `UI-TFDS-003` | Componentes de Modal, Estados e Navegação (TFModalDialog, TFEmptyState, TFLoading, TFPageHeader) | Design System | `lib/design_system/components/dialogs/tf_modal_dialog.dart` | Global | Consolidada e validada visualmente | 5 | **P4** |
| `UI-TFDS-004` | Componentes de Formulário (TFFormDialog, TFTextField, TFDropdown, TFSwitch, TFMultiSelectFilterField) | Design System | `lib/design_system/components/dialogs/tf_form_dialog.dart` | Global | Consolidada com ressalvas | 4 | **P2** |

### Módulos Root & Legados (2 interfaces catalogadas)

| ID | Interface | Categoria | Arquivo | Permissão / Flag | Situação | Nota | Prioridade |
|---|---|---|---|---|---|---:|---|
| `UI-LEG-001` | Telas Root da Sidebar (Dashboard Geral, Documento Legado, Lista Avançada, Gráficos, Avançar, Alertas, Histórico, Checklist, Custos) | Tela Principal | `lib/widgets/comprehensive_dashboard.dart` | isRoot | Não avaliada | 2 | **P3** |
| `UI-LEG-002` | Telas Órfãs / Sem Rota Ativa (BaseConfigListView, FeriadosView, TeamManagementView, FleetManagementView, GanttChartEnhanced) | Legado | `lib/widgets/base_config_list_view.dart` | Nenhuma (órfãs) | Candidata à descontinuação | Sem nota | **P4** |
