# 17 — Evolução Visual e Experiência Gerencial: Módulo de Gestão de Horas

**Branch:** `exp/atividades-visual-evolution` (worktree `task2026_exp_atividades`)  
**Data:** 10/12/2026  
**Escopo:** `HorasMetasView`, `HorasSAPView` (IW47) e `ConfirmacaoOrdensView` (IW41)  
**Ambiente validado:** DEV (Flutter Web `build/web_exp`, porta local `127.0.0.1:8780`) — **Produção intacta**.

---

## 1. Resumo Executivo

A evolução visual do módulo de **Gestão de Horas** aplicou integralmente os padrões consolidados do TaskFlow (Atividades, Notas SAP, Ordens SAP, Equipes e Frota) diretamente nas interfaces reais em Flutter, **sem alterar nenhuma fórmula, meta, classificação de Custeio/Investimento ou regra de confirmação SAP (IW41/IW47)**.

### Principais entregas comprovadas visualmente
1. **Correção completa do Tema Escuro (Dark Mode):** `HorasMetasView` e `ConfirmacaoOrdensView` substituíram superfícies hardcoded (`Colors.white`, `Colors.grey[50]`, `Colors.black87`) por tokens semânticos TFDS (`context.tfColors`), eliminando textos brancos invisíveis em fundos brancos nos cards, filtros, abas, gráficos e tabela.
2. **Eliminação da poluição visual no gráfico anual ("Acumulado no ano + Mês a mês"):** substituídas as 48 pílulas sobrepostas (4 por mês × 12 meses) por rótulos limpos de encerramento de série (`Meta: ... h` e `Aloc.: ... h`), mantendo tooltips interativos completos por mês ao passar o mouse.
3. **Padronização das tabelas via `SapTableStyle`:** cabeçalho navy corporativo (`#1E3A5F` / `#1E293B`), divisórias horizontais nítidas (`GANTT-H06`), alinhamento numérico (`numeric: true`) nas colunas de horas, hover suave e paginação compacta de `36px` (`compactPaginationBar`) em `HorasSAPView` e `ConfirmacaoOrdensView`.
4. **Clareza semântica nos estados SAP IW41:** adição de `TFStatusBadge` compacto na coluna `Status` de `ConfirmacaoOrdensView` destacando imediatamente `SAP_OK` (verde), `SAP_E` / `SCRIPT_E` (vermelho), `SAP_W` (âmbar) e `SAP_I` (azul) ao lado da mensagem integral do SAP com tooltip.
5. **Filtros `ADD-02B2` sem truncamento:** `ANO`, `MÊS`, `STATUS` e `EMPREGADOS` com bordas semânticas, estado ativo destacado e eliminação do truncamento `"Todos o..."` → `"Todos"`.
6. **Densidade operacional ampliada:** redução controlada da altura das linhas em `_buildTabelaCompacta` (de 56–72px para 46–58px), elevando de **5 para 7 colaboradores** visíveis já no primeiro viewport em `1920×1080` (e **17 linhas** no scroll) sem perder nenhuma coluna ou informação.

---

## 2. Mapa de Regras de Negócio e Indicadores (Preservados 100%)

Nenhuma fórmula ou classificação foi alterada. Referência auditada no código real:

| Indicador / Conceito | Origem no Código | Definição Preservada |
|---|---|---|
| **Horas Meta (Possíveis)** | `HorasMetasView` / `HorasService` | Dias úteis do período × jornada diária por colaborador ativo (considerando feriados, férias e afastamentos conforme base). |
| **Horas Programadas** | `HorasEmpregadoMes.horasProgramadas` | Horas planejadas nas atividades/ordens alocadas ao colaborador (quebradas em Custeio e Investimento). |
| **Horas Alocadas / Apontadas** | `HorasEmpregadoMes.horasApontadas` | Horas efetivamente lançadas/importadas do SAP (IW47) no período. |
| **Horas Pendentes (Gap)** | `(metaTotal - horasAlocadas).clamp(0, ∞)` | Diferença positiva entre meta e realizado no escopo (Ano ou Mês selecionado). |
| **Custeio vs Investimento** | `horasCusteio` / `horasInvestimento` | Classificação por tipo de ordem (ex.: ordens `PROJ` / investimentos vs manutenção de custeio), preservando cores laranja (Custeio) e roxo (Investimento). |
| **HCOOM / HHE050 / HHE100** | `HorasEmpregadoMes` | Horas comuns (sem extras) e horas extras 50% e 100%, quebradas por Custeio/Investimento. |
| **Status de Meta Individual** | `_buildTabelaCompacta` | `Meta Atingida` (≥ 100%), `Em Risco` (75%–99%), `Abaixo da Meta` (< 75%), `Não alocou nada ainda` (0h). |
| **Estados IW41 (SAP)** | `ConfirmacaoOrdensView` | `SAP_OK` (sucesso), `SAP_E` (erro SAP), `SCRIPT_E` (erro script), `SAP_W` (aviso), `SAP_I` (info) — sem reprocessamento automático nem alteração de fluxo. |

---

## 3. Auditoria sob a Perspectiva do Gestor

