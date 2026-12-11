# 11 — Inventário Detalhado de Pop-ups, Modais e Bottom Sheets

**Total auditado:** `154` arquivos UI (`61` com classes dedicadas = `128` classes + `93` arquivos chamadores/inline), somando **`415`** pontos de abertura `show*`.

## 1. As 5 Reimplementações Independentes de Modais SAP em Atividades (Oportunidade de Consolidação)

| # | Arquivo | Métodos / Modais Reimplementados | TFDS? | Dark Mode? |
|---:|---|---|---|---|
| 1 | `lib/widgets/activity_gantt_view.dart` | `_mostrarDialogOrdens`, `_mostrarDialogATs`, `_mostrarDialogSIs` | Não (`Dialog` cru) | Não |
| 2 | `lib/widgets/task_table.dart` | `_mostrarNotasSAP`, `_mostrarOrdens`, `_mostrarDialogSiTexto`, `_mostrarDialogFrotas`, `_mostrarDialogOrdens`, `_mostrarDialogATs`, `_mostrarDialogSIs`, `_mostrarDetalhesNotaCompleta` | Não | Não |
| 3 | `lib/widgets/maintenance_calendar_view.dart` | 6 `showDialog` (Dia, Imagens, Notas, Ordens, ATs, SIs) | Não | Não |
| 4 | `lib/widgets/task_cards_view.dart` | 5 `showDialog` (Imagens, Notas, Ordens, ATs, SIs) + `_handleShare` | Não | Não |
| 5 | `lib/widgets/task_view_dialog.dart` | `_mostrarDialogOrdens`, `_mostrarDialogATs`, `_mostrarDialogSIs` + `TaskSapNotesSection` | Parcial | Não |

## 2. Todas as Implementações Dedicadas de Modais/Dialogs/Sheets (61 Arquivos)

