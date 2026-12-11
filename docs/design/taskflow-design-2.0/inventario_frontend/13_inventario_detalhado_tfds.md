# 13 — Inventário Completo dos 57 Arquivos do Design System (TFDS)

**Nota sobre cores literais (`Colors.white` / `Colors.black`):** A presença de `Colors.white` sobre fundo navy/primário ou em tokens semânticos de alto contraste (ex.: texto branco sobre `headerNavy` ou badges sólidos) é **técnica e legítima**, não defeito. Apenas ocorrências em superfícies/cards/textos de fundo claro sem adaptação ao tema escuro são classificadas como defeito.

## 1. Resumo Estrutural (57 Arquivos)
- `1` barrel (`taskflow_design_system.dart` — **101** arquivos importadores)
- `10` foundations (`lib/design_system/foundations/`)
- `5` infraestrutura de temas (`lib/design_system/theme/`)
- `17` componentes visuais reutilizáveis (`lib/design_system/components/`)
- `24` arquivos da Galeria Interna de Debug (`lib/design_system/gallery/` — `kDebugMode`)

## 2. Classificação 1 a 1 dos 57 Arquivos

| # | Subdiretório | Arquivo | Símbolos Públicos | Linhas | Consumidores Reais (Produto) | Observação |
|---:|---|---|---|---:|---:|---|
| 1 | `components` | `lib/design_system/components/buttons/tf_button.dart` | `TFButton` | 219 | **57** | Ativo |
| 2 | `components` | `lib/design_system/components/buttons/tf_icon_button.dart` | `TFIconButton` | 139 | **39** | Ativo |
| 3 | `components` | `lib/design_system/components/cards/tf_card.dart` | `TFCard` | 128 | **58** | Ativo |
| 4 | `components` | `lib/design_system/components/dialogs/tf_form_dialog.dart` | `TFFormDialog` | 184 | **24** | Ativo |
| 5 | `components` | `lib/design_system/components/dialogs/tf_modal_dialog.dart` | `TFModalDialog` | 290 | **24** | Ativo |
| 6 | `components` | `lib/design_system/components/feedback/tf_empty_state.dart` | `TFEmptyState` | 94 | **52** | Ativo |
| 7 | `components` | `lib/design_system/components/feedback/tf_loading.dart` | `TFLoading` | 84 | **53** | Ativo |
| 8 | `components` | `lib/design_system/components/inputs/tf_date_range_picker.dart` | `showTFDateRangePicker, showTFMultiDateRangePicker` | 569 | **3** | Fora do barrel! |
| 9 | `components` | `lib/design_system/components/inputs/tf_dropdown.dart` | `TFDropdown` | 322 | **20** | Ativo |
| 10 | `components` | `lib/design_system/components/inputs/tf_multiselect_filter_field.dart` | `TFMultiSelectFilterField` | 128 | **7** | Baixa adoção |
| 11 | `components` | `lib/design_system/components/inputs/tf_periodo_picker.dart` | `showTFPeriodoPicker` | 657 | **1** | Fora do barrel! |
| 12 | `components` | `lib/design_system/components/inputs/tf_switch.dart` | `TFSwitch` | 248 | **8** | Baixa adoção |
| 13 | `components` | `lib/design_system/components/inputs/tf_text_field.dart` | `TFTextField` | 167 | **49** | Ativo |
| 14 | `components` | `lib/design_system/components/layout/tf_page_header.dart` | `TFPageHeader` | 144 | **28** | Ativo |
| 15 | `components` | `lib/design_system/components/status/tf_status_badge.dart` | `TFStatusBadge` | 122 | **39** | Ativo |
| 16 | `components` | `lib/design_system/components/sync/tf_sync_indicator.dart` | `TFSyncIndicator` | 126 | **1** | Baixa adoção |
| 17 | `components` | `lib/design_system/components/tables/tf_data_table.dart` | `TFDataColumn, TFDataTable` | 321 | **18** | Ativo |
| 18 | `foundations` | `lib/design_system/foundations/tf_borders.dart` | `TFBorders` | 60 | **0** | Ativo |
| 19 | `foundations` | `lib/design_system/foundations/tf_breakpoints.dart` | `TFBreakpoints` | 68 | **30** | Ativo |
| 20 | `foundations` | `lib/design_system/foundations/tf_colors.dart` | `TFPrimitiveColors, TFSemanticColors` | 411 | **15** | Ativo |
| 21 | `foundations` | `lib/design_system/foundations/tf_density.dart` | `TFDensity` | 107 | **1** | Ativo |
| 22 | `foundations` | `lib/design_system/foundations/tf_elevation.dart` | `TFElevation` | 79 | **0** | Ativo |
| 23 | `foundations` | `lib/design_system/foundations/tf_icons.dart` | `TFIcons` | 55 | **46** | Ativo |
| 24 | `foundations` | `lib/design_system/foundations/tf_motion.dart` | `TFMotion` | 45 | **0** | Ativo |
| 25 | `foundations` | `lib/design_system/foundations/tf_radius.dart` | `TFRadius` | 76 | **85** | Ativo |
| 26 | `foundations` | `lib/design_system/foundations/tf_spacing.dart` | `TFSpacing` | 81 | **11** | Ativo |
| 27 | `foundations` | `lib/design_system/foundations/tf_typography.dart` | `TFTypography` | 193 | **13** | Ativo |
| 28 | `gallery` | `lib/design_system/gallery/design_system_gallery.dart` | `DesignSystemGallery` | 38 | **1** | Galeria debug |
| 29 | `gallery` | `lib/design_system/gallery/gallery_navigation.dart` | `GalleryNavItem, GalleryNavigation` | 160 | **0** | Galeria debug |
| 30 | `gallery` | `lib/design_system/gallery/gallery_section.dart` | `GalleryPreviewCard, GallerySection` | 106 | **0** | Galeria debug |
| 31 | `gallery` | `lib/design_system/gallery/gallery_shell.dart` | `GalleryShell` | 226 | **0** | Galeria debug |
| 32 | `gallery` | `lib/design_system/gallery/sections/buttons_section.dart` | `ButtonsSection` | 130 | **0** | Galeria debug |
| 33 | `gallery` | `lib/design_system/gallery/sections/cards_section.dart` | `CardsSection` | 105 | **0** | Galeria debug |
| 34 | `gallery` | `lib/design_system/gallery/sections/colors_section.dart` | `ColorsSection` | 152 | **0** | Galeria debug |
| 35 | `gallery` | `lib/design_system/gallery/sections/density_validation_section.dart` | `DensityValidationSection` | 116 | **0** | Galeria debug |
| 36 | `gallery` | `lib/design_system/gallery/sections/dialogs_section.dart` | `DialogsSection` | 224 | **0** | Galeria debug |
| 37 | `gallery` | `lib/design_system/gallery/sections/elevation_section.dart` | `ElevationSection` | 95 | **0** | Galeria debug |
| 38 | `gallery` | `lib/design_system/gallery/sections/feedback_section.dart` | `FeedbackSection` | 60 | **0** | Galeria debug |
| 39 | `gallery` | `lib/design_system/gallery/sections/icon_buttons_section.dart` | `IconButtonsSection` | 59 | **0** | Galeria debug |
| 40 | `gallery` | `lib/design_system/gallery/sections/icons_section.dart` | `IconsSection` | 89 | **0** | Galeria debug |
| 41 | `gallery` | `lib/design_system/gallery/sections/inputs_section.dart` | `InputsSection` | 114 | **0** | Galeria debug |
| 42 | `gallery` | `lib/design_system/gallery/sections/overview_section.dart` | `OverviewSection` | 127 | **0** | Galeria debug |
| 43 | `gallery` | `lib/design_system/gallery/sections/page_header_section.dart` | `PageHeaderSection` | 70 | **0** | Galeria debug |
| 44 | `gallery` | `lib/design_system/gallery/sections/radius_section.dart` | `RadiusSection` | 72 | **0** | Galeria debug |
| 45 | `gallery` | `lib/design_system/gallery/sections/responsive_section.dart` | `ResponsiveSection` | 77 | **0** | Galeria debug |
| 46 | `gallery` | `lib/design_system/gallery/sections/spacing_section.dart` | `SpacingSection` | 72 | **0** | Galeria debug |
| 47 | `gallery` | `lib/design_system/gallery/sections/status_section.dart` | `StatusSection` | 107 | **0** | Galeria debug |
| 48 | `gallery` | `lib/design_system/gallery/sections/switches_section.dart` | `SwitchesSection` | 118 | **0** | Galeria debug |
| 49 | `gallery` | `lib/design_system/gallery/sections/sync_section.dart` | `SyncSection` | 73 | **0** | Galeria debug |
| 50 | `gallery` | `lib/design_system/gallery/sections/tables_section.dart` | `TablesSection` | 161 | **0** | Galeria debug |
| 51 | `gallery` | `lib/design_system/gallery/sections/typography_section.dart` | `TypographySection` | 73 | **0** | Galeria debug |
| 52 | `taskflow_design_system.dart` | `lib/design_system/taskflow_design_system.dart` | `(exports/tokens)` | 40 | **0** | Ativo |
| 53 | `theme` | `lib/design_system/theme/taskflow_axia_theme.dart` | `(exports/tokens)` | 141 | **0** | Ativo |
| 54 | `theme` | `lib/design_system/theme/taskflow_dark_theme.dart` | `(exports/tokens)` | 141 | **0** | Ativo |
| 55 | `theme` | `lib/design_system/theme/taskflow_light_theme.dart` | `(exports/tokens)` | 141 | **0** | Ativo |
| 56 | `theme` | `lib/design_system/theme/taskflow_theme.dart` | `TaskFlowTheme` | 32 | **1** | Ativo |
| 57 | `theme` | `lib/design_system/theme/taskflow_theme_extension.dart` | `TaskFlowThemeExtension` | 139 | **5** | Ativo |