| Pergunta Gerencial | Respondida na Tela Atual? | Onde Visualizar |
|---|---|---|
| 1. Quantas horas foram programadas / realizadas / pendentes? | Sim | Cards `RESUMO DE ALOCAÇÃO` (Ano e Mês) + coluna `Gráficos` e `Programado`/`Alocado` na tabela. |
| 2. Qual o percentual de Investimento vs Custeio? | Sim | Donut de Investimento (%) nos cards superiores + detalhe em horas (`Investimento` / `Custeio`). |
| 3. Qual o ritmo diário e anual em relação à meta? | Sim | Gráfico `Horas acumuladas no mês` (esquerda) e `Acumulado no ano + Mês a mês` (direita, agora sem sobreposição). |
| 4. Quais colaboradores precisam de acompanhamento? | Sim | Tabela de colaboradores com filtro `STATUS` (`Não alocou nada ainda`, `Abaixo da Meta`, `Em Risco`) e coluna `Horas Faltantes`. |
| 5. Há erros ou pendências de confirmação no SAP (IW41)? | Sim | Tela `Confirmação de Ordens (IW41)` com badges `SAP_E`/`SAP_OK` e coluna `Confirmação` (`SIM`/`NAO`). |
| 6. Comparativo consolidado por Equipe/Divisão no topo? | Parcial (oportunidade futura) | Hoje o filtro atua por Colaborador/Ano/Mês/Status; agregação por Equipe/Divisão mapeada como evolução futura (Seção 6). |

---

## 4. Arquivos Alterados

- `lib/widgets/horas_sap_view.dart`: migração completa da tabela IW47 para `SapTableStyle`, `contextBar` com contagem/paginação, `compactPaginationBar` (36px), remoção de ~240 linhas duplicadas.
- `lib/widgets/confirmacao_ordens_view.dart`: tabela desktop migrada para `SapTableStyle` + `compactPaginationBar` + `_buildSapStatusCell` com `TFStatusBadge` semântico para `SAP_OK`/`SAP_E`/`SCRIPT_E`/`SAP_W`/`SAP_I`.
- `lib/widgets/horas_metas_view.dart`: suporte completo a Dark Mode via `context.tfColors` (cards, filtros, abas, gráficos, tabela), cabeçalho navy + divisórias `GANTT-H06`, remoção das 48 pílulas sobrepostas no gráfico anual, filtro `STATUS` sem truncamento.

---

## 5. Validação Técnica e Visual

- **`flutter analyze --no-pub`** nos 3 arquivos alterados: **0 erros** (apenas warnings/infos pré-existentes no arquivo legado `horas_metas_view.dart`; nenhum novo warning introduzido).
- **Testes automatizados (wrapper seguro `sqlite3: source: system`, sem desabilitar TLS):** **94/94 testes aprovados**, incluindo:
  - `test/features/horas_sap/horas_sap_test.dart`
  - `test/widgets/common/sap_table_style_test.dart`
  - `test/widgets/fleet_schedule_view_full_render_test.dart`
  - `test/features/notas_sap/notas_sap_view_test.dart` & `notas_sap_filtros_tarefa_test.dart`
  - `test/design_system/` (toda a suíte TFDS)
- **Build Web DEV:** `flutter build web --no-pub --no-tree-shake-icons --no-wasm-dry-run --pwa-strategy=none --dart-define=ENVIRONMENT=dev -o build/web_exp` — concluído em 33s.
- **Validação ao vivo (Chrome CDP anti-cache):** capturados e inspecionados 10 PNGs "Depois" cobrindo Light, Dark, AXIA, `1920×1080`, `1440×900`, `1366×768`, Zoom `125%`, scroll da tabela e Confirmação IW41.
- **Galeria Portátil e ZIP:**
  - `docs/design/taskflow-design-2.0/live_audit/galeria_gestao_horas_portatil.html` (5,03 MB, 24 imagens Base64, 0 URLs externas, 100% offline).
  - `docs/design/taskflow-design-2.0/live_audit/galeria_gestao_horas.zip` (3,56 MB).

---

## 6. Oportunidades Estratégicas Futuras (Sem Alterar Regras Agora)

Identificadas via `taskflow-strategic-intelligence` para avaliação posterior de produto:
1. **Visão agregada por Equipe/Divisão no topo de `HorasMetasView`:** permitir alternar entre visão individual e visão consolidada por equipe/regional para priorização gerencial rápida.
2. **Filtro rápido de pendências críticas em IW41:** chip rápido para isolar apenas registros `SAP_E` / `SCRIPT_E` ou `Confirmação = NAO` sem alterar o fluxo de envio.
3. **Destaque de desvio Programado × Alocado por ordem:** link direto da coluna `Ordens (Ver)` para conciliar horas programadas no TaskFlow vs confirmadas no SAP IW47.

---

## 7. Itens Registrados para Auditoria Final (Backlog de Polimento Global)

Conforme definido na consolidação anterior + observação visual desta rodada:
1. Validação visual de **Frota** com atividades reais vinculadas em período com alocações ativas.
2. Padronização fina do **marcador da data atual** entre os três Gantts (`ActivityGanttView`, `TeamScheduleView`, `FleetScheduleView`).
3. Contraste do **título do mês no tema escuro de Equipes**.
4. Ajuste fino de contraste no texto secundário `/ 184 Programado` / `/ 184 Alocado` na coluna `Gráficos` da tabela de `HorasMetasView` no Tema Escuro.

---

## 8. Rollback

Todas as alterações residem isoladas em commits dedicados na branch `exp/atividades-visual-evolution` (worktree `task2026_exp_atividades`). Para reverter apenas Gestão de Horas preservando Atividades, Notas/Ordens SAP, Equipes e Frota:

```bash
git revert <hash_commit_gestao_horas>
```
