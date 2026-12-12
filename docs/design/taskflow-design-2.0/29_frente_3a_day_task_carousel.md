# TaskFlow Design 2.0 — Frente 3A: Carrossel de imagens e visualizador em tela cheia (`UI-ATIV-004`)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência base:** `dca6d78`  
**Situação mantida no Catálogo v2:** **`Parcialmente modernizada`** (grade mensal + estrutura do modal + `_buildTaskCard`/mini-Gantt + dias civis em `_getTasksForMonth` aceitos; carrossel e visualizador em tela cheia aguardando aceite).

## 1. Problemas reproduzidos e corrigidos
- **`setState() called after dispose()` em `_loadAnexos()`:** reproduzido fechando o modal enquanto o `Completer` do `AnexoService` ainda não havia respondido (2 erros: no `try` e no `catch`). Corrigido com guardas `if (!mounted) return;` antes/depois de `await _anexoService.getAnexosByTaskId(task.id)` e no `catch`, evitando também vazamento de `PageController`.
- **Vazamento de `PageController` em `_showFullscreenImages`:** adicionado `.whenComplete(fullController.dispose)`.
- **Superfícies claras fixas no Dark Mode:** containers do carrossel, loading (`CircularProgressIndicator`) e erro (`_buildImageErrorWidget`) migrados para tokens TFDS (`colors.background`, `SapTableStyle.enabledBorderColor`, `colors.textPrimary` / `textSecondary` / `textMuted`, `colors.primary`), com variante `darkOverlay: true` no visualizador em tela cheia.
- **Acessibilidade e foco visível:** `Semantics(button: true, label: ...)`, `Tooltip` e `focusColor`/`hoverColor` adicionados para **`Ampliar imagem`**, **`Fechar visualizador`**, **`Imagem anterior`** e **`Próxima imagem`** (carrossel e visualizador).
- **Indicador adaptativo para muitas imagens:** até `10` fotos exibe `X/N` + pontos; acima de `10` exibe contador compacto **`X / N`** (`1 / 20` validado em `520×700` sem overflow).
- **Hooks opcionais para teste determinístico (compatíveis com produção):** `anexoService` e `imageBuilder` opcionais e nulos por padrão em `MaintenanceCalendarView`, mantendo origem dos anexos, permissões e serviços de produção intocados.

## 2. Evidências visuais Antes × Depois
Em `docs/design/taskflow-design-2.0/live_audit/frente3a_day_task_carousel/{antes,depois}/`:
- Carrossel múltiplo (3 fotos): `carousel_multi_{claro,escuro,axia}_1440.png`
- Visualizador em tela cheia (aberto na foto 2/3): `viewer_{claro,escuro,axia}_1440.png`
- Imagem única: `carousel_single_escuro_1440.png`
- 20 imagens em tela estreita (`520×700`, pílula compacta **`1 / 20`**): `carousel_20_escuro_520.png`
- **Nota honesta sobre `carousel_error_escuro_1440.png`:** captura o estado de **carregamento TFDS (fundo escuro + spinner)** porque o cache/erro de `CachedNetworkImage` não concluiu dentro da janela de `600 ms` do teste; `_buildImageErrorWidget` também foi migrado para TFDS e não gerou exceção.

## 3. Validação técnica
- `flutter analyze --no-pub lib/widgets/maintenance_calendar_view.dart` → **0 erros** (41 avisos/infos pré-existentes, redução de 48 para 41 após troca de `.withOpacity` por `.withValues`).
- `run_flutter_test_safe.sh --dart-define=PHASE=depois test/widgets/day_task_carousel_test.dart` → **`3 / 3` aprovados**, cobrindo:
  - Claro, Escuro e AXIA com zero, 1, 3 e 20 imagens (sem overflow em `520×700`);
  - Abertura do visualizador na imagem selecionada (`2 de 3`) e retorno mantendo posição (`2/3`);
  - Nomes acessíveis (`Ampliar imagem`, `Próxima imagem`);
  - Falha de rede sem exceção no teste (`sqflite_common_ffi` + `path_provider` mockado);
  - Fechamento do modal durante carregamento pendente sem `setState() called after dispose()`.

## 4. Fora de escopo e pendências preservadas
- **Intocados:** subdiálogos SAP, ações de tarefa, permissões, serviços de produção e cálculo de períodos.
- **Pendência preservada:** **zoom real de página a 125% no Chrome DEV** (CDP indisponível).
