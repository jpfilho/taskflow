# 12 — Inventário Detalhado dos 46 Arquivos de Formulários

**Total auditado:** `46` arquivos (`23` usam `TFFormDialog` · `39` combinam Cadastro + Edição no mesmo componente).

| # | Arquivo | Widget(s) | Campos (aprox.) | Cadastro+Edição | `TFFormDialog` | TFDS | Cores Hardcoded | Linhas |
|---:|---|---|---:|---|---|---|---|---:|
| 1 | `lib/widgets/task_form_dialog.dart` | `TaskFormDialog` | 5 | Sim | Não | Não | 104 | 8290 |
| 2 | `lib/widgets/supressao_vegetacao_view.dart` | `SupressaoVegetacaoView` | 7 | Sim | Não | Não | 3 | 2717 |
| 3 | `lib/widgets/pex_form_dialog.dart` | `PEXFormDialog` | 24 | Sim | Não | Não | 12 | 2075 |
| 4 | `lib/features/media_albums/presentation/pages/upload_page.dart` | `UploadPage` | 5 | Não | Não | Sim | 1 | 1210 |
| 5 | `lib/widgets/task_form/nota_sap_analysis_panel.dart` | `NotaSapAnalysisPanel` | 0 | Sim | Não | Sim | 0 | 1026 |
| 6 | `lib/widgets/nota_workspace/nota_tag_selector_dialog.dart` | `NotaSapTagSelectorDialog` | 3 | Sim | Não | Não | 7 | 966 |
| 7 | `lib/widgets/login_screen.dart` | `LoginScreen` | 1 | Não | Não | Não | 27 | 962 |
| 8 | `lib/widgets/equipe_form_dialog.dart` | `EquipeFormDialog` | 5 | Sim | Sim | Sim | 14 | 930 |
| 9 | `lib/widgets/task_form/notas_grupo_programacao_panel.dart` | `NotasGrupoProgramacaoPanel` | 0 | Sim | Não | Não | 2 | 920 |
| 10 | `lib/features/demandas/presentation/screens/demanda_form_screen.dart` | `DemandaFormScreen` | 12 | Sim | Não | Sim | 0 | 828 |
| 11 | `lib/widgets/confirmacao_form_dialog.dart` | `ConfirmacaoFormDialog` | 13 | Sim | Não | Sim | 0 | 800 |
| 12 | `lib/widgets/nota_workspace/nota_workspace_materials_tab.dart` | `NotaWorkspaceMaterialsTab` | 6 | Sim | Não | Sim | 1 | 738 |
| 13 | `lib/widgets/nota_workspace/nota_tags_admin_dialog.dart` | `NotaSapTagsAdminDialog` | 7 | Sim | Não | Não | 4 | 728 |
| 14 | `lib/features/apoios_operacionais/presentation/widgets/task_apoio_solicitar_dialog.dart` | `TaskApoioSolicitarDialog` | 12 | Sim | Não | Sim | 0 | 716 |
| 15 | `lib/features/projetos/presentation/widgets/marcos_riscos_tab.dart` | `MarcosRiscosTab, MarcoFormDialog, RiscoFormDialog` | 6 | Sim | Sim | Sim | 0 | 631 |
| 16 | `lib/features/ai_assistants/presentation/screens/ai_assistant_editor_screen.dart` | `AiAssistantEditorScreen` | 3 | Sim | Não | Não | 28 | 625 |
| 17 | `lib/widgets/divisao_form_dialog.dart` | `DivisaoFormDialog` | 2 | Sim | Sim | Sim | 0 | 540 |
| 18 | `lib/widgets/form_dialog_helpers.dart` | `FloatingLabelTextField, ColorPickerField, ModernFormDialog` | 2 | Sim | Não | Não | 4 | 485 |
| 19 | `lib/widgets/feriado_form_dialog.dart` | `FeriadoFormDialog` | 6 | Sim | Sim | Sim | 0 | 477 |
| 20 | `lib/features/apoios_operacionais/presentation/views/tipo_apoio_list_view.dart` | `TipoApoioListView` | 5 | Sim | Não | Sim | 0 | 464 |
| 21 | `lib/widgets/apr_form_dialog.dart` | `APRFormDialog` | 15 | Não | Não | Sim | 3 | 459 |
| 22 | `lib/widgets/crc_form_dialog.dart` | `CRCFormDialog` | 13 | Não | Não | Não | 4 | 446 |
| 23 | `lib/widgets/tipo_atividade_form_dialog.dart` | `TipoAtividadeFormDialog` | 3 | Sim | Sim | Sim | 2 | 418 |
| 24 | `lib/widgets/centro_trabalho_form_dialog.dart` | `CentroTrabalhoFormDialog` | 7 | Sim | Sim | Sim | 0 | 334 |
| 25 | `lib/features/apoios_operacionais/presentation/widgets/task_apoio_form_section.dart` | `TaskApoioFormSection` | 0 | Sim | Não | Sim | 0 | 324 |
| 26 | `lib/features/media_albums/presentation/pages/status_album_form_dialog.dart` | `StatusAlbumFormDialog` | 3 | Sim | Sim | Sim | 2 | 322 |
| 27 | `lib/widgets/executor_form_dialog.dart` | `ExecutorFormDialog` | 11 | Sim | Sim | Sim | 0 | 322 |
| 28 | `lib/widgets/regra_prazo_nota_form_dialog.dart` | `RegraPrazoNotaFormDialog` | 7 | Sim | Sim | Sim | 0 | 315 |
| 29 | `lib/modules/melhorias_bugs/presentation/widgets/melhoria_bug_form_dialog.dart` | `MelhoriaBugFormDialog` | 7 | Sim | Sim | Sim | 0 | 309 |
| 30 | `lib/widgets/frota_form_dialog.dart` | `FrotaFormDialog` | 11 | Sim | Sim | Sim | 0 | 308 |
| 31 | `lib/widgets/status_form_dialog.dart` | `StatusFormDialog` | 2 | Sim | Sim | Sim | 2 | 301 |
| 32 | `lib/widgets/local_form_dialog.dart` | `LocalFormDialog` | 8 | Sim | Sim | Sim | 0 | 300 |
| 33 | `lib/features/projetos/presentation/widgets/equipe_tab.dart` | `EquipeTab, MembroFormDialog` | 2 | Sim | Sim | Sim | 0 | 275 |
| 34 | `lib/widgets/empresa_form_dialog.dart` | `EmpresaFormDialog` | 4 | Sim | Sim | Sim | 0 | 256 |
| 35 | `lib/widgets/segmento_form_dialog.dart` | `SegmentoFormDialog` | 2 | Sim | Sim | Sim | 2 | 248 |
| 36 | `lib/features/projetos/presentation/widgets/projeto_form_dialog.dart` | `ProjetoFormDialog` | 8 | Sim | Sim | Não | 0 | 225 |
| 37 | `lib/features/projetos/presentation/widgets/projeto_atividade_form_dialog.dart` | `ProjetoAtividadeFormDialog` | 6 | Sim | Sim | Não | 0 | 206 |
| 38 | `lib/features/projetos/presentation/widgets/macroetapa_form_dialog.dart` | `MacroetapaFormDialog` | 6 | Sim | Sim | Não | 0 | 201 |
| 39 | `lib/features/projetos/presentation/widgets/etapa_form_dialog.dart` | `EtapaFormDialog` | 5 | Sim | Sim | Não | 0 | 193 |
| 40 | `lib/modules/melhorias_bugs/presentation/widgets/versao_form_dialog.dart` | `VersaoFormDialog` | 2 | Sim | Sim | Sim | 0 | 180 |
| 41 | `lib/widgets/nota_workspace/nota_anotacao_transform_helper.dart` | `(privado/embutido)` | 0 | Não | Não | Não | 0 | 177 |
| 42 | `lib/features/apoios_operacionais/presentation/utils/task_apoio_formatters.dart` | `(privado/embutido)` | 0 | Não | Não | Não | 0 | 176 |
| 43 | `lib/features/apoios_operacionais/presentation/widgets/apoios_reauth_dialog.dart` | `ApoiosReauthDialog` | 2 | Não | Não | Sim | 0 | 170 |
| 44 | `lib/features/chat_feedback/presentation/widgets/chat_feedback_form.dart` | `ChatFeedbackForm` | 1 | Sim | Não | Não | 0 | 156 |
| 45 | `lib/widgets/regional_form_dialog.dart` | `RegionalFormDialog` | 3 | Sim | Sim | Sim | 0 | 123 |
| 46 | `lib/widgets/funcao_form_dialog.dart` | `FuncaoFormDialog` | 3 | Sim | Sim | Sim | 0 | 109 |