| Arquivo | Classes Dedicadas | Linhas | TFDS | TFFormDialog | Cores Light Hardcoded | Chamadas `show*` |
|---|---|---:|---|---|---:|---:|
| `lib/widgets/task_form_dialog.dart` | `TaskFormDialog, _TaskFormDialogState` | 8290 | Não | Não | 104 | 19 |
| `lib/widgets/team_schedule_view.dart` | `_ExecutorTasksModal, _ExecutorTasksModalState, _ExecutorDetailsModal` | 5217 | Sim | Não | 44 | 2 |
| `lib/widgets/nota_workspace/nota_workspace_attachments_tab.dart` | `_DialogGerenciarVinculoAnalise, _DialogGerenciarVinculoAnaliseState` | 3746 | Sim | Não | 18 | 5 |
| `lib/widgets/fleet_schedule_view.dart` | `_FleetDetailsModal, _FleetTasksModal, _FleetTasksModalState` | 3440 | Sim | Não | 35 | 2 |
| `lib/widgets/maintenance_calendar_view.dart` | `_DayTasksModal, _DayTasksModalState` | 3149 | Não | Não | 77 | 6 |
| `lib/widgets/supressao_vegetacao_view.dart` | `_EditarVaoDialog, _EditarVaoDialogState, _VerVaoDialog` | 2717 | Não | Não | 3 | 4 |
| `lib/widgets/task_view_dialog.dart` | `TaskViewDialog, _TaskViewDialogState` | 2600 | Sim | Não | 31 | 6 |
| `lib/widgets/pex_form_dialog.dart` | `PEXFormDialog, _PEXFormDialogState` | 2075 | Não | Não | 12 | 3 |
| `lib/widgets/nota_sap_selection_dialog.dart` | `NotaSAPSelectionDialog, _NotaSAPSelectionDialogState` | 1390 | Não | Não | 36 | 1 |
| `lib/widgets/nota_workspace/nota_comparador_visual_dialog.dart` | `NotaComparadorVisualDialog, _NotaComparadorVisualDialogState` | 1324 | Não | Não | 5 | 2 |
| `lib/widgets/nota_workspace/nota_anexo_viewer_dialog.dart` | `NotaAnexoViewerDialog, _NotaAnexoViewerDialogState` | 1303 | Não | Não | 25 | 1 |
| `lib/widgets/si_selection_dialog.dart` | `SISelectionDialog, _SISelectionDialogState` | 1237 | Não | Não | 38 | 4 |
| `lib/widgets/ordem_selection_dialog.dart` | `OrdemSelectionDialog, _OrdemSelectionDialogState` | 1199 | Não | Não | 39 | 1 |
| `lib/widgets/task_selection_dialog.dart` | `TaskSelectionDialog, _TaskSelectionDialogState` | 1174 | Não | Não | 39 | 1 |
| `lib/widgets/notas_sap_vinculadas_dialog.dart` | `NotasSapVinculadasDialog` | 1135 | Não | Não | 23 | 2 |
| `lib/widgets/at_selection_dialog.dart` | `ATSelectionDialog, _ATSelectionDialogState` | 1028 | Não | Não | 34 | 1 |
| `lib/widgets/nota_workspace/nota_tag_selector_dialog.dart` | `NotaSapTagSelectorDialog, _NotaSapTagSelectorDialogState` | 966 | Não | Não | 7 | 1 |
| `lib/widgets/equipe_form_dialog.dart` | `EquipeFormDialog, _EquipeFormDialogState` | 930 | Sim | Sim | 14 | 1 |
| `lib/widgets/nota_workspace/nota_historico_visual_viewer_dialog.dart` | `NotaHistoricoVisualViewerDialog, _NotaHistoricoVisualViewerDialogState` | 886 | Não | Não | 11 | 1 |
| `lib/widgets/confirmacao_form_dialog.dart` | `ConfirmacaoFormDialog, _ConfirmacaoFormDialogState` | 800 | Sim | Não | 0 | 2 |
| `lib/widgets/nota_workspace/nota_workspace_quick_attach_dialog.dart` | `NotaWorkspaceQuickAttachDialog, _NotaWorkspaceQuickAttachDialogState` | 744 | Sim | Não | 2 | 2 |
| `lib/widgets/nota_workspace/nota_tags_admin_dialog.dart` | `NotaSapTagsAdminDialog, _NotaSapTagsAdminDialogState, _TagFormDialog, _TagFormDialogState` | 728 | Não | Não | 4 | 2 |
| `lib/widgets/app_download_qr_dialog.dart` | `AppDownloadQrDialog, _AppDownloadQrDialogState` | 722 | Não | Não | 14 | 2 |
| `lib/features/apoios_operacionais/presentation/widgets/task_apoio_solicitar_dialog.dart` | `TaskApoioSolicitarDialog, _TaskApoioSolicitarDialogState` | 716 | Sim | Não | 0 | 2 |
| `lib/features/chat_feedback/presentation/widgets/chat_feedback_item_picker.dart` | `ChatFeedbackItemPicker, _ChatFeedbackItemPickerState` | 660 | Não | Não | 0 | 0 |
| `lib/features/projetos/presentation/widgets/marcos_riscos_tab.dart` | `MarcoFormDialog, _MarcoFormDialogState, RiscoFormDialog, _RiscoFormDialogState` | 631 | Sim | Sim | 0 | 4 |
| `lib/widgets/pex_view_dialog.dart` | `PEXViewDialog, _PEXViewDialogState` | 601 | Não | Não | 4 | 0 |
| `lib/widgets/previsao_dialog.dart` | `PrevisaoDialog, _PrevisaoDialogState` | 528 | Não | Não | 2 | 2 |
| `lib/widgets/estruturas_view.dart` | `_EditarEstruturaDialog, _EditarEstruturaDialogState` | 511 | Não | Não | 0 | 1 |
| `lib/features/notificacoes/presentation/widgets/notificacoes_panel_dialog.dart` | `NotificacoesPanelDialog, _NotificacoesPanelDialogState` | 493 | Sim | Não | 0 | 1 |
| `lib/widgets/form_dialog_helpers.dart` | `ColorPickerField, ModernFormDialog` | 485 | Não | Não | 4 | 0 |
| `lib/widgets/feriado_form_dialog.dart` | `FeriadoFormDialog, _FeriadoFormDialogState` | 477 | Sim | Sim | 0 | 1 |
| `lib/widgets/apr_form_dialog.dart` | `APRFormDialog, _APRFormDialogState` | 459 | Sim | Não | 3 | 1 |
| `lib/widgets/telegram_config_dialog.dart` | `TelegramConfigDialog, _TelegramConfigDialogState` | 458 | Sim | Não | 0 | 3 |
| `lib/widgets/common/task_table_column_picker_dialog.dart` | `TaskTableColumnPickerDialog, _TaskTableColumnPickerDialogState` | 453 | Sim | Não | 2 | 2 |
| `lib/widgets/crc_form_dialog.dart` | `CRCFormDialog, _CRCFormDialogState` | 446 | Não | Não | 4 | 1 |
| `lib/widgets/tipo_atividade_form_dialog.dart` | `TipoAtividadeFormDialog, _TipoAtividadeFormDialogState` | 418 | Sim | Sim | 2 | 3 |
| `lib/widgets/nota_workspace/nota_vincular_evidencia_historica_dialog.dart` | `NotaVincularEvidenciaHistoricaDialog, _NotaVincularEvidenciaHistoricaDialogState` | 409 | Não | Não | 2 | 1 |
| `lib/widgets/conflict_acceptance_dialog.dart` | `ConflictAcceptanceDialog, _ConflictAcceptanceDialogState, ConflictAcceptancesListDialog, _ConflictAcceptancesListDialogState` | 408 | Não | Não | 11 | 2 |
| `lib/widgets/tag_selector_dialog.dart` | `TagSelectorDialog, _TagSelectorDialogState` | 382 | Não | Não | 8 | 0 |
| `lib/widgets/apr_view_dialog.dart` | `APRViewDialog, _APRViewDialogState` | 340 | Não | Não | 4 | 0 |
| `lib/features/apoios_operacionais/presentation/widgets/task_apoio_vincular_dialog.dart` | `TaskApoioVincularDialog, _TaskApoioVincularDialogState` | 338 | Sim | Não | 0 | 0 |
| `lib/widgets/crc_view_dialog.dart` | `CRCViewDialog, _CRCViewDialogState` | 338 | Não | Não | 4 | 0 |
| `lib/features/media_albums/presentation/pages/status_album_form_dialog.dart` | `StatusAlbumFormDialog, _StatusAlbumFormDialogState` | 322 | Sim | Sim | 2 | 2 |
| `lib/modules/melhorias_bugs/presentation/widgets/melhoria_bug_form_dialog.dart` | `MelhoriaBugFormDialog, _MelhoriaBugFormDialogState` | 309 | Sim | Sim | 0 | 1 |
| `lib/widgets/status_form_dialog.dart` | `StatusFormDialog, _StatusFormDialogState` | 301 | Sim | Sim | 2 | 3 |
| `lib/widgets/multi_select_filter_dialog.dart` | `MultiSelectFilterDialog, _MultiSelectFilterDialogState` | 295 | Não | Não | 6 | 0 |
| `lib/widgets/common/task_sort_rules_dialog.dart` | `TaskSortRulesDialog, _TaskSortRulesDialogState` | 288 | Sim | Não | 5 | 1 |
| `lib/features/projetos/presentation/widgets/equipe_tab.dart` | `MembroFormDialog, _MembroFormDialogState` | 275 | Sim | Sim | 0 | 2 |
| `lib/mobile/shell/widgets/tf_field_quick_actions_sheet.dart` | `TFFieldQuickActionsSheet` | 265 | Não | Não | 0 | 1 |
| `lib/features/apoios_operacionais/presentation/widgets/task_apoio_mensagens_dialog.dart` | `TaskApoioMensagensDialog, _TaskApoioMensagensDialogState` | 264 | Sim | Não | 0 | 0 |
| `lib/widgets/segmento_form_dialog.dart` | `SegmentoFormDialog, _SegmentoFormDialogState` | 248 | Sim | Sim | 2 | 2 |
| `lib/features/projetos/presentation/widgets/projeto_form_dialog.dart` | `ProjetoFormDialog, _ProjetoFormDialogState` | 225 | Não | Sim | 0 | 1 |
| `lib/widgets/color_picker_dialog.dart` | `ColorPickerDialog, _ColorPickerDialogState` | 212 | Não | Não | 6 | 0 |
| `lib/features/projetos/presentation/widgets/projeto_atividade_form_dialog.dart` | `ProjetoAtividadeFormDialog, _ProjetoAtividadeFormDialogState` | 206 | Não | Sim | 0 | 1 |
| `lib/features/projetos/presentation/widgets/macroetapa_form_dialog.dart` | `MacroetapaFormDialog, _MacroetapaFormDialogState` | 201 | Não | Sim | 0 | 1 |
| `lib/features/projetos/presentation/widgets/etapa_form_dialog.dart` | `EtapaFormDialog, _EtapaFormDialogState` | 193 | Não | Sim | 0 | 1 |
| `lib/modules/melhorias_bugs/presentation/widgets/versao_form_dialog.dart` | `VersaoFormDialog, _VersaoFormDialogState` | 180 | Sim | Sim | 0 | 1 |
| `lib/features/apoios_operacionais/presentation/widgets/apoios_reauth_dialog.dart` | `ApoiosReauthDialog, _ApoiosReauthDialogState` | 170 | Sim | Não | 0 | 1 |
| `lib/mobile/core/widgets/tf_mobile_bottom_sheet.dart` | `TFMobileBottomSheet` | 154 | Não | Não | 0 | 1 |
| `lib/features/notificacoes/presentation/widgets/notificacoes_preferencias_dialog.dart` | `NotificacoesPreferenciasDialog, _NotificacoesPreferenciasDialogState` | 148 | Sim | Não | 0 | 0 |

## 3. Resumo dos 93 Arquivos Chamadores / Confirmações Inline

- Estes **93 arquivos** não definem classes `*Dialog`/`*Modal` próprias: abrem modais compartilhados (`TaskFormDialog`, `TaskViewDialog`, `MultiSelectFilterDialog`, `TFFormDialog`, `TFModalDialog`) ou exibem `AlertDialog` simples de confirmação/exclusão/loading.
- Dos 93 arquivos, **57** já usam TFDS e **36** permanecem fora do TFDS.