# TaskFlow Design 2.0 — Frente 3A: Calendário de Notas SAP (`UI-SAP-004`)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência base:** `00edff6`  
**Escopo:** exclusivamente `lib/widgets/notas_sap_calendar_view.dart` e `test/widgets/notas_sap_calendar_view_test.dart` (**Manutenção `UI-ATIV-004`** não foi alterada).

## 1. Alterações realizadas
- **TFDS aplicado** ao cabeçalho, grade, células, dia atual (`isToday`), badges de prazo/vínculo e modal de lista do dia (`context.tfColors`, `context.tfTypography`, `SapTableStyle.enabledBorderColor`, `TFPrimitiveColors.blue600`).
- **Cabeçalho padronizado:** tooltips `Mês anterior` / `Próximo mês` e subtítulo **`Notas posicionadas pela Data de Vencimento`**.
- **Correção do filtro pai defasado:** removida a lista congelada `_notasEnriquecidas`; `sourceNotas` agora é sempre recomposta localmente de `widget.notas` + `_notaTarefaCache[n.id]` na grade e na lista do dia.
- **Correção de loop infinito de prefetch:** adicionado `Set<String> _attemptedNotaIds` para que notas sem vínculo retornado não disparem novos `setState` em loop.
- **Dependência simulável para testes:** parâmetro opcional `taskLinksLoader` e `_supabaseOrNull` defensivo (zero mudança na consulta de produção do Supabase quando `taskLinksLoader == null`).
- **Correção de overflow e 6ª semana:** `LayoutBuilder` movido para dentro do `Expanded` e `SingleChildScrollView` adicionado nas células de dia (eliminou o `RenderFlex overflow` de `9.3 px` em `1366×768` escala `1.25`).
- Preservados: `dataVencimento`, exclusão de notas sem vencimento, deduplicação por ID, semântica de prazos (`diasRestantes`) e status, vínculos com tarefas e `onNotaTap`.

## 2. Comparação Antes × Depois (Agosto/2026 — 6 semanas)
| Aspecto | Antes (`00edff6`) | Depois (Frente 3A) |
|---|---|---|
| **Cabeçalho Dark Mode** | Fundo `Colors.grey[50]`; título `Agosto 2026` **invisível** (branco/branco) | Superfície TFDS escura com contraste nítido e subtítulo semântico |
| **Células Dark Mode** | Fundo `Colors.white` hardcoded | Superfície TFDS escura com bordas `SapTableStyle` |
| **Dia 15 em `1366×768` escala `1.25`** | **`RenderFlex overflowed by 9.3 px`** (faixa vermelha/amarela) | **Zero overflow**, 3 pílulas + `+2` e 6ª semana (`30`/`31`) inteira |
| **Filtro pai após prefetch** | `_notasEnriquecidas` mantinha notas removidas | Composição local reflete remoção imediatamente na grade e no modal |

Evidências em `docs/design/taskflow-design-2.0/live_audit/frente3a_notas_calendar/{antes,depois}/`.

## 3. Validação técnica
- `flutter analyze --no-pub lib/widgets/notas_sap_calendar_view.dart` → **`No issues found!`**
- `run_flutter_test_safe.sh --dart-define=PHASE=depois test/widgets/notas_sap_calendar_view_test.dart` → **`2 / 2` aprovados** (3 temas, 6 semanas com célula inteira do dia 31, deduplicação por ID, exclusão de nota sem vencimento, modal capturado com sobreposição real, vínculo simulado via `taskLinksLoader`, remoção após filtro pai e `onNotaTap`).

## 4. Pendências (Chrome DEV)
- **Zoom real de página a 125%** no Chrome DEV e conferência com vínculos reais do Supabase (escala de texto `1.25` já validada em widget test).
- **Manutenção (`UI-ATIV-004`)** continua fora desta autorização.


## 5. Delta de fechamento (`UI-SAP-004`)
- **Separação de estados de carregamento (`_prefetchTarefasParaNotas`):**
  - `_loadedNotaIds`: consultas concluídas (resposta vazia estabiliza sem loop).
  - `_failedNotaIds`: falhas transitórias / cliente indisponível (não redisparam a cada `build()`, permitem retry previsível ao reabrir o dia com `retryFailed: true`).
  - `_inFlightLoads`: mapa de requisições em andamento — ao abrir o modal durante uma consulta pendente, aguarda `Future.wait` da requisição existente sem disparar chamada duplicada.
- **Contraste WCAG AA (≥ 4,5:1) corrigido em todos os badges de prazo/número/data (grade e modal):**
  - `diasRestantes == null` → `#475569` (`slate600`, **`7.58:1`**)
  - `diasRestantes <= 0` → `#0F172A` Light / `#334155` Dark (**`≥ 10.3:1`**)
  - `diasRestantes <= 30` → `#B91C1C` (`red700`, **`6.47:1`**)
  - `diasRestantes <= 90` → `#B45309` (`amber700`, **`5.02:1`**)
  - `diasRestantes > 90` → `#1D4ED8` (`blue700`, **`6.70:1`**)
- **Testes (`notas_sap_calendar_view_test.dart`):** **`3 / 3` aprovados**, cobrindo:
  1. 3 temas, 6 semanas, saldo disponível (`15`, `60`, `120` dias) e indisponível (`null`), modal capturado com sobreposição real.
  2. Troca de filtro do pai após prefetch, deduplicação por ID, célula inteira do dia 31 e `onNotaTap`.
  3. **Resposta vazia sem loop** (`1` chamada), **falha seguida de sucesso** ao reabrir o dia (`2` chamadas e vínculo recuperado) e **abertura do dia com consulta pendente** (`1` chamada reutilizada via `Completer`).
- **`flutter analyze --no-pub lib/widgets/notas_sap_calendar_view.dart`:** **`No issues found!`**
- **Pendências mantidas:** vínculos reais do Supabase e **zoom real de página a 125% no Chrome DEV**.
- **Fora do escopo:** **Manutenção (`UI-ATIV-004`)** continua intacta.


## 6. Aceite formal de `UI-SAP-004`
- **Decisão:** **`UI-SAP-004` (`NotasSAPCalendarView`) ACEITA — Consolidada com ressalvas**.
- **Data do aceite:** `2026-12-12`.
- **Checkpoints registrados:**
  - **`fc59fad`** — implementação visual (TFDS, subtítulo, filtro local, 6ª semana e zero overflow).
  - **`4575934`** — ajustes de carregamento (retry/in-flight) e contraste WCAG AA (≥ 4,5:1).
  - **`2d69146`** — recuperação de falha/saída síncrona (`Completer` registrado em `_inFlightLoads` antes de `_executePrefetch`).
  - **`70d5fcb`** — atualização do Catálogo v2 (`02_catalogo_interfaces.json` e `03_catalogo_interfaces.csv`).
- **Progresso do Catálogo v2:** **39/114 interfaces com avanço (34,2%)**, **16/114 plenamente consolidadas (14,0%)**.
- **Pendências preservadas (Chrome DEV):**
  1. Conferência ao vivo com **vínculos reais**.
  2. **Zoom de página a 125%** no Chrome DEV quando houver sessão autorizada.
- **Próximo passo:** rodada encerrada. **Manutenção (`UI-ATIV-004`) exige autorização separada.**
