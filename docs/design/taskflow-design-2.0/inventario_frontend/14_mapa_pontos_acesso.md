# 14 — Mapa de Pontos de Acesso e Dependências Transversais

Diferenciação entre **implementação única**, **importadores diretos**, **chamadores ativos** e **ocorrências totais** nos arquivos de produto (fora de `design_system/`).

| Componente Compartilhado | Arquivo | Importadores Diretos | Chamadores Ativos | Ocorrências | Principais Pontos de Abertura / Consumo |
|---|---|---:|---:|---:|---|
| `MultiSelectFilterDialog` | `multi_select_filter_dialog.dart` | 11 | **11** | 14 | `at_view.dart` (1x), `cluster_ativos_view.dart` (1x), `confirmacao_sap_view.dart` (1x), `filter_bar.dart` (2x), `horas_metas_view.dart` (3x) +6 outros |
| `TaskFormDialog` | `task_form_dialog.dart` | 9 | **12** | 20 | `central_apoios_view.dart` (1x), `task_apoio_form_section.dart` (1x), `main.dart` (3x), `at_view.dart` (1x), `cluster_ativos_view.dart` (1x) +7 outros |
| `TaskViewDialog` | `task_view_dialog.dart` | 10 | **11** | 13 | `central_apoios_view.dart` (1x), `task_apoio_detail_panel.dart` (1x), `task_apoio_view_section.dart` (2x), `main.dart` (2x), `at_view.dart` (1x) +6 outros |
| `TaskSelectionDialog` | `task_selection_dialog.dart` | 4 | **4** | 6 | `at_view.dart` (1x), `notas_sap_view.dart` (2x), `ordem_view.dart` (2x), `si_view.dart` (1x) |
| `NotaSapSelectionDialog` | `nota_sap_selection_dialog.dart` | 2 | **0** | 0 | — |
| `OrdemSelectionDialog` | `ordem_selection_dialog.dart` | 1 | **1** | 1 | `task_form_dialog.dart` (1x) |
| `SiSelectionDialog` | `si_selection_dialog.dart` | 2 | **0** | 0 | — |
| `AtSelectionDialog` | `at_selection_dialog.dart` | 1 | **0** | 0 | — |
| `SapTableStyle` | `sap_table_style.dart` | 9 | **9** | 225 | `at_view.dart` (44x), `ats_calendar_view.dart` (5x), `ats_dashboard_view.dart` (2x), `confirmacao_ordens_view.dart` (14x), `horas_metas_view.dart` (35x) +4 outros |
| `ActivityTableStyle` | `activity_table_style.dart` | 5 | **5** | 53 | `activity_gantt_view.dart` (24x), `sap_table_style.dart` (2x), `fleet_schedule_view.dart` (7x), `task_table.dart` (13x), `team_schedule_view.dart` (7x) |
| `ActivitySplitLayout` | `activity_split_layout.dart` | 3 | **3** | 18 | `activity_gantt_view.dart` (6x), `fleet_schedule_view.dart` (6x), `team_schedule_view.dart` (6x) |
| `FilterBar` | `filter_bar.dart` | 2 | **2** | 7 | `gallery_page.dart` (1x), `main.dart` (6x) |
| `GanttChart` | `gantt_chart.dart` | 10 | **7** | 20 | `gantt_integrado_apoios_widget.dart` (2x), `main.dart` (13x), `at_view.dart` (1x), `gantt_chart_enhanced.dart` (1x), `notas_sap_view.dart` (1x) +2 outros |
| `TFFormDialog` | `tf_form_dialog.dart` | 6 | **24** | 25 | `edit_dialog.dart` (1x), `status_album_form_dialog.dart` (1x), `equipe_tab.dart` (1x), `etapa_form_dialog.dart` (1x), `macroetapa_form_dialog.dart` (1x) +19 outros |
| `TFModalDialog` | `tf_modal_dialog.dart` | 6 | **24** | 29 | `demanda_detail_screen.dart` (3x), `demanda_form_screen.dart` (1x), `detail_page.dart` (1x), `gallery_page.dart` (1x), `status_album_list_view.dart` (1x) +19 outros |
| `NotaSAPSelectionDialog` | `nota_sap_selection_dialog.dart` | 2 | **2** | 2 | `nota_workspace_grupos_tab.dart` (1x), `task_form_dialog.dart` (1x) |
| `SISelectionDialog` | `si_selection_dialog.dart` | 2 | **2** | 2 | `pex_form_dialog.dart` (1x), `task_form_dialog.dart` (1x) |
| `ATSelectionDialog` | `at_selection_dialog.dart` | 1 | **1** | 1 | `task_form_dialog.dart` (1x) |