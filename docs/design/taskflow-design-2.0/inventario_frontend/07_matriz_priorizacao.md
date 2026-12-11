# 07 — Matriz de Priorização (P0–P4)

**Critérios:** impacto operacional/gerencial, gravidade comprovada (especialmente quebra de Dark Mode e uso transversal), quantidade de módulos consumidores, esforço relativo (`P`/`M`/`G`/`GG`) e risco de regressão.

## P0 — Crítico — Maior alavancagem transversal ou gargalo operacional diário (2 itens)

| ID | Módulo | Interface | Nota | Esforço | Risco | Próxima Ação |
|---|---|---|---:|---|---|---|
| `UI-ATIV-010` | Atividades | Formulário de Tarefa (Criar / Editar) | 1 | GG | Alto | Prioridade máxima na Frente de Formulários: Dark Mode, responsividade e padronização TFDS incremental. |
| `UI-SHARED-005` | Componentes Compartilhados | MultiSelectFilterDialog (Seletor Multi-Filtro Global) | 1 | P | Médio | Vitória rápida de maior alavancagem: migrar para TFModalDialog/TFColors beneficia 12 módulos imediatamente. |

## P1 — Alto Impacto — Telas centrais de operação, gestão ou comunicação com forte dívida visual (13 itens)

| ID | Módulo | Interface | Nota | Esforço | Risco | Próxima Ação |
|---|---|---|---:|---|---|---|
| `UI-ATIV-002` | Atividades | Tabela de Atividades (Mobile / Fallback) | 3 | G | Alto | Aplicar suporte Dark Mode e unificar os 10 modais de vínculos SAP. |
| `UI-ATIV-003` | Atividades | Gantt Isolado (Mobile / Fallback) | 2 | G | Alto | Alinhar estilo visual ao padrão GANTT-H06 e corrigir Dark Mode. |
| `UI-ATIV-004` | Atividades | Calendário de Manutenção | 1 | G | Médio | Evoluir para o padrão consolidado dos Calendários SI/AT com Dark Mode e TFDS. |
| `UI-ATIV-005` | Atividades | Feed / Cards de Atividades | 1 | G | Médio | Modernizar cards no padrão horizontal/responsivo de SI/AT e corrigir Dark Mode. |
| `UI-ATIV-011` | Atividades | Modal de Detalhamento da Tarefa | 3 | G | Médio | Corrigir Dark Mode e padronizar seções embutidas (Anexos, Notas SAP, Ordens/ATs/SIs). |
| `UI-SAP-002` | Notas SAP | Planejamento Macro & Carteira / Backlog | 2 | G | Médio | Frente Gerencial prioritária: migrar tokens TFDS, Dark Mode e hierarquia de KPIs. |
| `UI-SAP-003` | Notas SAP | Painel de Capacidade & Balanceamento (What-If) | 2 | M | Médio | Evoluir em conjunto com Planejamento Macro preservando simulação What-If. |
| `UI-SAP-006` | Notas SAP | Workspace de Análise Técnica de Notas (7 abas + 23 subcomponentes) | 2 | GG | Alto | Evolução dedicada após Planejamento Macro: unificar tokens TFDS nas 7 abas e visualizadores. |
| `UI-CHAT-001` | Comunicação & Chat | Chat Bidirecional (Comunidades, Grupos e Mensagens) | 1 | GG | Alto | Modernizar tokens de superfície/contraste e Dark Mode sem tocar em webhooks/regras Telegram. |
| `UI-CONF-001` | Configurações & Cadastros | Hub de Configurações (Tema, Densidade, Cores e 20 Cadastros) | 1 | M | Baixo | Migrar ConfiguracaoView e ColorPickerDialog para TFCard/TFColors com prioridade alta. |
| `UI-SHARED-003` | Componentes Compartilhados | FilterBar (Barra de Filtros Atividades/Equipes/Frota) | 4 | P | Médio | Migrar MultiSelectFilterDialog para beneficiar todos os consumidores. |
| `UI-SHARED-006` | Componentes Compartilhados | Seletores de Entidades SAP/Operação (Tarefa, Nota, Ordem, SI, AT, Tag) | 1 | G | Médio | Padronizar shell de seletor com TFModalDialog + TFTextField + TFColors. |
| `UI-TFDS-001` | Design System (TFDS) | Foundations, 3 Temas (Light/Dark/AXIA) e Densidades | 4 | P | Médio | Exportar pickers no barrel e usar TFDS como padrão obrigatório em todas as frentes. |

## P2 — Relevante — Visualizações secundárias, formulários, calendários e dashboards pendentes (25 itens)

