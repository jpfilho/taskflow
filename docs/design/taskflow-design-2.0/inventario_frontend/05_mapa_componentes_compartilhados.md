# 05 — Mapa de Componentes Compartilhados, TFDS e Dependências Visuais

Este documento mapeia os componentes reutilizados por múltiplos módulos, seus consumidores reais (extraídos do grafo de imports em `lib/`), duplicações detectadas e o impacto transversal de evoluí-los primeiro.

## 1. Componentes Compartilhados de Alto Impacto

| Componente / Arquivo | Consumidores Reais | Status TFDS / Dark Mode | Alavancagem (Benefício Transversal) | Risco |
|---|---:|---|---|---|
| `taskflow_design_system.dart` (TFDS) | **101** | Consolidado (3 temas, 3 densidades); falta exportar `showTFDateRangePicker` e `showTFPeriodoPicker` no barrel | Base oficial de 100% da evolução | Médio |
| `responsive.dart` | **49** | Ativo; coexiste com `TFBreakpoints` (768px) e `TFMobileResponsive` (600px) | Unificação de breakpoints evita quebras entre web/tablet/mobile | Médio |
| `multi_select_filter_dialog.dart` | **12** | **CRÍTICO:** 0 TFDS, 0 Dark Mode | 1 correção beneficia **12 módulos** (Atividades, Equipes, Frota, Horas, SAP, SI, AT) | Baixo |
| `task_view_dialog.dart` | **10** | Parcial (74 `Colors.*`, embute `AnexosSection` e `TaskSapNotesSection` sem TFDS) | Beneficia **10 pontos de entrada** em Atividades, SAP, SI, AT, Horas e Notificações | Médio |
| `task_form_dialog.dart` | **9** | **CRÍTICO:** 8.290L, 254 `Colors.*`, 0 Dark Mode, 14 modais legados | Beneficia **9 módulos** que criam/editam tarefas | Alto |
| `sap_table_style.dart` | **9** | **Consolidado (Nota 5)** — navy, `GANTT-H06`, `ADD-02B2`, `ADD-08C`, `contextBar`, `compactPaginationBar` | Padrão pronto para reutilizar em Supressão de Vegetação e novas tabelas | Médio |
| `gantt_chart.dart` | **9** | Legado (0 tokens `TF*`, diverge de `ActivityGanttView`) | Usado em Mobile e splits de SAP/AT | Alto |
| `activity_table_style.dart` / `activity_split_layout.dart` | **5** | **Consolidado (Nota 5)** — Atividades, Equipes e Frota | Referência definitiva para todos os Gantts | Médio |
| `resizable_panel.dart` | **5** | Ativo (5 consumidores); coexiste com `ActivitySplitLayout` | Padronizar visual do divisor | Baixo |
| `task_selection_dialog.dart` + seletores SAP/SI/AT | **4** | **CRÍTICO:** 0 TFDS e 0 Dark Mode nos 6 seletores (~6.400L) | Padronizar shell de seletor reduz dívida em todo fluxo de vinculação | Médio |

## 2. Duplicações Estruturais Detectadas no Design System

1. **Colisão de nomes de classe entre TFDS e `lib/mobile/`:** `TFIconButton` e `TFEmptyState` existem com o mesmo nome em `lib/design_system/` e `lib/mobile/core/widgets/`, além de tema paralelo (`TFMobileColors`) 0% conectado ao `TaskFlowThemeExtension`.
2. **Duplicação de Card/EmptyState no GTD:** `GtdCard` e `GtdEmptyState` (`lib/modules/gtd/`) duplicam `TFCard` e `TFEmptyState`.
3. **Duplicação de indicador de sincronização:** `TFSyncIndicator` (TFDS, 1 uso em `home_shortcuts_screen.dart`) vs `SyncStatusWidget` (HeaderBar/Drawer, hardcoded) vs `TFOfflineBanner` (Mobile V2).
4. **Duplicação de badges de status:** `media_albums/.../status_badge.dart` e `warnings/.../warning_severity_theme.dart` fora de `TFStatusBadge`.
5. **Duplicação de modais SAP embutidos:** `ActivityGanttView`, `TaskTable`, `MaintenanceCalendarView`, `TaskCardsView` e `TaskViewDialog` reimplementam individualmente dialogs de Notas, Ordens, ATs e SIs.

## 3. Padrões Consolidados Prontos para Reuso
- `GANTT-H06` (divisórias horizontais nítidas em `ActivityTableStyle` e `SapTableStyle`), `ADD-08C` (fundo semântico suave + indicador lateral 3px), `ADD-02B2` (filtros compactos alto contraste), Toolbars em 3 grupos (`SapTableStyle`), Cards horizontais em 4 zonas / 3 grupos (AT R2), Modais responsivos `740px` em 2 colunas (AT R2) e Calendários com legenda temporal + Dark Mode (SI/AT).