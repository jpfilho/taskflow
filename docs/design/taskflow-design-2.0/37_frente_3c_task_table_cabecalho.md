# Checkpoint Técnico Candidato — Frente 3C: Faixa Superior da Tabela de Atividades (`UI-ATIV-002`)

## Identificação
- **Frente / Recorte**: Frente 3C — primeiro recorte visual (`UI-ATIV-002 TaskTable`, somente faixa superior `ATIVIDADES` e comando `Colunas`)
- **Branch**: `exp/taskflow-3c-task-table`
- **Commit base**: `ef97424`
- **Status**: **Candidato em worktree independente** (não incorpora entregas da Frente 3B e não marca a interface inteira como consolidada; sem merge, push, deploy, atualização de catálogo ou aceite)

## Escopo Implementado
- Extraído e aplicado o widget de apresentação `TaskTableHeaderBar` em `lib/widgets/task_table.dart`, consumido diretamente em `_TaskTableState.build` no lugar do `Container` anterior com cores fixas (`Colors.grey[100]`, `Colors.grey[300]`, `Colors.grey[600]` e `Colors.blue[800]`).
- Substituição das cores fixas por tokens semânticos TFDS (`surfaceSecondary`, `borderDefault`, `textSecondary`, `primaryHover`, `primaryPressed`/`textPrimary` no Escuro, `hover`, `selected` e `borderFocus`), garantindo legibilidade nos temas **Light**, **Dark** e **AXIA**.
- Inclusão de semântica de botão habilitado (`Semantics(container: true, button: true, enabled: ...)`), semântica de cabeçalho no título (`ATIVIDADES`), tooltip `'Personalizar colunas (expandir área do Gantt)'`, feedback visual de hover e foco visível, suporte a teclado padrão (`Tab`, `Enter`, `Space`) e alvo interativo mínimo de `24 px` contido dentro da altura fixa de `25 px`, sem corte de rótulos a `320 px` com `TextScaler.linear(1.25)`.

### Assinatura pública do recorte
```dart
class TaskTableHeaderBar extends StatefulWidget {
  static const String titleText = 'ATIVIDADES';
  static const String columnsLabel = 'Colunas';
  static const String columnsTooltip =
      'Personalizar colunas (expandir área do Gantt)';
  static const Key columnsButtonKey = Key('task_table_header_columns_button');

  final bool isMobile;
  final VoidCallback? onConfigureColumns;
  final FocusNode? columnsFocusNode;

  const TaskTableHeaderBar({
    super.key,
    required this.isMobile,
    required this.onConfigureColumns,
    this.columnsFocusNode,
  });
}
```

### Arquivos no checkpoint
- `lib/widgets/task_table.dart`
- `test/features/task_table/task_table_header_test.dart`
- `docs/design/taskflow-design-2.0/37_frente_3c_task_table_cabecalho.md`

## Conferência Textual e Preservações
Conferido no código-fonte de `lib/widgets/task_table.dart` que permanecem intactos:
- Chamada real `TaskTableColumnPickerDialog.show(context, isMobile: isMobile)`.
- Altura da faixa superior em `Responsive.kActivitiesHeaderTopHeight` (`25 px`).
- Altura do cabeçalho de colunas em `Responsive.kActivitiesHeaderRowHeight` (`50 px`) com `ActivityTableStyle.columnHeaderContainer`.
- Corpo da tabela, cabeçalho inferior de colunas/linhas, controladores de rolagem horizontais e verticais e todo o código fora do recorte.
- Sem alterações em `ActivityTableStyle`, `GanttChart`/`ActivityGanttView`, `main.dart`, estados de tabela, dados/status operacionais, lógica de colunas/ordenação/seleção, modal de colunas ou componentes compartilhados.

## Evidências de Verificação

### 1. Widget tests offline da faixa (`test/features/task_table/task_table_header_test.dart`)
- **Resultado**: **8/8** testes passando (verificação independente pelo Codex, sem inicializar `TaskTable`, serviços, preferências, `.env` ou Supabase).
- **Cobertura validada**:
  - Altura exata da faixa (`25 px`), conteúdo (`ATIVIDADES`, `Colunas`, ícone e tooltip) e semântica de botão habilitado;
  - Área interativa `>= 24 px` contida dentro dos `25 px`;
  - Largura estreita `320 px` com `TextScaler.linear(1.25)` (`isMobile: true` e `false`), sem corte nem overflow;
  - Interação por clique e por teclado (`Tab`, `Enter`, `Space`), foco visível com `borderFocus` e destaque em hover;
  - Pares de contraste WCAG AA nos 3 temas (`Light`, `Dark` e `AXIA`) em repouso, hover e foco.

### 2. Análise estática (`flutter analyze --no-pub`)
- Executada sobre `lib/widgets/task_table.dart` e `test/features/task_table/task_table_header_test.dart`:
  - **0 erros**;
  - **5 avisos legados + 50 infos legadas**;
  - Todos os **55 diagnósticos** são textualmente idênticos aos da base `ef97424` (desconsiderando deslocamento de números de linha), **sem nenhum diagnóstico novo** introduzido pelo recorte.

### 3. Validação visual no navegador (prévias locais)
- **Antes (tema Escuro)**: `http://localhost:8780/previas/task-table-header-antes/?tema=escuro` — evidenciava a faixa anterior clara fixa no tema Escuro.
- **Depois (tema Escuro)**: `http://localhost:8780/previas/task-table-header/?tema=escuro` — visual final harmonizado com TFDS, foco visível em `Colunas` e tecla `Enter` abrindo a demonstração.
- **Escopo das prévias**: utilizam o componente real `TaskTableHeaderBar`; o contexto de tabela/calendário exibido ao redor é uma guia sintética para comparação de alinhamento e o modal exibido na prévia é local de demonstração.

## Pendências e Limitações
- Validação integrada da `TaskTable` completa, comportamento em split junto ao `GanttChart` e verificação em zoom real do navegador a `125%` permanecem pendentes.
- A suíte legada `test/features/task_table/task_table_test.dart` inicializa `SupabaseConfig` e permaneceu fora da execução por depender de ambiente.
- Checkpoint mantido isolado em worktree independente (`exp/taskflow-3c-task-table`), sem incorporar entregas 3B e sem consolidação da interface completa.
