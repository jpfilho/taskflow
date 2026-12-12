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
