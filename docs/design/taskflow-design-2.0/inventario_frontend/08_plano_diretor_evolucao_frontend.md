# 08 — Plano Diretor de Evolução Visual do Frontend (Revisado pós-Censo v2)

**Base quantitativa v2 (sem dupla contagem):** `114` interfaces individuais ativas (`16` consolidadas plenas = **14,0%** · `8` parcialmente consolidadas = **7,0%** · `90` pendentes = **78,9%**), mais `31` implementações compartilhadas, `9` interfaces ocultas e `5` legadas.

> [!IMPORTANT]
> Nenhuma frente será iniciada sem sua aprovação explícita da sequência.

---

## 1. Comparação Objetiva: Sequência Original × Sequência Alternativa (Seção 15)

| Ordem | Sequência Original (v1) | Sequência Alternativa (Proposta na Seção 15) |
|---:|---|---|
| **1** | Componentes Compartilhados & `ConfiguracaoView` | **Componentes Compartilhados & Melhorias Transversais** *(igual!)* |
| **2** | Planejamento Macro, Backlog & Análise Técnica SAP | **Formulário (`TaskFormDialog`) e Detalhamento (`TaskViewDialog`) de Tarefas** |
| **3** | Formulário & Detalhamento de Tarefas | **Visualizações Secundárias de Atividades e SAP** |
| **4** | Visualizações Secundárias de Atividades e SAP | **Planejamento Macro, Backlog e Análise Técnica SAP** |
| **5** | Comunicação, Apoios & Módulos Operacionais | **Comunicação, Apoios e demais Módulos Operacionais** *(igual!)* |
| **6** | Convergência Mobile (`lib/mobile/`) | **Convergência Mobile** *(igual!)* |
| **7** | Auditoria Transversal & Higiene | **Auditoria Transversal** *(igual!)* |

### Análise Comparativa (Vantagens, Desvantagens, Dependências e Riscos)

| Critério | Sequência Original (Macro/Backlog em 2º) | Sequência Alternativa (TaskForm/View em 2º, Secundárias em 3º) |
|---|---|---|
| **Impacto operacional diário** | Alto para gestores/planejadores; operadores de campo e programadores continuam usando `TaskFormDialog` (8.290L, 0 Dark Mode) até a Frente 3. | **Superior para o maior volume de usuários:** `TaskFormDialog` (12 chamadores) e `TaskViewDialog` (11 chamadores) são abertos diariamente a partir de Atividades, Notas SAP, Ordens SAP, SI, AT e Horas! |
| **Dependências técnicas** | `PlanejamentoMacroView` abre `TaskFormDialog` ao programar uma nota — evoluí-lo antes deixa o modal aberto a partir dele ainda legado. | **Resolve a dependência na ordem natural:** primeiro Compartilhados (F1) → depois `TaskFormDialog`/`TaskViewDialog` (F2) → depois Visualizações Secundárias (F3) → depois Planejamento Macro & Análise Técnica já integrados ao novo `TaskFormDialog` (F4)! |
| **Risco de regressão** | Concentra risco médio em F2 e risco alto em F3. | Enfrenta o maior risco técnico (`TaskFormDialog` 8.290L) mais cedo, exigindo testes rigorosos e evolução incremental por abas sem alterar regras de negócio. |
| **Entrega de valor gerencial** | Antecipa o painel de Planejamento Macro/Carteira. | Adia Planejamento Macro para a Frente 4, mas fecha 100% da experiência de Atividades + SAP antes. |

**Recomendação Técnica Revisada:** A **Sequência Alternativa (Seção 15)** é **tecnicamente mais coerente nas dependências** — porque `TaskFormDialog` (12 chamadores) e `TaskViewDialog` (11 chamadores) são usados dentro de **todos** os módulos operacionais (incluindo Planejamento Macro!). Começar por **Frente 1 (Compartilhados + `ConfiguracaoView`)** seguida de **Frente 2 (`TaskFormDialog` + `TaskViewDialog`)** elimina as quebras mais visíveis de Dark Mode em todo o sistema antes de entrar nas visualizações secundárias e no Planejamento Macro.

---

## 2. Componentes Compartilhados que DEVEM Preceder Telas Individuais (Frente 1)
1. **`MultiSelectFilterDialog`** (`11` chamadores ativos, 0 TFDS, 0 Dark Mode) — impacto imediato em Atividades, Equipes, Frota, Horas, SAP, SI e AT.
2. **`ConfiguracaoView` + `ColorPickerDialog`** (onde o usuário alterna Claro/Escuro/AXIA, hoje quebrada no Dark Mode).
3. **Shell compartilhado para os 6 Seletores de Entidades** (`Task`, `NotaSAP`, `Ordem`, `SI`, `AT`, `Tag`) — todos usados dentro de `TaskFormDialog`!
4. **Barrel `taskflow_design_system.dart`** — exportar `showTFDateRangePicker` e `showTFPeriodoPicker`.
5. **Unificação de `SyncStatusWidget` → `TFSyncIndicator`** e migração de `TaskFlowTooltip` para tokens TFDS.

---

## 3. Análise dos Módulos Ocultos e Legados (Sem Remover nem Ativar — Seção 16)

| Módulo / Arquivo | Situação Atual | Sobreposição / Diferenças | Recomendação Fundamentada (Decisão Futura) |
|---|---|---|---|
| **`DocumentsView`** (índice 5) vs **`DocumentsPage`** (índice 24) | Ambos conectados em `main.dart` (`isRoot`). | `DocumentsView` é legado hardcoded (`Colors.white`); `DocumentsPage` já usa 6/7 TFDS com upload, detalhe e status. | Confirmar com usuários `isRoot` se há alguma categoria exclusiva no índice 5 antes de propor desativação. |
| **`Demandas`** (índice 3) e **`Projetos`** (índice 29) | Comentados na sidebar; cases ativos em `main.dart`. | Já construídos com excelente aderência TFDS (`6/6` e `12/12` arquivos TFDS). | Manter intactos até decisão de produto sobre exposição no menu. |
| **`Assistentes IA`** (índice 28) | Comentado na sidebar; 0/8 TFDS (218 `Colors.*`). | Sem sobreposição com outros módulos. | Só investir em migração TFDS se houver decisão de reativação. |
| **`Mobile V2`** (`lib/mobile/`, 58 arquivos) | `enableMobileShellV2 = false`. | Tema paralelo (`TFMobileColors`), colisão de nomes (`TFIconButton`, `TFEmptyState`) e breakpoints `600px` vs `768px`. APR/Checklist/Fotos ainda delegam para módulos desktop. | Não ativar como está; definir na Frente 6 se haverá convergência de tokens para TFDS ou manutenção da experiência responsiva única. |
| **5 Telas Órfãs** (`BaseConfigListView`, `FeriadosView`, `TeamManagementView`, `FleetManagementView`, `GanttChartEnhanced`) | Sem rota ativa em `main.dart` nem `ConfiguracaoView`. | Substituídas por `FeriadoListView`, `TeamScheduleView`, `FleetScheduleView` e `ActivityGanttView`. | Manter intactas nesta etapa; propor remoção controlada apenas na Frente 7 (Higiene). |
