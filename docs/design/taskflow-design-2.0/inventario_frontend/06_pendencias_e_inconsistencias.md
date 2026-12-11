# 06 — Pendências e Inconsistências Classificadas (Categorias A–F)

Separação rigorosa conforme governança do projeto: problemas funcionais (D) e arquiteturais (E) não se misturam com refinamentos estéticos (A).

## Categoria A — Problemas Exclusivamente Visuais

| ID | Módulo | Interface | Prio | Descrição Comprovada |
|---|---|---|---|---|
| `UI-AUTH-001` | Shell & Autenticação | Tela de Login | **P3** | Tokens locais AxiaColors fora do TFDS; 13 hex hardcoded |
| `UI-AUTH-002` | Shell & Autenticação | Shell Principal (Sidebar + HeaderBar + Drawer) | **P2** | HeaderBar mantém 44 Colors.* e suporte parcial a Dark Mode |
| `UI-AUTH-003` | Shell & Autenticação | Atalhos Iniciais Mobile | **P2** | 8 cores hex hardcoded por módulo |
| `UI-AUTH-004` | Shell & Autenticação | Meu Perfil do Usuário | **P2** | 0 TFDS; Colors.white e Colors.grey[100..700] hardcoded quebram Dark Mode |
| `UI-AUTH-005` | Shell & Autenticação | QR Code Instalar no Celular | **P3** | 0 TFDS; 14 cores hex e Colors.white hardcoded |
| `UI-AUTH-006` | Shell & Autenticação | Modal Exportar Programação (Sidebar) | **P3** | AlertDialog inline sem TFModalDialog |
| `UI-ATIV-001` | Atividades | Programação — Tabela + Gantt (Split Desktop) | **P4** | 3 submodais internos SAP (Ordens/ATs/SIs) ainda em Dialog legado |
| `UI-ATIV-002` | Atividades | Tabela de Atividades (Mobile / Fallback) | **P1** | 220 Colors.* hardcoded e 0 refs Dark Mode; 10 modais internos em AlertDialog legado |
| `UI-ATIV-003` | Atividades | Gantt Isolado (Mobile / Fallback) | **P1** | 0 tokens TF*; 34+29 Colors.* hardcoded; 0 Dark Mode em GanttSegmentWidget |
| `UI-ATIV-004` | Atividades | Calendário de Manutenção | **P1** | 0 TFDS; 52 hex + 175 Colors.*; 0 Dark Mode |
| `UI-ATIV-005` | Atividades | Feed / Cards de Atividades | **P1** | 0 TFDS; 178 Colors.*; 0 Dark Mode |
| `UI-ATIV-006` | Atividades | Planner / Kanban de Atividades | **P2** | 0 TFDS; 30 Colors.*; 0 Dark Mode; colunas de largura fixa sem responsividade |
| `UI-ATIV-007` | Atividades | Dashboard de Atividades | **P2** | 0 refs Dark Mode explícitas; modais internos (_showTaskList, _showAlertasConsolidados) sem TFModalDialog |
| `UI-ATIV-008` | Atividades | Relatório de Impressão (PDF / Excel) | **P3** | 0 TFDS; 26 Colors.* hardcoded; 0 Dark Mode na barra de controle; layout fixo de folha |
| `UI-ATIV-009` | Atividades | Calendário Horário (Hourly) | **P3** | 0 TFDS; 0 Dark Mode; 0 responsividade |
| `UI-ATIV-010` | Atividades | Formulário de Tarefa (Criar / Editar) | **P0** | Evoluído na Frente 2 (`b6a091a`–`38544d3`: TFDS, Dark Mode, `_tfInputDecoration`, `GANTT-H06`); pendente captura ao vivo no Chrome DEV |
| `UI-ATIV-011` | Atividades | Modal de Detalhamento da Tarefa | **P1** | Evoluído na Frente 2 (`13409aa`: submodais Ordens/ATs/SIs, `AnexosSection` e `TaskSapNotesSection` migrados para TFDS); pendente captura ao vivo no Chrome DEV |
| `UI-ATIV-012` | Atividades | Seção de Anexos da Tarefa | **P2** | Evoluído na Frente 2 (`13409aa`: TFDS, WCAG AA, botão `Adicionar arquivo` `#1D4ED8` no Dark Mode, `GANTT-H06`, injeção de `AnexoService` para testes) |
| `UI-ATIV-013` | Atividades | Seção de Notas SAP na Tarefa | **P2** | Evoluído na Frente 2 (`13409aa` + 2D: TFDS, `GANTT-H06`, título `NOTAS SAP VINCULADAS` e cards corrigidos para Dark Mode) |
| `UI-ATIV-014` | Atividades | Modais de Aceite de Conflito | **P2** | 0 TFDS; 18 Colors.*; 0 Dark Mode |
| `UI-ATIV-015` | Atividades | Regras de Ordenação e Seletor de Colunas | **P3** | 6-8 Colors.* pontuais; sem verificação explícita Dark Mode |
| `UI-EQUIPE-001` | Equipes | Programação de Equipes (Tabela + Gantt) | **P3** | Contraste do título do mês no Dark Mode; 2 modais internos (_ExecutorDetailsModal, _ExecutorTasksModal) sem TFDS e 0 Dark Mode |
| `UI-EQUIPE-002` | Equipes | Cadastro de Equipes (Lista + Form) | **P3** | EquipeFormDialog mantém 15 Colors.* + 3 hex em chips de seleção de membros |
| `UI-EQUIPE-003` | Equipes | Cadastro de Executores e Funções (Listas + Forms) | **P4** | Apenas 9-10 Colors.green/red em SnackBars nas listas; forms limpos (0 hardcoded) |
| `UI-FROTA-001` | Frota | Programação de Frota (Tabela + Gantt) | **P3** | 2 modais internos (_FleetDetailsModal, _FleetTasksModal) sem TFDS e 0 Dark Mode; pequena diferença no marcador Hoje vs Atividades/Equipes |
| `UI-FROTA-002` | Frota | Cadastro de Frota (Lista + Form) | **P4** | FrotaFormDialog 100% limpo (0 hardcoded); lista com 9 Colors.green/red em SnackBars |
| `UI-HORAS-001` | Gestão de Horas | Metas e Painel Gerencial de Horas | **P3** | Modais internos de ordens por empregado e MultiSelectFilterDialog ainda fora de TFModalDialog |
| `UI-HORAS-002` | Gestão de Horas | Tabela de Horas SAP (IW47) | **P3** | Modal _mostrarDetalhesHora usa Dialog cru em vez de TFModalDialog |
| `UI-HORAS-003` | Gestão de Horas | Confirmação de Ordens (IW41 — Confirmações e SAP) | **P4** | AlertDialog de exclusão inline; aba SAP usa MultiSelectFilterDialog legado |
| `UI-HORAS-004` | Gestão de Horas | Formulário de Confirmação IW41 | **P2** | Não usa TFFormDialog/TFTextField; 0 refs Dark Mode; baixa responsividade |
| `UI-SAP-001` | Notas SAP | Notas SAP — Tabela e Cards | **P4** | AlertDialog inline de detalhes; depende de MultiSelectFilterDialog legado |
| `UI-SAP-002` | Notas SAP | Planejamento Macro & Carteira / Backlog | **P1** | 0 context.tf*; 238 Colors.* hardcoded; risco severo em Dark Mode |
| `UI-SAP-003` | Notas SAP | Painel de Capacidade & Balanceamento (What-If) | **P1** | 0 context.tf*; 59 Colors.* hardcoded |
| `UI-SAP-004` | Notas SAP | Calendário de Notas SAP | **P2** | 0 TFDS; bottom sheet customizado; sem Dark Mode nem legenda temporal |
| `UI-SAP-005` | Notas SAP | Dashboard de Notas SAP (+ Seção Análise Técnica) | **P2** | 18 Colors.* hardcoded; KPIs/gráficos não harmonizados ao padrão full-width de SI/AT |
| `UI-SAP-006` | Notas SAP | Workspace de Análise Técnica de Notas (7 abas + 23 subcomponentes) | **P1** | 28 Colors.* no orquestrador; NotaSimilaridadePanel (1.697L), NotaTagSelectorDialog e NotaTagsAdminDialog com 0 TFDS |
| `UI-SAP-007` | Notas SAP | Modal de Previsão (Individual e Lote) | **P2** | 0 context.tf*; 17 Colors.*; 0 responsividade |
| `UI-SAP-008` | Ordens SAP | Ordens SAP — Tabela e Cards | **P4** | AlertDialog inline de detalhes/vinculações |
| `UI-SAP-009` | Ordens SAP | Ordens SAP — Visão Mês a Mês | **P2** | 1.721L com apenas 3 refs TFDS; não passou pela consolidação SAP |
| `UI-SAP-010` | Ordens SAP | Ordens SAP — Calendário | **P2** | 0 TFDS; sem Dark Mode nem legenda temporal |
| `UI-SAP-011` | Ordens SAP | Ordens SAP — Dashboard | **P2** | 14 Colors.* hardcoded; não passou pela consolidação R2 de dashboards |
| `UI-SI-001` | Solicitações de Intervenção (SI) | SI — Tabela, Cards e Modal de Detalhes | **P4** | Modal _mostrarDetalhesSI ainda em 1 coluna estreita (pode herdar o padrão 740px 2 colunas de AT futuramente) |
| `UI-SI-002` | Solicitações de Intervenção (SI) | SI — Calendário e Dashboard | **P4** | 7 Colors.* residuais pontuais no calendário |
| `UI-APOIO-001` | Apoios Operacionais | Central de Apoios Operacionais (5 abas + Painel Detalhe) | **P2** | 6 Colors.* residuais |
| `UI-APOIO-002` | Apoios Operacionais | Dashboard Gerencial de Apoios & Gantt Integrado | **P2** | Gantt Integrado ainda sem alinhamento fino ao padrão GANTT-H06 (3 Colors.* residuais) |
| `UI-APOIO-003` | Apoios Operacionais | Modais de Apoio (Solicitar, Vincular, Mensagens, Reauth) e Cadastro Tipos | **P3** | Alta adoção TFDS (16/19 arquivos); pendente validação visual ao vivo em Dark/AXIA |
| `UI-CHAT-001` | Comunicação & Chat | Chat Bidirecional (Comunidades, Grupos e Mensagens) | **P1** | 0 TFDS em 4/5 arquivos; 45 hex + 245 Colors.* hardcoded; Dark Mode comprometido |
| `UI-CHAT-002` | Comunicação & Chat | Chat Feedback (Formulário e Seletor Notas/Ordens) | **P2** | 0/2 arquivos usam TFDS; 22 Colors.* hardcoded |
| `UI-NOTIF-001` | Notificações & Alertas | Painel e Preferências de Notificações | **P4** | 4/5 arquivos TFDS (0 hex, 1 Colors.*); excelente base |
| `UI-NOTIF-002` | Notificações & Alertas | Painel de Alertas/Warnings de Tarefas (W1–W5) | **P2** | 0/4 arquivos usam TFDS; 9 cores hex próprias fora de TFStatusBadge |
| `UI-DOC-001` | Documentos | Gestão de Documentos (Feature Nova — Lista, Detalhe, Upload, Status) | **P3** | 6/7 arquivos TFDS; filter_bar_documents.dart fora do TFDS |
| `UI-ALBUM-001` | Álbuns de Mídia | Galeria, Detalhe, Upload e Editor de Anotações de Álbuns | **P2** | 11/13 TFDS, mas 22 hex + 41 Colors.*; annotation_canvas/toolbar fora do TFDS; status_badge próprio |
| `UI-MAPA-001` | Supressão de Vegetação & Mapas | Supressão de Vegetação (Tabela de Vãos + Modais) | **P2** | 0 TFDS; monolito 2.717L; 59 Colors.* somados na família Mapas/Supressão; 0 Dark Mode |
| `UI-MAPA-002` | Supressão de Vegetação & Mapas | Linhas de Transmissão & Visualizador KMZ/KML | **P3** | 0 TFDS; cores hardcoded em controles sobre o mapa |
| `UI-GTD-001` | GTD | Sistema GTD (8 Abas + 43 Modais) | **P3** | 0/12 arquivos usam TFDS |
| `UI-MBUG-001` | Melhorias e Bugs | Gestão de Melhorias, Bugs e Roadmap (2 Abas + Versões) | **P4** | 7/7 arquivos TFDS (0 hex, 1 Colors.*); excelente referência |
| `UI-DEM-001` | Demandas (Oculto) | Gestão de Demandas (Lista, Detalhe, Formulário) | **P4** | 6/6 arquivos TFDS (0 hex, 7 Colors.*); boa aderência |
| `UI-PROJ-001` | Projetos (Oculto) | Projetos & Cronograma WBS/Gantt (4 Abas + 4 Forms) | **P4** | 12/12 arquivos TFDS (0 hex, 8 Colors.*); referência nativa TFDS |
| `UI-IA-001` | Assistentes IA (Oculto) | Assistentes IA (Lista, Editor de Prompts, Teste, Histórico) | **P3** | 0/8 arquivos TFDS; 15 hex + 218 Colors.* hardcoded |
| `UI-CONF-001` | Configurações & Cadastros | Hub de Configurações (Tema, Densidade, Cores e 20 Cadastros) | **P1** | 0 tokens visuais TFDS; 32 Colors.* + Colors.grey[100..900] + Colors.white hardcoded quebram Dark Mode justamente na tela onde o usuário troca o Tema! |
| `UI-CONF-002` | Configurações & Cadastros | Cadastros Corporativos TFDS (Regionais, Divisões, Locais, Empresas, Segmentos, Centros Trab., Feriados, Status, Tipos Ativ., Regras Prazo, Status Álbuns) | **P3** | Boa adoção TFDS em todos os 11 pares; pontualmente Colors.white/grey em StatusFormDialog, TipoAtividadeFormDialog e SegmentoFormDialog |
| `UI-CONF-003` | Configurações & Cadastros | Clusterização de Ativos | **P3** | 0 TFDS; 20 Colors.* hardcoded (white/grey/black) |
| `UI-SHARED-003` | Componentes Compartilhados | FilterBar (Barra de Filtros Atividades/Equipes/Frota) | **P1** | 13 hex + 41 Colors.*; depende do MultiSelectFilterDialog legado (0 Dark Mode) |
| `UI-SHARED-004` | Componentes Compartilhados | SyncStatusWidget (Indicador Offline/Sync) | **P2** | 0 TFDS; Colors.grey[200/800], blue[100/800], orange[100/800] hardcoded |
| `UI-SHARED-005` | Componentes Compartilhados | MultiSelectFilterDialog (Seletor Multi-Filtro Global) | **P0** | 0 TFDS; 0 Dark Mode; 3 hex + 7 Colors.* hardcoded em 12 telas críticas |
| `UI-SHARED-006` | Componentes Compartilhados | Seletores de Entidades SAP/Operação (Tarefa, Nota, Ordem, SI, AT, Tag) | **P1** | 0 TFDS e 0 Dark Mode nos 6 seletores (~6.400L somadas) |
| `UI-SHARED-007` | Componentes Compartilhados | Tooltips Customizados (TaskFlowTooltip / CalendarMarkerTooltip) | **P2** | 0 TFDS; 24 hex + 11 Colors.*; 0 Dark Mode |
| `UI-LEG-001` | Módulos Root & Legados | Telas Root da Sidebar (Dashboard Geral, Documento Legado, Lista Avançada, Gráficos, Avançar, Alertas, Histórico, Checklist, Custos) | **P3** | DocumentsView (índice 5) duplica DocumentsPage (índice 24) com Colors.white hardcoded; PlanningView 0 TFDS/Dark Mode |

