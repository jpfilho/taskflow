# 10 — Reconciliação de Contagens (Varredura Estática × Catálogo v1 × Catálogo v2)

Este documento explica matematicamente a relação entre os números brutos do código-fonte (**614 arquivos Dart / 366 arquivos de UI**), o catálogo inicial macro (**79 entradas**) e o catálogo detalhado em 4 níveis (**184 entradas**), sem inflar artificialmente nem ocultar interfaces.

---

## 1. Comparação Quantitativa: Catálogo v1 (79) × Catálogo v2 (184)

| Dimensão | Catálogo v1 (Macro) | Catálogo v2 (4 Níveis) | Explicação da Diferença |
|---|---:|---:|---|
| **Total de registros** | 79 | **184** | 79 IDs originais preservados + 105 IDs subordinados estáveis |
| **Módulos (Nível 1)** | 25 | **25** | Mesmo conjunto de módulos/grupos |
| **Agrupamentos (Nível 2)** | *(misturados)* | **25** | Separados explicitamente para não inflar nem esconder o denominador |
| **Interfaces Individuais (Nível 3)** | *(misturadas)* | **128** (`114` ativas · `9` ocultas · `5` legadas) | Decomposição de cadastros de `ConfiguracaoView`, abas de `NotaAnaliseWorkspace`, visualizações SI/AT/SAP/Horas, telas Root/Órfãs e Mobile V2 |
| **Implementações Compartilhadas** | 11 | **31** | 17 componentes individuais TFDS + 6 seletores de entidades + 8 utilitários/estilos compartilhados |
| **Pontos de Acesso (Nível 4)** | *(não contabilizado)* | **692** | Consumidores de componentes compartilhados + pontos de abertura de modais/forms |
| **Interfaces com Nota Visual Conclusiva (1–5)** | *(misturava código)* | **23 individuais** (`16` Nota 5 + `7` Nota 4) | **Regra Seção 11:** 0 notas conclusivas atribuídas a interfaces auditadas apenas por código |
| **% Consolidado Real (Pleno)** | 24,1% *(v1 macro)* | **14,0%** (`16 / 114` individuais ativas) | Denominador rigoroso sem agrupamentos ocultando trabalho pendente |

---

## 2. Reconciliação das 4 Categorias Questionadas

### 2.1. 154 arquivos com diálogos/modais/sheets × Catálogo
- **61 arquivos** contêm **implementações dedicadas** de classes `*Dialog`, `*Modal`, `*Sheet`, `*Picker` ou `*Popup` (**128 classes** no total, incluindo classes privadas auxiliares de um mesmo fluxo).
- **93 arquivos** são **apenas chamadores de componentes compartilhados** (ex.: chamam `TaskFormDialog`, `TaskViewDialog`, `MultiSelectFilterDialog`, `TFFormDialog`) ou **confirmações simples inline** (`AlertDialog` de exclusão/loading/aviso).
- **Total de pontos de chamada (`showDialog`, `showModalBottomSheet`, `showMenu`, `showDatePicker`):** **415** pontos de abertura.
- **Soma exata:** `61 + 93 = 154 arquivos`.

### 2.2. 46 arquivos com formulários × Catálogo
- **23 arquivos** usam `TFFormDialog` (cadastros de `ConfiguracaoView`, `Projetos` e `Melhorias/Bugs`).
- **39 de 46 arquivos** compartilham **Modo Cadastro + Modo Edição** no mesmo widget (variação condicional por `widget.item != null` / `isEdit` — Nível 4, sem duplicar como 2 telas).
- Os **23 arquivos fora de `TFFormDialog`** incluem formulários complexos (`TaskFormDialog`, `ConfirmacaoFormDialog`, `NotaWorkspaceAnalysisTab`, `PrevisaoDialog`, `ChatFeedbackForm`, `DemandaFormScreen`, `LoginScreen`, `DocumentUploadPage`, `UploadPage` de Álbuns, `AiAssistantEditorScreen`, etc.) e telas com `Form(` embutido.