| ID | Módulo | Interface | Nota | Esforço | Risco | Próxima Ação |
|---|---|---|---:|---|---|---|
| `UI-AUTH-002` | Shell & Autenticação | Shell Principal (Sidebar + HeaderBar + Drawer) | 4 | M | Alto | Migrar HeaderBar para 100% TFDS e revisar exposição do modo Apoios no desktop. |
| `UI-AUTH-003` | Shell & Autenticação | Atalhos Iniciais Mobile | 3 | P | Baixo | Validar visualmente em mobile real e alinhar permissão de Configurações. |
| `UI-AUTH-004` | Shell & Autenticação | Meu Perfil do Usuário | 2 | P | Baixo | Migrar para TFCard/TFColors garantindo compatibilidade Dark/AXIA. |
| `UI-ATIV-006` | Atividades | Planner / Kanban de Atividades | 2 | M | Baixo | Migrar para TFCard/TFColors com colunas responsivas e suporte Dark Mode. |
| `UI-ATIV-007` | Atividades | Dashboard de Atividades | 3 | M | Baixo | Validar ao vivo nos 3 temas e harmonizar com padrão gerencial consolidado. |
| `UI-ATIV-012` | Atividades | Seção de Anexos da Tarefa | 2 | P | Baixo | Migrar para TFCard/TFColors. |
| `UI-ATIV-013` | Atividades | Seção de Notas SAP na Tarefa | 2 | M | Baixo | Migrar para TFCard/TFColors. |
| `UI-ATIV-014` | Atividades | Modais de Aceite de Conflito | 2 | P | Baixo | Migrar para TFModalDialog. |
| `UI-HORAS-004` | Gestão de Horas | Formulário de Confirmação IW41 | 3 | M | Baixo | Migrar para TFFormDialog com suporte completo aos 3 temas. |
| `UI-SAP-004` | Notas SAP | Calendário de Notas SAP | 2 | M | Baixo | Padronizar com o modelo consolidado dos Calendários SI/AT. |
| `UI-SAP-005` | Notas SAP | Dashboard de Notas SAP (+ Seção Análise Técnica) | 3 | M | Baixo | Harmonizar KPIs, contexto do universo e Dark Mode ao padrão de SI/AT. |
| `UI-SAP-007` | Notas SAP | Modal de Previsão (Individual e Lote) | 2 | P | Baixo | Migrar para TFFormDialog em conjunto com Planejamento Macro. |
| `UI-SAP-009` | Ordens SAP | Ordens SAP — Visão Mês a Mês | 2 | M | Baixo | Harmonizar cabeçalhos, cores e Dark Mode ao padrão consolidado de Ordens SAP. |
| `UI-SAP-010` | Ordens SAP | Ordens SAP — Calendário | 2 | P | Baixo | Padronizar com o modelo dos Calendários SI/AT. |
| `UI-SAP-011` | Ordens SAP | Ordens SAP — Dashboard | 3 | P | Baixo | Alinhar KPIs full-width, faixa de contexto e Dark Mode ao padrão de SI/AT. |
| `UI-APOIO-001` | Apoios Operacionais | Central de Apoios Operacionais (5 abas + Painel Detalhe) | 4 | M | Baixo | Validar ao vivo nos 3 temas e expor acesso desktop quando aprovado. |
| `UI-APOIO-002` | Apoios Operacionais | Dashboard Gerencial de Apoios & Gantt Integrado | 4 | M | Baixo | Validar ao vivo e harmonizar divisórias do Gantt Integrado com GANTT-H06. |
| `UI-CHAT-002` | Comunicação & Chat | Chat Feedback (Formulário e Seletor Notas/Ordens) | 2 | P | Baixo | Migrar para TFDS junto à frente de Comunicação. |
| `UI-NOTIF-002` | Notificações & Alertas | Painel de Alertas/Warnings de Tarefas (W1–W5) | 3 | P | Baixo | Alinhar painel de detalhes ao tema escuro/TFDS preservando cores semânticas W1–W5. |
| `UI-ALBUM-001` | Álbuns de Mídia | Galeria, Detalhe, Upload e Editor de Anotações de Álbuns | 3 | M | Baixo | Padronizar status_badge com TFStatusBadge e validar Dark Mode na galeria/upload. |
| `UI-MAPA-001` | Supressão de Vegetação & Mapas | Supressão de Vegetação (Tabela de Vãos + Modais) | 1 | G | Médio | Aplicar SapTableStyle (navy, GANTT-H06, full-width, Dark Mode) e TFFormDialog nos modais. |
| `UI-MOB-001` | Mobile V2 (Desativado) | Mobile Shell V2 (Hoje, Atividades, Feed, Mais, Ações de Campo, Agenda, Detalhe Tarefa) | Sem nota | GG | Alto | Decisão arquitetural necessária: unificar tokens de lib/mobile/ com TFDS antes de ativar, ou manter experiência responsiva única. |
| `UI-SHARED-004` | Componentes Compartilhados | SyncStatusWidget (Indicador Offline/Sync) | 2 | P | Baixo | Consolidar com TFSyncIndicator do TFDS. |
| `UI-SHARED-007` | Componentes Compartilhados | Tooltips Customizados (TaskFlowTooltip / CalendarMarkerTooltip) | 2 | P | Baixo | Migrar cores para tokens TFDS. |
| `UI-TFDS-004` | Design System (TFDS) | Componentes de Formulário (TFFormDialog, TFTextField, TFDropdown, TFSwitch, TFMultiSelectFilterField) | 4 | P | Baixo | Adotar como base na Frente de Formulários e Filtros. |