## Categoria B — Problemas de Usabilidade

| ID | Módulo | Interface | Prio | Descrição Comprovada |
|---|---|---|---|---|
| `UI-AUTH-002` | Shell & Autenticação | Shell Principal (Sidebar + HeaderBar + Drawer) | **P2** | Modo Apoios não aparece no seletor do HeaderBar desktop; Tema/Densidade só em Configurações |
| `UI-ATIV-010` | Atividades | Formulário de Tarefa (Criar / Editar) | **P0** | Baixa responsividade em telas < 1366px |
| `UI-APOIO-001` | Apoios Operacionais | Central de Apoios Operacionais (5 abas + Painel Detalhe) | **P2** | Sem acesso direto no HeaderBar desktop |
| `UI-TFDS-002` | Design System (TFDS) | Galeria Interna do Design System (/debug/design-system) | **P3** | Faltam seções dedicadas para TFDropdown, TFMultiSelectFilterField, TFFormDialog e os 2 date pickers |
| `UI-TFDS-004` | Design System (TFDS) | Componentes de Formulário (TFFormDialog, TFTextField, TFDropdown, TFSwitch, TFMultiSelectFilterField) | **P2** | TFSwitch (8) e TFMultiSelectFilterField (7) com baixa adoção frente aos equivalentes nativos |

