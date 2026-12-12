# TaskFlow Design 2.0 — Frente 3A: Calendário de Ordens SAP (`UI-SAP-010`)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência base:** `f9cdb4f`  
**Escopo:** exclusivamente `lib/widgets/ordem_calendar_view.dart` e `test/widgets/ordem_calendar_view_test.dart` (**Notas SAP** e **Manutenção** não foram alterados).

## 1. Alterações realizadas
- Aplicados tokens do TFDS (`context.tfColors`, `context.tfTypography`, `SapTableStyle.enabledBorderColor`, `TFPrimitiveColors.blue600`) ao cabeçalho, grade, células, pílulas de status e bottom sheet de lista completa do dia.
- Adicionados `tooltip: 'Mês anterior'` e `tooltip: 'Próximo mês'`, mês por extenso e subtítulo **`Ordens posicionadas pela Data de Tolerância`** (compacto no mobile).
- **Correção da 6ª semana cortada:** o `LayoutBuilder` foi movido para dentro do `Expanded` após o `Padding` e o `_buildWeekdayHeaders`, calculando `cellWidth` e `cellHeight` apenas sobre a área efetivamente disponível.
- Preservados integralmente: agrupamento por `ordem.tolerancia`, exclusão de ordens sem tolerância, semântica de `statusSistema`, indicador `+N ordens`, lista completa do dia, cópia via `ClipboardHelper` e abertura de detalhes via `onOrdemTap`.

## 2. Comparação Antes × Depois (Agosto/2026 — 6 semanas)
| Aspecto | Antes (`f9cdb4f`) | Depois (Frente 3A) |
|---|---|---|
| **6ª semana (dias `30` e `31`)** | Cortada na base (sem borda inferior) em Claro, Escuro e `1366×768` | **100% inteira e visível** (asserção geométrica `day31Rect.bottom <= 768.0` aprovada) |
| **Tema Escuro** | Fundo branco hardcoded; números dos dias **invisíveis** (`branco/branco`) | Superfície TFDS escura com contraste nítido em dias, números, descrições e `+2 ordens` |
| **Cabeçalho mensal** | Mês abreviado, sem subtítulo e sem tooltips | Mês por extenso, subtítulo semântico e tooltips `Mês anterior` / `Próximo mês` |

Evidências em `docs/design/taskflow-design-2.0/live_audit/frente3a_ordem_calendar/{antes,depois}/` (Claro, Escuro e AXIA em `1440×900`; `1920×1080`, `1366×768` e `1366×768` escala `1.25`).

## 3. Validação técnica
- `flutter analyze --no-pub lib/widgets/ordem_calendar_view.dart` → **`No issues found!`**
- `run_flutter_test_safe.sh --dart-define=PHASE=depois test/widgets/ordem_calendar_view_test.dart` → **`2 / 2` aprovados** (mês de 6 semanas nos 3 temas/resoluções, ordem sem tolerância ausente, `+2 ordens`, asserção geométrica do dia 31, bottom sheet completo com 5 ordens, tooltip de cópia e `onOrdemTap`).

## 4. Separação escala de texto × zoom real Chrome DEV
- **Escala de texto (`TextScaler.linear(1.25)` em widget test):** validada em `1366×768` (`depois/ordem_cal_escuro_1366_escala125.png`), 6ª semana inteira e sem overflow.
- **Zoom real de página a `125%` no Chrome DEV:** **pendente** — sessão CDP indisponível nesta execução.

## 5. Próximo passo
Aguardando aceite de **`UI-SAP-010`**. Os calendários de **Notas SAP (`UI-SAP-004`)** e **Manutenção (`UI-ATIV-004`)** exigem autorização posterior.


## 6. Delta de fechamento (`UI-SAP-010`)
- **Captura real do modal `dia15_sheet`:** `RepaintBoundary` movido para fora do `MaterialApp` — `depois/ordem_cal_dia15_sheet_escuro_1440.png` agora exibe o modal `Ordens em 15/08/2026` com as **5 ordens** (`400100001` a `400100005`) e ícones de cópia. SHA-256 distinto da grade (`ae608acd...` × `9c5ac8d1...`).
- **Cópia real validada:** teste aciona `Copiar número da ordem` e verifica `Clipboard.setData` = `'400100001'`.
- **6ª semana reforçada:** asserção geométrica mede o `Rect` da **célula inteira** (`InkWell`) do dia 31 contra o `Rect` da `GridView` em `1366×768` com escala de texto `1.25`.
- **Acesso às 5 ordens em dia denso:** validado via `scrollUntilVisible` até `400100005` e `onOrdemTap` em `400100003`.
- **Catálogo v2 reconciliado:** campos canônicos `situacao` (`Evoluída com ressalvas`), `checkpoint` (`b18e6be`), `evidencia_visual` e `proxima_acao` atualizados em **`02_catalogo_interfaces.json`** e **`03_catalogo_interfaces.csv`**.
- **Pendência mantida:** zoom real de página a `125%` no Chrome DEV e conferência ao vivo de dia denso quando houver sessão autorizada.
- **Fora do escopo:** Notas SAP e Manutenção permanecem inalterados.


## 7. Aceite formal de `UI-SAP-010`
- **Decisão:** **`UI-SAP-010` ACEITA — Consolidada com ressalvas**.
- **Checkpoints:** implementação **`b18e6be`**, evidências e testes de fechamento **`08da19a`**.
- **Nota técnica sobre cópia:** a verificação de `Copiar número da ordem` é feita por **teste do canal de plataforma simulado** (`SystemChannels.platform` / `Clipboard.setData` = `'400100001'`).
- **Nota sobre captura histórica:** `antes/ordem_cal_dia15_sheet_escuro_1440.png` é uma **captura histórica da grade** (gerada antes de mover o `RepaintBoundary` para fora do `MaterialApp`). A evidência real do modal aberto (`Ordens em 15/08/2026` com as 5 ordens) é **`depois/ordem_cal_dia15_sheet_escuro_1440.png`** de **`08da19a`**.
- **Indicadores do Catálogo v2:** consolidado ampliado passa de **37/114 → 38/114 (33,3%)**; consolidação plena mantida em **16/114 (14,0%)**.
- **Pendências preservadas (Chrome DEV):**
  1. **Zoom real de página a 125%** no Chrome DEV.
  2. Conferência ao vivo do acesso às **5 ordens em dia denso** quando houver sessão autorizada.
- **Próximos módulos:** **Notas SAP (`UI-SAP-004`)** e **Manutenção (`UI-ATIV-004`)** exigem autorização separada.
