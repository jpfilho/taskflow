# TaskFlow Design 2.0 — Frente 3A: Carrossel de imagens e visualizador em tela cheia (`UI-ATIV-004`)

**Worktree:** `task2026_exp_atividades`  
**Branch:** `exp/atividades-visual-evolution`  
**Referência base:** `dca6d78` → refinamento sobre `e79d726`  
**Situação mantida no Catálogo v2:** **`Parcialmente modernizada`** (grade mensal + estrutura do modal + `_buildTaskCard`/mini-Gantt + dias civis em `_getTasksForMonth` aceitos; carrossel e visualizador em tela cheia em refinamento/validação).

## 1. Problemas reproduzidos, corrigidos e refinados
- **`setState() called after dispose()` em `_loadAnexos()`:** reproduzido fechando o modal enquanto o `Completer` do `AnexoService` ainda não havia respondido (2 erros: no `try` e no `catch`). Corrigido com guardas `if (!mounted) return;` antes/depois de `await _anexoService.getAnexosByTaskId(task.id)` e no `catch`, evitando também vazamento de `PageController`.
- **Vazamento de `PageController` em `_showFullscreenImages`:** adicionado `.whenComplete(fullController.dispose)`.
- **Superfícies claras fixas no Dark Mode:** containers do carrossel, loading (`_buildImageLoadingWidget` com `CircularProgressIndicator`) e erro (`_buildImageErrorWidget`) migrados para tokens TFDS (`colors.background`, `SapTableStyle.enabledBorderColor`, `colors.textPrimary` / `textSecondary` / `textMuted`, `colors.primary`), com variante `darkOverlay: true` no visualizador em tela cheia.
- **Carregamento e erro determinísticos pelo tratamento real do componente:** extraído `_buildImageLoadingWidget({bool darkOverlay})` e adicionado o hook opcional nulo por padrão `imageProviderBuilder` em `MaintenanceCalendarView`, permitindo que o teste injete `_PendingImageProvider` e `_FailingImageProvider` (100% locais e sem rede) diretamente no `Image(..., frameBuilder, loadingBuilder, errorBuilder)` que reutiliza os mesmos widgets de carregamento e erro de produção (`Imagem indisponível no servidor` / `Arquivo não encontrado no armazenamento`), sem spinner residual no estado de erro em carrossel e visualizador.
- **Acessibilidade, foco visível e acionamento por teclado:** criado o controle privado `_CarouselOverlayButton` com `FocusNode` explícito, anel de foco visível de alto contraste (borda `#93C5FD` de `2.5px`, halo `BoxShadow`, `focusColor` e `Semantics(button: true, focused: _hasFocus)`) e `Tooltip`/`Semantics` alinhados para **`Ampliar imagem`** (`Ampliar`), **`Imagem anterior`**, **`Próxima imagem`** e **`Fechar visualizador`** (carrossel e visualizador), preservando ativação por `Enter` e `Space`.
- **Isolamento sem backend nos testes:** removida completamente a chamada `SupabaseConfig.initialize()` (e dependências `sqflite_common_ffi` / `shared_preferences` / mocks de canal) de `test/widgets/day_task_carousel_test.dart`, substituindo por `_FakeTaskService implements TaskService` e `_FakeAnexoService implements AnexoService`, com inicialização `late final` sob demanda dos 4 serviços SAP (`NotaSAPService`, `OrdemService`, `ATService`, `SIService`) em `_MaintenanceCalendarViewState` (sem alterar os serviços de produção nem os subdiálogos SAP).
- **Indicador adaptativo e comportamentos preservados:** até `10` fotos exibe `X/N` + pontos; acima de `10` exibe contador compacto **`X / N`** (`1 / 20` em `520×700` sem overflow); preservados o retorno ao mesmo item ao fechar o visualizador (`2/3`), a ordem das imagens (`IMG_1 → IMG_2 → IMG_3`), o toque direto na imagem e `InteractiveViewer(minScale: 0.8, maxScale: 4.0)`.

## 2. Evidências visuais Antes × Depois e equivalência entre temas
Em `docs/design/taskflow-design-2.0/live_audit/frente3a_day_task_carousel/{antes,depois}/`:
- **Evidências já presentes em `depois/` (base `e79d726`):**
  - Carrossel múltiplo (3 fotos): `carousel_multi_{claro,escuro,axia}_1440.png`
  - Visualizador em tela cheia (aberto na foto 2/3): `viewer_{claro,escuro,axia}_1440.png`
  - Imagem única: `carousel_single_escuro_1440.png`
  - 20 imagens em tela estreita (`520×700`, pílula compacta **`1 / 20`**): `carousel_20_escuro_520.png`