## Categoria C — Problemas de Interpretação Gerencial

| ID | Módulo | Interface | Prio | Descrição Comprovada |
|---|---|---|---|---|
| `UI-FROTA-001` | Frota | Programação de Frota (Tabela + Gantt) | **P3** | Pendente captura DEV com atividades reais vinculadas a veículos |
| `UI-SAP-002` | Notas SAP | Planejamento Macro & Carteira / Backlog | **P1** | Alta densidade gerencial sem padronização com Dashboards consolidados |

## Categoria D — Problemas Funcionais (Decisão Separada)

| ID | Módulo | Interface | Prio | Descrição Comprovada |
|---|---|---|---|---|
| `UI-AUTH-003` | Shell & Autenticação | Atalhos Iniciais Mobile | **P2** | Botão Configurações no footer/atalhos sem guarda de canEditTasks |
| `UI-AT-001` | Autorizações de Trabalho (AT) | AT — Tabela, Cards (4 zonas / 3 grupos) e Modal (2 colunas) | **P4** | Decisão funcional futura (fora do escopo visual): se filtro Abertas deve excluir status_usuario CONC/CANC no backend |
| `UI-AT-002` | Autorizações de Trabalho (AT) | AT — Calendário e Dashboard | **P4** | Saneamento futuro de trim() na importação CSV para status_usuario |
| `UI-DOC-001` | Documentos | Gestão de Documentos (Feature Nova — Lista, Detalhe, Upload, Status) | **P3** | Coexiste com DocumentsView legado no índice 5 |