## P3 — Refinamentos Menores — Módulos condicionais, telas secundárias e acabamentos pontuais (21 itens)

| ID | Módulo | Interface | Nota | Esforço | Risco | Próxima Ação |
|---|---|---|---:|---|---|---|
| `UI-AUTH-001` | Shell & Autenticação | Tela de Login | 3 | P | Médio | Migrar tokens locais para TFDS preservando identidade corporativa e login Azure. |
| `UI-AUTH-005` | Shell & Autenticação | QR Code Instalar no Celular | 2 | P | Baixo | Migrar para TFModalDialog. |
| `UI-AUTH-006` | Shell & Autenticação | Modal Exportar Programação (Sidebar) | 3 | P | Baixo | Padronizar com TFModalDialog. |
| `UI-ATIV-008` | Atividades | Relatório de Impressão (PDF / Excel) | 2 | P | Baixo | Harmonizar toolbar com TFDS preservando área de impressão limpa (papel branco). |
| `UI-ATIV-009` | Atividades | Calendário Horário (Hourly) | 2 | P | Baixo | Avaliar uso real; se mantido, migrar cores para TFDS. |
| `UI-ATIV-015` | Atividades | Regras de Ordenação e Seletor de Colunas | 4 | P | Baixo | Validar visualmente em Dark Mode. |
| `UI-EQUIPE-001` | Equipes | Programação de Equipes (Tabela + Gantt) | 4 | P | Baixo | Ajustar contraste do mês no Dark Mode e migrar os 2 modais internos. |
| `UI-EQUIPE-002` | Equipes | Cadastro de Equipes (Lista + Form) | 4 | P | Baixo | Remover cores hardcoded nos chips de membros do EquipeFormDialog. |
| `UI-FROTA-001` | Frota | Programação de Frota (Tabela + Gantt) | 4 | P | Baixo | Migrar os 2 modais internos e validar com veículos alocados em DEV. |
| `UI-HORAS-001` | Gestão de Horas | Metas e Painel Gerencial de Horas | 5 | P | Baixo | Preservar tela principal; migrar MultiSelectFilterDialog na Frente 1. |
| `UI-HORAS-002` | Gestão de Horas | Tabela de Horas SAP (IW47) | 4 | P | Baixo | Padronizar _mostrarDetalhesHora com TFModalDialog. |
| `UI-APOIO-003` | Apoios Operacionais | Modais de Apoio (Solicitar, Vincular, Mensagens, Reauth) e Cadastro Tipos | 4 | P | Baixo | Incluir na auditoria visual ao vivo. |
| `UI-DOC-001` | Documentos | Gestão de Documentos (Feature Nova — Lista, Detalhe, Upload, Status) | 4 | P | Baixo | Migrar filter_bar_documents.dart e avaliar consolidação com o índice 5 legado. |
| `UI-MAPA-002` | Supressão de Vegetação & Mapas | Linhas de Transmissão & Visualizador KMZ/KML | 2 | M | Baixo | Padronizar barras de ferramentas e modais com TFDS mantendo FlutterMap. |
| `UI-GTD-001` | GTD | Sistema GTD (8 Abas + 43 Modais) | 2 | G | Baixo | Substituir GtdCard/GtdEmptyState por TFCard/TFEmptyState e aplicar tokens TFDS. |
| `UI-IA-001` | Assistentes IA (Oculto) | Assistentes IA (Lista, Editor de Prompts, Teste, Histórico) | 1 | M | Baixo | Migrar para TFDS antes de eventualmente reabilitar no menu. |
| `UI-CONF-002` | Configurações & Cadastros | Cadastros Corporativos TFDS (Regionais, Divisões, Locais, Empresas, Segmentos, Centros Trab., Feriados, Status, Tipos Ativ., Regras Prazo, Status Álbuns) | 4 | P | Baixo | Corrigir cores residuais nos 3 FormDialogs e validar Dark Mode. |
| `UI-CONF-003` | Configurações & Cadastros | Clusterização de Ativos | 2 | P | Baixo | Migrar para TFDS. |
| `UI-SHARED-008` | Componentes Compartilhados | ResizablePanel | 3 | P | Baixo | Avaliar alinhamento visual do divisor com ActivitySplitLayout. |
| `UI-TFDS-002` | Design System (TFDS) | Galeria Interna do Design System (/debug/design-system) | 4 | P | Baixo | Completar seções faltantes na galeria interna. |
| `UI-LEG-001` | Módulos Root & Legados | Telas Root da Sidebar (Dashboard Geral, Documento Legado, Lista Avançada, Gráficos, Avançar, Alertas, Histórico, Checklist, Custos) | 2 | G | Baixo | Decisão gerencial: definir quais módulos isRoot continuam no produto e quais são candidatos à descontinuação. |