- **Equivalência registrada no visualizador entre temas:** os PNGs `viewer_claro_1440.png`, `viewer_escuro_1440.png` e `viewer_axia_1440.png` são visualmente idênticos entre si porque o visualizador em tela cheia utiliza superfície de overlay escuro dedicada (`#CC0F172A` com ícones/textos brancos) e a imagem sintética de teste preenche integralmente o viewport `1440×900`. O teste também registra a comparação byte a byte entre temas (`[UI-ATIV-004] Viewer PNG equivalence`).
- **PNGs separados de carregamento, erro e foco configurados no teste (pendentes de materialização por bloqueio de `sqlite3` native assets):**
  - Carregamento (spinner TFDS ativo, sem mensagem de erro): `depois/carousel_loading_escuro_1440.png` e `depois/viewer_loading_escuro_1440.png`
  - Erro final determinístico (`Imagem indisponível no servidor` + `Arquivo não encontrado no armazenamento`, sem spinner): `depois/carousel_error_escuro_1440.png` e `depois/viewer_error_escuro_1440.png`
  - Foco visível por teclado: `depois/carousel_focus_escuro_1440.png` e `depois/viewer_focus_escuro_1440.png`
  - **Nota honesta sobre o arquivo atual `depois/carousel_error_escuro_1440.png`:** enquanto `flutter test` não puder ser reexecutado devido ao bloqueio abaixo, o arquivo atualmente em disco ainda corresponde à captura da rodada `e79d726` (spinner de carregamento), devendo ser substituído e acompanhado pelos demais PNGs separados assim que o teste rodar em ambiente com o hook de `sqlite3` liberado/offline.

## 3. Validação técnica desta rodada
- `flutter analyze --no-pub lib/widgets/maintenance_calendar_view.dart test/widgets/day_task_carousel_test.dart` → **0 erros** (**0 issues** em `test/widgets/day_task_carousel_test.dart`; mantidos apenas os 41 avisos/infos pré-existentes em `lib/widgets/maintenance_calendar_view.dart`).
- `flutter test --no-pub --dart-define=PHASE=depois test/widgets/day_task_carousel_test.dart` → **bloqueado antes da execução dos testes** na etapa `Building native assets` de `package:sqlite3` (`sqlite3-3.1.4/hook/build.dart`: `HandshakeException: CERTIFICATE_VERIFY_FAILED`, saída 255). O script `run_flutter_test_safe.sh` não existe nesta worktree.
- **Cobertura implementada em `test/widgets/day_task_carousel_test.dart` (4 testes prontos para execução, 100% offline e sem `SupabaseConfig.initialize()`):**
  1. Claro, Escuro e AXIA com 0, 1, 3 e 20 imagens (`520×700` com `1 / 20`), ordem (`1 → 2 → 3 → 2`), toque direto para ampliar, `InteractiveViewer(0.8..4.0)`, retorno ao mesmo item (`2/3`) e registro de equivalência entre temas no visualizador;
  2. Carregamento (`CircularProgressIndicator` presente, sem texto de erro) e falha determinística (`Imagem indisponível no servidor`, `Arquivo não encontrado no armazenamento`, `Icons.broken_image_outlined` e **ausência de `CircularProgressIndicator`**) em carrossel e visualizador, gerando PNGs separados e corretamente rotulados;
  3. Foco visível (anel `#93C5FD` 2.5px + halo + `Semantics.focused`) e acionamento por teclado (`Enter`/`Space`) de **`Ampliar`**, **`Imagem anterior`**, **`Próxima imagem`** e **`Fechar visualizador`**, confirmando retorno ao mesmo item (`2/3`);
  4. Fechamento do modal durante carregamento pendente sem `setState() called after dispose()`.

## 4. Fora de escopo, catálogo e pendências preservadas
- **Intocados:** subdiálogos SAP, ações de tarefa, permissões, serviços de produção, cálculo de períodos e modificações locais `.DS_Store`.
- **Catálogo v2 (JSON/CSV):** mantida a situação **`Parcialmente modernizada`** para `UI-ATIV-004` sem alteração de linha nesta rodada porque os novos PNGs ainda não foram materializados em disco (e a listagem do diretório de catálogo não estava liberada nesta sessão).
- **Pendências preservadas:**
  - **Zoom real de página a 125% no Chrome DEV** (CDP indisponível).
  - Reexecutar `flutter test --no-pub --dart-define=PHASE=depois test/widgets/day_task_carousel_test.dart` em ambiente sem bloqueio TLS do hook `package:sqlite3` (ou com `run_flutter_test_safe.sh`) para validar os 4 testes em runtime e gerar os PNGs separados de carregamento, erro e foco.