### 2.3. 57 arquivos do TFDS (`lib/design_system/`) × Catálogo
- **1** barrel (`taskflow_design_system.dart`)
- **10** foundations (tokens: cores, tipografia, espaçamento, raio, bordas, elevação, breakpoints, densidade, motion, ícones)
- **5** infraestrutura de temas (`taskflow_theme`, `light`, `dark`, `axia`, `theme_extension`)
- **17** componentes visuais reutilizáveis reais (agora catalogados 1 a 1 em `UI-TFDS-C01`..`UI-TFDS-C17`)
- **24** arquivos exclusivos da **Galeria Interna de Debug** (`lib/design_system/gallery/` — 20 seções + shell/navegação, não são componentes de produto)
- **Soma exata:** `1 + 10 + 5 + 17 + 24 = 57 arquivos`.

### 2.4. 366 arquivos de UI × 184 entradas do Catálogo v2
- **57** arquivos são do TFDS (`design_system/`).
- **58** arquivos são do **Mobile V2 desativado** (`lib/mobile/`, `enableMobileShellV2 = false`), representados em `UI-MOB-001` + 6 subentradas funcionais (os demais são adapters, viewmodels, tema paralelo e widgets internos de suporte).
- **251** arquivos de UI ativos de produto (`widgets/`, `features/`, `modules/`, `main.dart`), dos quais muitos são **subcomponentes internos** (cards, badges, mappers, helpers visuais, painéis embutidos) que pertencem a uma tela/interface pai e não devem ser inflados como telas independentes.


---

## 3. Esclarecimento Direto das 6 Divergências Auditadas

1. **128 classes de diálogos × 18 entradas `Modal/Pop-up`:** As `128` classes brutas englobam `23` formulários `*FormDialog` (classificados como `Formulário`), `7` seletores (`6` `*SelectionDialog`/`TagSelectorDialog` + `MultiSelectFilterDialog`, classificados como `Filtro/Seletor`), sub-dialogs privados auxiliares dentro de suas telas-mãe e os `18` modais/pop-ups operacionais de acompanhamento individual (sem dupla contagem).
2. **46 arquivos com formulários × 20 entradas `Formulário`:** Os outros `26` arquivos detectados pelo regex `Form(`/`*form*` correspondem a telas já classificadas em sua categoria primária (`LoginScreen`, `DocumentUploadPage`, `UploadPage`, `DemandaFormScreen`, `ProjetoFormDialog` 4x ocultos, `MelhoriaBugFormDialog`/`VersaoFormDialog`, abas do GTD e seções embutidas `*_form_section.dart`).
3. **16 consolidadas + 8 parciais = 24 × 23 avaliadas visualmente:** A 24ª entrada é `UI-ATIV-002` (`TaskTable`), `Parcialmente modernizada` apenas em código (`Auditoria estática`), sem captura visual mobile dedicada. Assim: `16` + `7` = **`23` avaliadas visualmente**; `7` + `1` = **`8` parcialmente consolidadas**.
4. **128 individuais × 23 visuais + 99 estáticas:** As `6` restantes são `UI-MOB-001.01..06` (Mobile V2 desativado, `Ausência de evidência`). Soma exata: **`23 + 99 + 6 = 128`**.
5. **20 cadastros em `ConfiguracaoView` × 11 pares em `UI-CONF-002`:** Soma exata por módulo de domínio: **`11`** (`UI-CONF-002`) + **`4`** (Equipes/Frota: `Equipes`, `Executores`, `Funções`, `Frota`) + **`1`** (Apoios: `Tipos de Apoio`) + **`1`** (`Clusterização de Ativos` `UI-CONF-003`) + **`2`** (Mapas: `Estruturas`, `KMZ/KML`) + **`1`** (`Colunas & Presets do Gantt` `UI-ATIV-015`) = **`20`**.
6. **`Exited with code 1` nos logs anteriores:** Causado apenas por uma linha residual `PY` ao final dos scripts scratch após a gravação completa dos arquivos. Corrigido e reexecutado com **exit code 0** e validação automática de JSON, CSV, HTML e ZIP.