## P4 — Preservar — Interfaces já consolidadas (Nota 5) ou com ótima aderência TFDS (Nota 4) (18 itens)

| ID | Módulo | Interface | Nota | Esforço | Risco | Próxima Ação |
|---|---|---|---:|---|---|---|
| `UI-ATIV-001` | Atividades | Programação — Tabela + Gantt (Split Desktop) | 5 | P | Médio | Preservar; migrar apenas os 3 submodais SAP internos na Frente de Modais. |
| `UI-EQUIPE-003` | Equipes | Cadastro de Executores e Funções (Listas + Forms) | 4 | P | Baixo | Preservar; validar visualmente em Dark Mode na auditoria transversal. |
| `UI-FROTA-002` | Frota | Cadastro de Frota (Lista + Form) | 4 | P | Baixo | Preservar. |
| `UI-HORAS-003` | Gestão de Horas | Confirmação de Ordens (IW41 — Confirmações e SAP) | 5 | P | Baixo | Preservar; beneficia-se automaticamente ao evoluir MultiSelectFilterDialog. |
| `UI-SAP-001` | Notas SAP | Notas SAP — Tabela e Cards | 5 | P | Baixo | Preservar; beneficia-se das melhorias transversais de filtros/modais. |
| `UI-SAP-008` | Ordens SAP | Ordens SAP — Tabela e Cards | 5 | P | Baixo | Preservar. |
| `UI-SI-001` | Solicitações de Intervenção (SI) | SI — Tabela, Cards e Modal de Detalhes | 5 | P | Baixo | Aprovada pelo usuário e encerrada. |
| `UI-SI-002` | Solicitações de Intervenção (SI) | SI — Calendário e Dashboard | 5 | P | Baixo | Aprovada pelo usuário e encerrada. |
| `UI-AT-001` | Autorizações de Trabalho (AT) | AT — Tabela, Cards (4 zonas / 3 grupos) e Modal (2 colunas) | 5 | P | Baixo | Aprovada pelo usuário e encerrada. |
| `UI-AT-002` | Autorizações de Trabalho (AT) | AT — Calendário e Dashboard | 5 | P | Baixo | Aprovada pelo usuário e encerrada. |
| `UI-NOTIF-001` | Notificações & Alertas | Painel e Preferências de Notificações | 4 | P | Baixo | Validar visualmente ao vivo e preservar. |
| `UI-MBUG-001` | Melhorias e Bugs | Gestão de Melhorias, Bugs e Roadmap (2 Abas + Versões) | 4 | P | Baixo | Validar visualmente ao vivo e preservar. |
| `UI-DEM-001` | Demandas (Oculto) | Gestão de Demandas (Lista, Detalhe, Formulário) | 4 | P | Baixo | Preservar; validar visualmente se/quando reabilitado no menu. |
| `UI-PROJ-001` | Projetos (Oculto) | Projetos & Cronograma WBS/Gantt (4 Abas + 4 Forms) | 4 | P | Baixo | Preservar; validar visualmente se/quando reabilitado no menu. |
| `UI-SHARED-001` | Componentes Compartilhados | SapTableStyle (Estilo Unificado SAP/Horas/SI/AT) | 5 | P | Médio | Preservar e reutilizar em Supressão de Vegetação e novas tabelas. |
| `UI-SHARED-002` | Componentes Compartilhados | ActivityTableStyle & ActivitySplitLayout | 5 | P | Médio | Preservar como padrão oficial de Gantts. |
| `UI-TFDS-003` | Design System (TFDS) | Componentes de Modal, Estados e Navegação (TFModalDialog, TFEmptyState, TFLoading, TFPageHeader) | 5 | P | Baixo | Preservar e expandir adoção em telas legadas. |
| `UI-LEG-002` | Módulos Root & Legados | Telas Órfãs / Sem Rota Ativa (BaseConfigListView, FeriadosView, TeamManagementView, FleetManagementView, GanttChartEnhanced) | Sem nota | P | Baixo | Proposta somente: avaliar remoção segura em etapa futura de limpeza de código. |
