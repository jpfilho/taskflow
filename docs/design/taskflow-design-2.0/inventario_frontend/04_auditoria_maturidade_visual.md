# 04 — Auditoria de Maturidade Visual (Revisada — Seção 11)

**Regra estrita aplicada:** Notas conclusivas (`1` a `5`) são atribuídas **exclusivamente** a interfaces com **Avaliação Visual Real Comprovada** em Chrome DEV. Interfaces auditadas apenas por código recebem **`Sem nota conclusiva`** acompanhada de um indicador estático de dívida técnica (`Crítico`, `Alta dívida`, `Atenção / Parcial`, `Boa aderência TFDS`).

## 1. Resumo das Interfaces Individuais (N = 128; 114 Ativas)

- **Avaliadas visualmente (nota conclusiva):** **23** (`16` Nota 5 plenas · `7` Nota 4 com ressalvas)
- **Auditadas somente por código (sem nota conclusiva):** **99**
- **Ausência de evidência / Ocultas:** **9** | **Legadas/Órfãs:** **5**

## 2. Revisão Individual das Interfaces com Avaliação Visual Comprovada

| ID | Módulo | Interface | Nota Visual | Checkpoint | Evidência Real Associada | Ressalvas / Escopo Exato |
|---|---|---|---:|---|---|---|
| `UI-AUTH-002` | Shell & Autenticação | Shell Principal (Sidebar + HeaderBar + Drawer) | **4** | `b61cb30` | `atividades_h05_h06/1920_h06.png` | [A] HeaderBar mantém 44 Colors.* e suporte parcial a Dark Mode; [B] Modo Apoios não aparece no seletor do HeaderBar desktop; Tema/Densidade só em Configurações |
| `UI-ATIV-001` | Atividades | Programação — Tabela + Gantt (Split Desktop) | **5** | `b61cb30` | `atividades_h05_h06/1920_h06.png` | [A] 3 submodais internos SAP (Ordens/ATs/SIs) ainda em Dialog legado; [E] Arquivo extenso (5.842L) |
| `UI-EQUIPE-001` | Equipes | Programação de Equipes (Tabela + Gantt) | **4** | `68564aa` | `equipes_frota/depois/equipes_depois_1920_light.png` | [A] Contraste do título do mês no Dark Mode; 2 modais internos (_ExecutorDetailsModal, _ExecutorTasksModal) sem TFDS e 0 Dark Mode |
| `UI-FROTA-001` | Frota | Programação de Frota (Tabela + Gantt) | **4** | `64e2a4d` | `equipes_frota/depois/frota_depois_1920_light.png` | [A] 2 modais internos (_FleetDetailsModal, _FleetTasksModal) sem TFDS e 0 Dark Mode; pequena diferença no marcador Hoje vs Atividades/Equipes; [C] Pendente captura DEV com atividades reais vinculadas a veículos |
| `UI-HORAS-001` | Gestão de Horas | Metas e Painel Gerencial de Horas | **5** | `974d1f6` | `gestao_horas/r2/horas_metas_r2_1920_light.png` | [A] Modais internos de ordens por empregado e MultiSelectFilterDialog ainda fora de TFModalDialog; [E] 5.643L monolítico; arquivos .bak/.bak2 soltos na pasta |
| `UI-HORAS-002` | Gestão de Horas | Tabela de Horas SAP (IW47) | **4** | `c876e4b` | `gestao_horas/r2/horas_iw47_dados_1920_light.png` | [A] Modal _mostrarDetalhesHora usa Dialog cru em vez de TFModalDialog |
| `UI-HORAS-001.01` | Gestão de Horas | Aba Horas Extras (HorasMetasView) | **5** | `974d1f6` | `gestao_horas/r2/horas_extras_r2_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-HORAS-003.01` | Gestão de Horas | Aba Confirmações IW41 (Tabela + Cards Mobile) | **5** | `974d1f6` | `gestao_horas/r2/confirmacao_r2_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-HORAS-003.02` | Gestão de Horas | Aba SAP Tabela IW41 (ConfirmacaoSapView) | **4** | `c876e4b` | `gestao_horas/r2/horas_iw47_r2_1920_light.png` | [A] Usa MultiSelectFilterDialog legado |
| `UI-SAP-001.01` | Notas SAP | Notas SAP — Visualização Tabela | **5** | `9446305` | `sap_evolucao/final/notas_final_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-SAP-001.02` | Notas SAP | Notas SAP — Visualização Cards & Modais Inline | **4** | `9446305` | `sap_evolucao/final/notas_final_1920_dark.png` | [A] Cards e modal podem herdar futuramente o padrão 4 zonas / 2 colunas de AT R2 |
| `UI-SAP-008.01` | Ordens SAP | Ordens SAP — Visualização Tabela | **5** | `9446305` | `sap_evolucao/final/ordens_final_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-SAP-008.02` | Ordens SAP | Ordens SAP — Visualização Cards, Importação CSV e Modais Inline | **4** | `9446305` | `sap_evolucao/final/ordens_final_1920_dark.png` | [A] AlertDialog inline de detalhes/vinculações |
| `UI-SI-001.01` | Solicitações de Intervenção (SI) | SI — Tabela Full-Width | **5** | `7d9d92f` | `si/r2/si_tabela_r2_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-SI-001.02` | Solicitações de Intervenção (SI) | SI — Cards (Recolhidos e Expandido) | **5** | `7d9d92f` | `si/r2/si_cards_r2_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-SI-001.03` | Solicitações de Intervenção (SI) | SI — Modal de Detalhes (_mostrarDetalhesSI) | **5** | `7d9d92f` | `si/r2/si_modal_r2_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-SI-002.01` | Solicitações de Intervenção (SI) | SI — Calendário Mensal | **5** | `7d9d92f` | `si/r2/si_calendario_r2_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-SI-002.02` | Solicitações de Intervenção (SI) | SI — Dashboard Gerencial | **5** | `7d9d92f` | `si/r2/si_dashboard_r2_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-AT-001.01` | Autorizações de Trabalho (AT) | AT — Tabela Full-Width (11 colunas) | **5** | `bacdd94` | `at/r2/at_r2_tabela_programadas_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-AT-001.02` | Autorizações de Trabalho (AT) | AT — Cards (4 Zonas Horizontais + 3 Grupos Expandido) | **5** | `bacdd94` | `at/r2/at_r2_cards_expandido_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-AT-001.03` | Autorizações de Trabalho (AT) | AT — Modal de Detalhes Responsivo (740px, 2 colunas) | **5** | `bacdd94` | `at/r2/at_r2_modal_1920_light.png` | Aprovada sem pendências visuais. |
| `UI-AT-002.01` | Autorizações de Trabalho (AT) | AT — Calendário Mensal (Dark Mode corrigido) | **5** | `6ccef12` | `at/depois/at_calendario_depois_1920_dark.png` | Aprovada sem pendências visuais. |
| `UI-AT-002.02` | Autorizações de Trabalho (AT) | AT — Dashboard Gerencial (CRSI Unificado) | **5** | `bacdd94` | `at/r2/at_r2_dashboard_1920_light.png` | Aprovada sem pendências visuais. |