## Categoria E — Problemas Arquiteturais e Dívida Técnica

| ID | Módulo | Interface | Prio | Descrição Comprovada |
|---|---|---|---|---|
| `UI-AUTH-001` | Shell & Autenticação | Tela de Login | **P3** | Não consome TaskFlowThemeExtension |
| `UI-ATIV-001` | Atividades | Programação — Tabela + Gantt (Split Desktop) | **P4** | Arquivo extenso (5.842L) |
| `UI-ATIV-002` | Atividades | Tabela de Atividades (Mobile / Fallback) | **P1** | 4.285L com duplicação de modais SAP |
| `UI-ATIV-003` | Atividades | Gantt Isolado (Mobile / Fallback) | **P1** | 5.328L; diverge visualmente do ActivityGanttView (GANTT-H06) |
| `UI-ATIV-004` | Atividades | Calendário de Manutenção | **P1** | 3.149L duplicando 6 modais SAP/Imagens/Dia |
| `UI-ATIV-005` | Atividades | Feed / Cards de Atividades | **P1** | 3.345L duplicando modais de Notas/Ordens/ATs/SIs/Imagens |
| `UI-ATIV-010` | Atividades | Formulário de Tarefa (Criar / Editar) | **P0** | Centraliza 9 módulos consumidores |
| `UI-HORAS-001` | Gestão de Horas | Metas e Painel Gerencial de Horas | **P3** | 5.643L monolítico; arquivos .bak/.bak2 soltos na pasta |
| `UI-SAP-002` | Notas SAP | Planejamento Macro & Carteira / Backlog | **P1** | 4.321L monolítico |
| `UI-SAP-006` | Notas SAP | Workspace de Análise Técnica de Notas (7 abas + 23 subcomponentes) | **P1** | 23 arquivos em nota_workspace/ com adoção heterogênea do TFDS |
| `UI-APOIO-001` | Apoios Operacionais | Central de Apoios Operacionais (5 abas + Painel Detalhe) | **P2** | 2.599L |
| `UI-CHAT-001` | Comunicação & Chat | Chat Bidirecional (Comunidades, Grupos e Mensagens) | **P1** | chat_screen.dart monolítico (4.725L); integração crítica com Telegram |
| `UI-ALBUM-001` | Álbuns de Mídia | Galeria, Detalhe, Upload e Editor de Anotações de Álbuns | **P2** | upload_page.dart com 1.210L |
| `UI-MAPA-001` | Supressão de Vegetação & Mapas | Supressão de Vegetação (Tabela de Vãos + Modais) | **P2** | Arquivo .xlsx binário solto em lib/widgets/ |
| `UI-GTD-001` | GTD | Sistema GTD (8 Abas + 43 Modais) | **P3** | Duplica TFCard e TFEmptyState (GtdCard, GtdEmptyState) |
| `UI-MBUG-001` | Melhorias e Bugs | Gestão de Melhorias, Bugs e Roadmap (2 Abas + Versões) | **P4** | melhorias_bugs_list_screen.dart com 1.128L |
| `UI-MOB-001` | Mobile V2 (Desativado) | Mobile Shell V2 (Hoje, Atividades, Feed, Mais, Ações de Campo, Agenda, Detalhe Tarefa) | **P2** | 58 arquivos desconectados da rota ativa; tema paralelo 0% integrado ao TaskFlowThemeExtension; colisão de nomes de classe (TFIconButton, TFEmptyState) e breakpoints divergentes (600px vs 768px) |
| `UI-SHARED-004` | Componentes Compartilhados | SyncStatusWidget (Indicador Offline/Sync) | **P2** | Duplica TFSyncIndicator do TFDS (usado só 1x) |
| `UI-SHARED-006` | Componentes Compartilhados | Seletores de Entidades SAP/Operação (Tarefa, Nota, Ordem, SI, AT, Tag) | **P1** | 6 implementações paralelas com padrões visuais divergentes |
| `UI-SHARED-008` | Componentes Compartilhados | ResizablePanel | **P3** | Coexiste com ActivitySplitLayout (usado nos 3 Gantts principais) |
| `UI-TFDS-001` | Design System (TFDS) | Foundations, 3 Temas (Light/Dark/AXIA) e Densidades | **P1** | showTFDateRangePicker e showTFPeriodoPicker não exportados no barrel; 43,7% de adoção nos arquivos de produto; 50,2% ainda têm cores hardcoded |
| `UI-LEG-001` | Módulos Root & Legados | Telas Root da Sidebar (Dashboard Geral, Documento Legado, Lista Avançada, Gráficos, Avançar, Alertas, Histórico, Checklist, Custos) | **P3** | 9 telas restritas a isRoot sem validação visual ao vivo |
| `UI-LEG-002` | Módulos Root & Legados | Telas Órfãs / Sem Rota Ativa (BaseConfigListView, FeriadosView, TeamManagementView, FleetManagementView, GanttChartEnhanced) | **P4** | 5 arquivos de tela substituídos por novas implementações (FeriadoListView, TeamScheduleView, FleetScheduleView, ActivityGanttView) |

## Categoria F — Oportunidades de Novas Funcionalidades

- *Nenhum item registrado nesta categoria no censo atual.*
