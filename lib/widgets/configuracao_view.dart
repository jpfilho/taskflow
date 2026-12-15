import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import 'regional_list_view.dart';
import 'status_list_view.dart';
import 'divisao_list_view.dart';
import 'segmento_list_view.dart';
import 'local_list_view.dart';
import 'executor_list_view.dart';
import 'empresa_list_view.dart';
import 'funcao_list_view.dart';
import 'tipo_atividade_list_view.dart';
import '../features/apoios_operacionais/presentation/views/tipo_apoio_list_view.dart';
import '../features/media_albums/presentation/pages/status_album_list_view.dart';
import 'equipe_list_view.dart';
import 'feriado_list_view.dart';
import 'frota_list_view.dart';
import 'centro_trabalho_list_view.dart';
import 'regra_prazo_nota_list_view.dart';
import 'estruturas_view.dart';
import 'kmz_view.dart';
import '../utils/responsive.dart';
import '../providers/theme_provider.dart';
import '../services/theme_service.dart';
import 'color_picker_dialog.dart';
import 'cluster_ativos_view.dart';
import 'common/task_table_column_picker_dialog.dart';

class ConfiguracaoView extends StatefulWidget {
  final ThemeProvider? themeProvider;
  
  const ConfiguracaoView({super.key, this.themeProvider});

  @override
  State<ConfiguracaoView> createState() => _ConfiguracaoViewState();
}

class _ConfiguracaoViewState extends State<ConfiguracaoView> {
  final FocusNode _themeCardFocusNode =
      FocusNode(debugLabel: 'config_theme_card');
  final FocusNode _densityCardFocusNode =
      FocusNode(debugLabel: 'config_density_card');

  @override
  void dispose() {
    _themeCardFocusNode.dispose();
    _densityCardFocusNode.dispose();
    super.dispose();
  }

  TFSemanticColors _resolveColors(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(context).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    final colors = _resolveColors(context);
    return theme.brightness == Brightness.light &&
        colors.primary != ThemeService.axiaBlue &&
        colors.background != ThemeService.axiaOffWhite;
  }

  @override
  Widget build(BuildContext context) {
    final colors = _resolveColors(context);
    final isClaro = _isClaroTheme(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final themeProvider = widget.themeProvider;
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    final isDesktop = Responsive.isDesktop(context);
    final cadastroMainAxisExtent = textScale > 1.0
        ? (isMobile ? 132.0 : 148.0) + (textScale - 1.0) * 72.0
        : (isMobile ? 132.0 : 148.0);
    
    // Calcular quantas colunas baseado no tamanho da tela
    int crossAxisCount = 1;
    if (isDesktop) {
      crossAxisCount = 4; // 4 colunas no desktop (xl)
    } else if (isTablet) {
      crossAxisCount = 2; // 2 colunas no tablet (md)
    } else {
      crossAxisCount = 1; // 1 coluna no mobile
    }

    // Lista de cadastros agrupados por tópicos
    final topicos = [
      {
        'nome': 'Básicos',
        'icon': Icons.apps,
        'color': Colors.blue,
        'cadastros': [
          {
            'icon': Icons.corporate_fare,
            'title': 'Regionais',
            'subtitle': 'Cadastro de regionais, divisões e empresas do grupo.',
            'color': Colors.blue,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RegionalListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.domain,
            'title': 'Divisões',
            'subtitle': 'Gerenciamento de unidades de negócio e segmentos.',
            'color': Colors.amber[700]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const DivisaoListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.place,
            'title': 'Locais',
            'subtitle': 'Cadastro de pontos físicos com associações flexíveis.',
            'color': Colors.green[600]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const LocalListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.engineering,
            'title': 'Executores',
            'subtitle': 'Gerencie as equipes executoras por região e função.',
            'color': Colors.indigo,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ExecutorListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.business_center,
            'title': 'Empresas',
            'subtitle': 'Entidades jurídicas vinculadas a regionais.',
            'color': Colors.pink[600]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EmpresaListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.groups,
            'title': 'Equipes',
            'subtitle': 'Organização de times fixos e dinâmicos para atividades.',
            'color': Colors.cyan,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EquipeListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.grid_view,
            'title': 'Clusterização de Ativos',
            'subtitle': 'Visualização agrupada de demandas por local e sala.',
            'color': Colors.deepOrange,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ClusterAtivosView(),
                ),
              );
            },
          },
          {
            'icon': Icons.event_busy,
            'title': 'Feriados',
            'subtitle': 'Calendário nacional, estadual e municipal.',
            'color': Colors.purple,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const FeriadoListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.directions_car,
            'title': 'Frota',
            'subtitle': 'Cadastro de veículos: carros, muncks, tratores, etc.',
            'color': Colors.blueGrey,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const FrotaListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.work,
            'title': 'Centros de Trabalho',
            'subtitle': 'Cadastro de centros de trabalho vinculados a regional, divisão e segmento',
            'color': Colors.amber,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CentroTrabalhoListView(),
                ),
              );
            },
          },
        ],
      },
      {
        'nome': 'Sistema',
        'icon': Icons.settings,
        'color': Colors.grey,
        'cadastros': [
          {
            'icon': Icons.tune_rounded,
            'title': 'Colunas & Presets do Gantt',
            'subtitle': 'Personalize as colunas da tabela e gerencie presets salvos em preferências.',
            'color': Colors.blue[700]!,
            'onTap': () {
              TaskTableColumnPickerDialog.show(context, isMobile: isMobile);
            },
          },
          {
            'icon': Icons.pending_actions,
            'title': 'Status',
            'subtitle': 'Configuração de fluxos e cores de status.',
            'color': Colors.grey[600]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const StatusListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.category,
            'title': 'Segmentos',
            'subtitle': 'Definição de categorias de serviços e atuação.',
            'color': Colors.pink[600]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SegmentoListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.badge,
            'title': 'Funções',
            'subtitle': 'Gestão de cargos, permissões e especialidades.',
            'color': Colors.orange[600]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const FuncaoListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.format_list_bulleted,
            'title': 'Tipos de Atividade',
            'subtitle': 'Padronização de tarefas e checklists por segmento.',
            'color': Colors.lightBlue[600]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TipoAtividadeListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.handshake_outlined,
            'title': 'Tipos de Apoio',
            'subtitle': 'Cadastro de tipos de apoio operacional entre unidades.',
            'color': Colors.teal[600]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TipoApoioListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.collections_bookmark,
            'title': 'Status de Álbuns',
            'subtitle': 'Cadastro de status para álbuns de imagens com cores customizadas.',
            'color': Colors.purple[600]!,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const StatusAlbumListView(),
                ),
              );
            },
          },
          {
            'icon': Icons.schedule,
            'title': 'Regras de Prazo',
            'subtitle': 'Cadastro de regras de prazo para notas SAP por prioridade e segmento',
            'color': Colors.deepOrange,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RegraPrazoNotaListView(),
                ),
              );
            },
          },
        ],
      },
      {
        'nome': 'Linhas de Transmissão',
        'icon': Icons.power,
        'color': Colors.orange,
        'cadastros': [
          {
            'icon': Icons.account_tree,
            'title': 'Estruturas',
            'subtitle': 'Cadastro e importação de estruturas (XLSX)',
            'color': Colors.blueGrey,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EstruturasView(),
                ),
              );
            },
          },
          {
            'icon': Icons.map,
            'title': 'KMZ / KML',
            'subtitle': 'Importe o arquivo e visualize o mapa moderno',
            'color': Colors.lightBlue,
            'onTap': () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const KmzView(),
                ),
              );
            },
          },
        ],
      },
    ];

    return Scaffold(
      backgroundColor: colors.background,
      body: ListView(
        padding: EdgeInsets.all(isMobile ? 20 : 32),
        children: [
          // Cabeçalho
          Padding(
            padding: EdgeInsets.only(bottom: isMobile ? 20 : 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Configurações',
                  style: TextStyle(
                    fontSize: isMobile ? 26 : 30,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Gerencie os parâmetros e regras do sistema para sua organização.',
                  style: TextStyle(
                    fontSize: isMobile ? 14 : 15,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // Cards de preferências (Tema, Densidade, Cores Personalizadas)
          if (themeProvider != null) ...[
            _buildThemeCard(context, isMobile, themeProvider, colors),
            SizedBox(height: isMobile ? 16 : 20),
            _buildDensityCard(context, isMobile, themeProvider, colors),
            SizedBox(height: isMobile ? 16 : 20),
            _buildCustomColorsCard(context, isMobile, themeProvider, colors),
            SizedBox(height: isMobile ? 28 : 36),
          ],
          // Lista de cadastros agrupados por tópicos
          ...topicos.map((topico) {
            final cadastros = topico['cadastros'] as List<Map<String, dynamic>>;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Título do tópico em maiúsculas
                Padding(
                  padding: EdgeInsets.only(bottom: isMobile ? 16 : 20),
                  child: Row(
                    children: [
                      Icon(
                        (topico['icon'] as IconData) == Icons.apps ? Icons.grid_view : 
                        (topico['icon'] as IconData) == Icons.settings ? Icons.settings_applications : 
                        (topico['icon'] as IconData),
                        color: colors.primary,
                        size: isMobile ? 20 : 22,
                      ),
                      const SizedBox(width: 8),
                      if (isClaro)
                        Expanded(
                          child: Text(
                            (topico['nome'] as String).toUpperCase(),
                            style: TextStyle(
                              fontSize: isMobile ? 16 : 18,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                              letterSpacing: 1.0,
                            ),
                          ),
                        )
                      else
                        Text(
                          (topico['nome'] as String).toUpperCase(),
                          style: TextStyle(
                            fontSize: isMobile ? 16 : 18,
                            fontWeight: FontWeight.bold,
                            color: colors.textPrimary,
                            letterSpacing: 1.0,
                          ),
                        ),
                    ],
                  ),
                ),
                // Grid de cadastros do tópico (responsivo)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: isMobile ? 14 : 20,
                    mainAxisSpacing: isMobile ? 14 : 20,
                    mainAxisExtent: cadastroMainAxisExtent,
                  ),
                  itemCount: cadastros.length,
                  itemBuilder: (context, index) {
                    final cadastro = cadastros[index];
                    return _buildCadastroCard(
                      context,
                      colors: colors,
                      icon: cadastro['icon'] as IconData,
                      title: cadastro['title'] as String,
                      subtitle: cadastro['subtitle'] as String,
                      color: cadastro['color'] as Color,
                      onTap: cadastro['onTap'] as VoidCallback,
                      isMobile: isMobile,
                    );
                  },
                ),
                SizedBox(height: isMobile ? 28 : 40),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildThemeCard(
    BuildContext context,
    bool isMobile,
    ThemeProvider themeProvider,
    TFSemanticColors colors,
  ) {
    if (_isClaroTheme(context)) {
      return _buildClaroThemeCard(context, themeProvider);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderDefault),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            themeProvider.clearThemeError();
            // Abrir o dialog de seleção de tema
            showDialog(
              context: context,
              builder: (dialogContext) {
                final dColors = _resolveColors(dialogContext);
                final dIsDark = Theme.of(dialogContext).brightness == Brightness.dark;
                return Dialog(
                  backgroundColor: dColors.surfaceElevated,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: dColors.borderDefault),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tema do Aplicativo',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: dColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 20),
                            ListenableBuilder(
                              listenable: themeProvider,
                              builder: (ctx, child) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _buildThemeStatusBanner(ctx, themeProvider),
                                    ...AppTheme.values.map((theme) {
                                  final isSelected = themeProvider.currentTheme == theme;
                                  final themeName = themeProvider.getThemeName(theme);

                                  Color themeColor;
                                  IconData themeIcon;
                                  switch (theme) {
                                    case AppTheme.light:
                                      themeColor = dColors.primary;
                                      themeIcon = Icons.light_mode;
                                      break;
                                    case AppTheme.dark:
                                      themeColor = dIsDark
                                          ? dColors.primary
                                          : TFPrimitiveColors.slate800;
                                      themeIcon = Icons.dark_mode;
                                      break;
                                    case AppTheme.axia:
                                      themeColor = dIsDark
                                          ? TFPrimitiveColors.blue400
                                          : ThemeService.axiaBlue;
                                      themeIcon = Icons.color_lens;
                                      break;
                                  }

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Material(
                                      color: isSelected
                                          ? themeColor.withValues(alpha: dIsDark ? 0.16 : 0.10)
                                          : dColors.surface,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        side: BorderSide(
                                          color: isSelected
                                              ? themeColor
                                              : dColors.borderDefault,
                                          width: isSelected ? 2 : 1,
                                        ),
                                      ),
                                      child: ListTile(
                                        leading: Icon(
                                          themeIcon,
                                          color: isSelected ? themeColor : dColors.textSecondary,
                                        ),
                                        title: Text(
                                          themeName,
                                          style: TextStyle(
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                            color: isSelected
                                                ? themeColor
                                                : dColors.textPrimary,
                                          ),
                                        ),
                                        trailing: isSelected
                                            ? Icon(
                                                Icons.check_circle,
                                                color: themeColor,
                                              )
                                            : Icon(
                                                Icons.radio_button_unchecked,
                                                color: dColors.textMuted,
                                              ),
                                          onTap: () => _aplicarTemaEDescartarDialogo(
                                            dialogContext,
                                            themeProvider,
                                            theme,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor: dColors.textSecondary,
                                  ),
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Fechar'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Row(
              children: [
                Container(
                  width: isMobile ? 48 : 56,
                  height: isMobile ? 48 : 56,
                  decoration: BoxDecoration(
                    color: colors.infoBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.palette,
                    color: colors.primary,
                    size: isMobile ? 24 : 28,
                  ),
                ),
                SizedBox(width: isMobile ? 12 : 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tema do Aplicativo',
                        style: TextStyle(
                          fontSize: isMobile ? 16 : 18,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ListenableBuilder(
                        listenable: themeProvider,
                        builder: (context, child) {
                          final themeName = themeProvider.getThemeName(themeProvider.currentTheme);
                          return Text(
                            'Tema atual: $themeName',
                            style: TextStyle(
                              fontSize: isMobile ? 13 : 14,
                              color: colors.textSecondary,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: colors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDensityCard(
    BuildContext context,
    bool isMobile,
    ThemeProvider themeProvider,
    TFSemanticColors colors,
  ) {
    if (_isClaroTheme(context)) {
      return _buildClaroDensityCard(context, themeProvider);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderDefault),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            themeProvider.clearDensityError();
            // Abrir o dialog de seleção de densidade
            showDialog(
              context: context,
              builder: (dialogContext) {
                final dColors = _resolveColors(dialogContext);
                final dIsDark = Theme.of(dialogContext).brightness == Brightness.dark;
                return Dialog(
                  backgroundColor: dColors.surfaceElevated,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: dColors.borderDefault),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Densidade da Interface',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: dColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ListenableBuilder(
                            listenable: themeProvider,
                            builder: (ctx, child) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildDensityStatusBanner(ctx, themeProvider),
                                  ...TFDensityMode.values.map((mode) {
                                  final isSelected = themeProvider.currentDensity == mode;
                                  final densityName = themeProvider.getDensityName(mode);
                                  final densityDesc = themeProvider.getDensityDescription(mode);

                                  Color modeColor;
                                  IconData modeIcon;
                                  switch (mode) {
                                    case TFDensityMode.comfortable:
                                      modeColor = dColors.primary;
                                      modeIcon = Icons.view_comfortable;
                                      break;
                                    case TFDensityMode.compact:
                                      modeColor = dIsDark ? Colors.tealAccent.shade200 : Colors.teal;
                                      modeIcon = Icons.view_compact;
                                      break;
                                    case TFDensityMode.dense:
                                      modeColor = dIsDark ? Colors.indigoAccent.shade100 : Colors.indigo;
                                      modeIcon = Icons.density_small;
                                      break;
                                  }

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Material(
                                      color: isSelected
                                          ? modeColor.withValues(alpha: dIsDark ? 0.16 : 0.10)
                                          : dColors.surface,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        side: BorderSide(
                                          color: isSelected
                                              ? modeColor
                                              : dColors.borderDefault,
                                          width: isSelected ? 2 : 1,
                                        ),
                                      ),
                                      child: ListTile(
                                        leading: Icon(
                                          modeIcon,
                                          color: isSelected ? modeColor : dColors.textSecondary,
                                        ),
                                        title: Text(
                                          densityName,
                                          style: TextStyle(
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                            color: isSelected
                                                ? modeColor
                                                : dColors.textPrimary,
                                          ),
                                        ),
                                        subtitle: Text(
                                          densityDesc,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: dColors.textSecondary,
                                          ),
                                        ),
                                        trailing: isSelected
                                            ? Icon(
                                                Icons.check_circle,
                                                color: modeColor,
                                              )
                                            : Icon(
                                                Icons.radio_button_unchecked,
                                                color: dColors.textMuted,
                                              ),
                                        onTap: () => _aplicarDensidadeEDescartarDialogo(
                                          dialogContext,
                                          themeProvider,
                                          mode,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: dColors.textSecondary,
                                ),
                                onPressed: () => Navigator.pop(dialogContext),
                                child: const Text('Fechar'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Row(
              children: [
                Container(
                  width: isMobile ? 48 : 56,
                  height: isMobile ? 48 : 56,
                  decoration: BoxDecoration(
                    color: Colors.indigo.withValues(alpha: isDark ? 0.22 : 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.density_medium,
                    color: isDark ? Colors.indigoAccent.shade100 : Colors.indigo[600],
                    size: isMobile ? 24 : 28,
                  ),
                ),
                SizedBox(width: isMobile ? 12 : 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Densidade da Interface',
                        style: TextStyle(
                          fontSize: isMobile ? 16 : 18,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ListenableBuilder(
                        listenable: themeProvider,
                        builder: (context, child) {
                          final densityName = themeProvider.getDensityName(themeProvider.currentDensity);
                          final densityDesc = themeProvider.getDensityDescription(themeProvider.currentDensity);
                          return Text(
                            'Densidade atual: $densityName ($densityDesc)',
                            style: TextStyle(
                              fontSize: isMobile ? 13 : 14,
                              color: colors.textSecondary,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: colors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroThemeCard(
    BuildContext context,
    ThemeProvider themeProvider,
  ) {
    return _ClaroPreferenceCard(
      focusNode: _themeCardFocusNode,
      icon: Icons.palette,
      title: 'Tema do Aplicativo',
      subtitleBuilder: (context, subtitleStyle) {
        return ListenableBuilder(
          listenable: themeProvider,
          builder: (context, child) {
            final themeName =
                themeProvider.getThemeName(themeProvider.currentTheme);
            return Text(
              'Tema atual: $themeName',
              style: subtitleStyle,
            );
          },
        );
      },
      onTap: () => _showClaroThemeDialog(context, themeProvider),
    );
  }

  void _showClaroThemeDialog(
    BuildContext context,
    ThemeProvider themeProvider,
  ) {
    themeProvider.clearThemeError();
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final dTheme = dialogContext.tfTheme;
        final dColors = dTheme.colors;
        final dSpacing = dTheme.spacing;

        return _ClaroSelectionDialog(
          title: 'Tema do Aplicativo',
          icon: Icons.palette,
          onClose: () => Navigator.pop(dialogContext),
          body: ListenableBuilder(
            listenable: themeProvider,
            builder: (ctx, child) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildThemeStatusBanner(ctx, themeProvider),
                  for (int i = 0; i < AppTheme.values.length; i++) ...[
                    if (i > 0) SizedBox(height: dSpacing.md),
                    Builder(
                      builder: (optionContext) {
                        final theme = AppTheme.values[i];
                        final isSelected = themeProvider.currentTheme == theme;
                        final themeName = themeProvider.getThemeName(theme);

                        final IconData themeIcon;
                        final Color iconColor;
                        final Color iconBackground;
                        switch (theme) {
                          case AppTheme.light:
                            themeIcon = Icons.light_mode;
                            iconColor = isSelected
                                ? dColors.primary
                                : dColors.textSecondary;
                            iconBackground = isSelected
                                ? dColors.infoBackground
                                : dColors.surfaceSecondary;
                            break;
                          case AppTheme.dark:
                            themeIcon = Icons.dark_mode;
                            iconColor = TFPrimitiveColors.slate800;
                            iconBackground = isSelected
                                ? TFPrimitiveColors.slate200
                                : dColors.surfaceSecondary;
                            break;
                          case AppTheme.axia:
                            themeIcon = Icons.color_lens;
                            iconColor = TFPrimitiveColors.axiaNavy;
                            iconBackground = isSelected
                                ? dColors.infoBackground
                                : dColors.surfaceSecondary;
                            break;
                        }

                        return _ClaroSelectionOptionTile(
                          label: themeName,
                          icon: themeIcon,
                          iconColor: iconColor,
                          iconBackground: iconBackground,
                          isSelected: isSelected,
                          autofocus: isSelected,
                          onTap: () => _aplicarTemaEDescartarDialogo(
                            dialogContext,
                            themeProvider,
                            theme,
                          ),
                        );
                      },
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildClaroDensityCard(
    BuildContext context,
    ThemeProvider themeProvider,
  ) {
    return _ClaroPreferenceCard(
      focusNode: _densityCardFocusNode,
      icon: Icons.density_medium,
      title: 'Densidade da Interface',
      subtitleBuilder: (context, subtitleStyle) {
        return ListenableBuilder(
          listenable: themeProvider,
          builder: (context, child) {
            final densityName =
                themeProvider.getDensityName(themeProvider.currentDensity);
            final densityDesc = themeProvider
                .getDensityDescription(themeProvider.currentDensity);
            return Text(
              'Densidade atual: $densityName ($densityDesc)',
              style: subtitleStyle,
            );
          },
        );
      },
      onTap: () => _showClaroDensityDialog(context, themeProvider),
    );
  }

  Future<void> _aplicarTemaEDescartarDialogo(
    BuildContext dialogContext,
    ThemeProvider themeProvider,
    AppTheme theme,
  ) async {
    final saved = await themeProvider.setTheme(theme);
    if (saved && dialogContext.mounted) {
      Navigator.pop(dialogContext);
    }
  }

  Widget _buildThemeStatusBanner(
    BuildContext context,
    ThemeProvider themeProvider,
  ) {
    final erro = themeProvider.themeError;
    if (!themeProvider.isSavingTheme && erro == null) {
      return const SizedBox.shrink();
    }
    final dColors = _resolveColors(context);
    final dSpacing = context.tfTheme.spacing;
    return Padding(
      padding: EdgeInsets.only(bottom: dSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: dSpacing.md,
            vertical: dSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: erro != null ? dColors.dangerBackground : dColors.surfaceSecondary,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: erro != null ? dColors.danger : dColors.borderDefault,
            ),
          ),
          child: Text(
            erro ?? 'Salvando tema…',
            style: context.tfTheme.typography.bodySmall.copyWith(
              color: dColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _aplicarDensidadeEDescartarDialogo(
    BuildContext dialogContext,
    ThemeProvider themeProvider,
    TFDensityMode mode,
  ) async {
    final saved = await themeProvider.setDensity(mode);
    if (saved && dialogContext.mounted) {
      Navigator.pop(dialogContext);
    }
  }

  Widget _buildDensityStatusBanner(
    BuildContext context,
    ThemeProvider themeProvider,
  ) {
    final erro = themeProvider.densityError;
    if (!themeProvider.isSavingDensity && erro == null) {
      return const SizedBox.shrink();
    }
    final dColors = _resolveColors(context);
    final dSpacing = context.tfTheme.spacing;
    return Padding(
      padding: EdgeInsets.only(bottom: dSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: dSpacing.md,
            vertical: dSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: erro != null ? dColors.dangerBackground : dColors.surfaceSecondary,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: erro != null ? dColors.danger : dColors.borderDefault,
            ),
          ),
          child: Text(
            erro ?? 'Salvando densidade…',
            style: context.tfTheme.typography.bodySmall.copyWith(
              color: dColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  void _showClaroDensityDialog(
    BuildContext context,
    ThemeProvider themeProvider,
  ) {
    themeProvider.clearDensityError();
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final dTheme = dialogContext.tfTheme;
        final dColors = dTheme.colors;
        final dSpacing = dTheme.spacing;

        return _ClaroSelectionDialog(
          title: 'Densidade da Interface',
          icon: Icons.density_medium,
          onClose: () => Navigator.pop(dialogContext),
          body: ListenableBuilder(
            listenable: themeProvider,
            builder: (ctx, child) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDensityStatusBanner(ctx, themeProvider),
                  for (int i = 0; i < TFDensityMode.values.length; i++) ...[
                    if (i > 0) SizedBox(height: dSpacing.md),
                    Builder(
                      builder: (optionContext) {
                        final mode = TFDensityMode.values[i];
                        final isSelected = themeProvider.currentDensity == mode;
                        final densityName = themeProvider.getDensityName(mode);
                        final densityDesc =
                            themeProvider.getDensityDescription(mode);

                        final IconData modeIcon;
                        switch (mode) {
                          case TFDensityMode.comfortable:
                            modeIcon = Icons.view_comfortable;
                            break;
                          case TFDensityMode.compact:
                            modeIcon = Icons.view_compact;
                            break;
                          case TFDensityMode.dense:
                            modeIcon = Icons.density_small;
                            break;
                        }

                        return _ClaroSelectionOptionTile(
                          label: densityName,
                          description: densityDesc,
                          icon: modeIcon,
                          iconColor: isSelected
                              ? dColors.primary
                              : dColors.textSecondary,
                          iconBackground: isSelected
                              ? dColors.infoBackground
                              : dColors.surfaceSecondary,
                          isSelected: isSelected,
                          autofocus: isSelected,
                          onTap: () => _aplicarDensidadeEDescartarDialogo(
                            dialogContext,
                            themeProvider,
                            mode,
                          ),
                        );
                      },
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildCustomColorsCard(
    BuildContext context,
    bool isMobile,
    ThemeProvider themeProvider,
    TFSemanticColors colors,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderDefault),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            // Abrir o dialog de cores personalizadas
            showDialog(
              context: context,
              builder: (dialogContext) {
                final dColors = _resolveColors(dialogContext);
                return Dialog(
                  backgroundColor: dColors.surfaceElevated,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: dColors.borderDefault),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cores Personalizadas',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: dColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          _buildColorSelector(
                            dialogContext,
                            'AppBar / HeaderBar',
                            'appbar',
                            isMobile,
                            dColors,
                          ),
                          const SizedBox(height: 16),
                          _buildColorSelector(
                            dialogContext,
                            'Sidebar',
                            'sidebar',
                            isMobile,
                            dColors,
                          ),
                          const SizedBox(height: 16),
                          _buildColorSelector(
                            dialogContext,
                            'Footbar',
                            'footbar',
                            isMobile,
                            dColors,
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: dColors.textSecondary,
                                ),
                                onPressed: () => Navigator.pop(dialogContext),
                                child: const Text('Fechar'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Row(
              children: [
                Container(
                  width: isMobile ? 48 : 56,
                  height: isMobile ? 48 : 56,
                  decoration: BoxDecoration(
                    color: colors.warningBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.palette,
                    color: colors.warning,
                    size: isMobile ? 24 : 28,
                  ),
                ),
                SizedBox(width: isMobile ? 12 : 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cores Personalizadas',
                        style: TextStyle(
                          fontSize: isMobile ? 16 : 18,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Personalize a identidade visual do seu painel administrativo',
                        style: TextStyle(
                          fontSize: isMobile ? 13 : 14,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: colors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildColorSelector(
    BuildContext context,
    String title,
    String barType,
    bool isMobile,
    TFSemanticColors colors,
  ) {
    return FutureBuilder<Map<String, Color?>>(
      future: Future.wait([
        ThemeService.loadCustomColor('${barType}_background_color'),
        ThemeService.loadCustomColor('${barType}_text_color'),
        ThemeService.loadCustomColor('${barType}_icon_color'),
      ]).then((loaded) => {
        'background': loaded[0],
        'text': loaded[1],
        'icon': loaded[2],
      }),
      builder: (context, snapshot) {
        final currentTheme = widget.themeProvider?.currentTheme ?? AppTheme.light;
        final defaultBackground = ThemeService.getBarBackgroundColorSync(currentTheme);
        final defaultText = ThemeService.getBarTextColorSync(currentTheme);
        final defaultIcon = ThemeService.getBarIconColorSync(currentTheme);

        final backgroundColor = snapshot.data?['background'] ?? defaultBackground;
        final textColor = snapshot.data?['text'] ?? defaultText;
        final iconColor = snapshot.data?['icon'] ?? defaultIcon;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: isMobile ? 14 : 15,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            SizedBox(height: isMobile ? 8 : 10),
            Row(
              children: [
                Expanded(
                  child: _buildColorButton(
                    context,
                    'Fundo',
                    backgroundColor,
                    () async {
                      final color = await showDialog<Color>(
                        context: context,
                        builder: (context) => ColorPickerDialog(
                          initialColor: backgroundColor,
                          title: 'Cor de Fundo - $title',
                        ),
                      );
                      if (color != null) {
                        await ThemeService.saveCustomColor(
                          '${barType}_background_color',
                          color,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Cor de fundo salva!'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                          setState(() {});
                        }
                      }
                    },
                    isMobile,
                    colors,
                  ),
                ),
                SizedBox(width: isMobile ? 8 : 12),
                Expanded(
                  child: _buildColorButton(
                    context,
                    'Texto',
                    textColor,
                    () async {
                      final color = await showDialog<Color>(
                        context: context,
                        builder: (context) => ColorPickerDialog(
                          initialColor: textColor,
                          title: 'Cor de Texto - $title',
                        ),
                      );
                      if (color != null) {
                        await ThemeService.saveCustomColor(
                          '${barType}_text_color',
                          color,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Cor de texto salva!'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                          setState(() {});
                        }
                      }
                    },
                    isMobile,
                    colors,
                  ),
                ),
                SizedBox(width: isMobile ? 8 : 12),
                Expanded(
                  child: _buildColorButton(
                    context,
                    'Ícone',
                    iconColor,
                    () async {
                      final color = await showDialog<Color>(
                        context: context,
                        builder: (context) => ColorPickerDialog(
                          initialColor: iconColor,
                          title: 'Cor de Ícone - $title',
                        ),
                      );
                      if (color != null) {
                        await ThemeService.saveCustomColor(
                          '${barType}_icon_color',
                          color,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Cor de ícone salva!'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                          setState(() {});
                        }
                      }
                    },
                    isMobile,
                    colors,
                  ),
                ),
                SizedBox(width: isMobile ? 8 : 12),
                IconButton(
                  icon: Icon(Icons.restore, size: 18, color: colors.textSecondary),
                  tooltip: 'Restaurar padrão',
                  onPressed: () async {
                    await ThemeService.removeCustomColor('${barType}_background_color');
                    await ThemeService.removeCustomColor('${barType}_text_color');
                    await ThemeService.removeCustomColor('${barType}_icon_color');
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Cores restauradas para o padrão!'),
                          duration: Duration(seconds: 1),
                        ),
                      );
                      // Forçar rebuild
                      (context as Element).markNeedsBuild();
                    }
                  },
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildColorButton(
    BuildContext context,
    String label,
    Color color,
    VoidCallback onTap,
    bool isMobile,
    TFSemanticColors colors,
  ) {
    final hex =
        '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: EdgeInsets.all(isMobile ? 8 : 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.borderDefault, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: _getContrastColor(color),
                fontSize: isMobile ? 11 : 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: isMobile ? 4 : 6),
            Text(
              hex,
              style: TextStyle(
                color: _getContrastColor(color),
                fontSize: isMobile ? 9 : 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getContrastColor(Color color) {
    return color.computeLuminance() > 0.5 ? Colors.black : Colors.white;
  }

  Widget _buildCadastroCard(
    BuildContext context, {
    required TFSemanticColors colors,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
    required bool isMobile,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _HoverCard(
      colors: colors,
      onTap: onTap,
      isMobile: isMobile,
      child: Container(
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Topo com ícone e seta
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: isMobile ? 40 : 44,
                  height: isMobile ? 40 : 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: isDark ? 0.22 : 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    color: color,
                    size: isMobile ? 20 : 22,
                  ),
                ),
                _HoverIcon(
                  icon: Icons.arrow_forward,
                  color: colors.textMuted,
                  hoverColor: colors.primary,
                  size: isMobile ? 16 : 18,
                ),
              ],
            ),
            SizedBox(height: isMobile ? 8 : 10),
            // Título
            Text(
              title,
              style: TextStyle(
                fontSize: isMobile ? 14 : 15,
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: isMobile ? 3 : 4),
            // Descrição
            Text(
              subtitle,
              style: TextStyle(
                fontSize: isMobile ? 11 : 12,
                color: colors.textSecondary,
                height: 1.3,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ClaroPreferenceCard extends StatefulWidget {
  final FocusNode focusNode;
  final IconData icon;
  final String title;
  final Widget Function(BuildContext context, TextStyle subtitleStyle)
      subtitleBuilder;
  final VoidCallback onTap;

  const _ClaroPreferenceCard({
    required this.focusNode,
    required this.icon,
    required this.title,
    required this.subtitleBuilder,
    required this.onTap,
  });

  @override
  State<_ClaroPreferenceCard> createState() => _ClaroPreferenceCardState();
}

class _ClaroPreferenceCardState extends State<_ClaroPreferenceCard> {
  bool _isHovered = false;
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final elevation = tfTheme.elevation;
    final motion = tfTheme.motion;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.maxWidth;
        final isCompact = localWidth < 460.0;
        final isTight = localWidth < 360.0 && textScale >= 1.35;

        final horizontalPad =
            isTight ? spacing.md : (isCompact ? spacing.lg : spacing.xl);
        final verticalPad =
            isTight ? spacing.md : (isCompact ? spacing.lg : spacing.xl);
        final iconBoxSize = isTight ? 40.0 : (isCompact ? 48.0 : 52.0);
        final iconSize = isTight ? 20.0 : 24.0;
        final contentGap = isTight ? spacing.md : spacing.lg;

        final titleStyle =
            (isCompact ? typography.cardTitle : typography.sectionTitle)
                .copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w600,
        );
        final subtitleStyle =
            (isCompact ? typography.bodyMedium : typography.bodyLarge).copyWith(
          color: colors.textSecondary,
        );

        final borderColor = _isFocused
            ? colors.borderFocus
            : (_isHovered ? colors.borderStrong : colors.borderDefault);
        final borderWidth =
            _isFocused ? borders.widthFocus : borders.widthSubtle;

        return Semantics(
          button: true,
          container: true,
          child: AnimatedContainer(
            duration: motion.fast,
            curve: motion.standardCurve,
            decoration: BoxDecoration(
              color: _isHovered ? colors.surfaceElevated : colors.surface,
              borderRadius: radius.borderLg,
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: _isFocused
                  ? [
                      ...elevation.raised,
                      BoxShadow(
                        color: colors.focus,
                        blurRadius: 0,
                        spreadRadius: 2,
                      ),
                    ]
                  : elevation.raised,
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: radius.borderLg,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                focusNode: widget.focusNode,
                onTap: widget.onTap,
                onHover: (hovered) {
                  if (_isHovered != hovered) {
                    setState(() => _isHovered = hovered);
                  }
                },
                onFocusChange: (focused) {
                  if (_isFocused != focused) {
                    setState(() => _isFocused = focused);
                  }
                },
                hoverColor: colors.hover,
                focusColor: colors.focus,
                borderRadius: radius.borderLg,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: verticalPad,
                  ),
                  child: Row(
                    crossAxisAlignment: isTight
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: iconBoxSize,
                        height: iconBoxSize,
                        decoration: BoxDecoration(
                          color: colors.infoBackground,
                          borderRadius: radius.borderMd,
                        ),
                        child: Icon(
                          widget.icon,
                          color: colors.primary,
                          size: iconSize,
                        ),
                      ),
                      SizedBox(width: contentGap),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.title, style: titleStyle),
                            SizedBox(height: spacing.xs),
                            widget.subtitleBuilder(context, subtitleStyle),
                          ],
                        ),
                      ),
                      SizedBox(width: spacing.sm),
                      Padding(
                        padding: EdgeInsets.only(
                          top: isTight ? spacing.xs : 0,
                        ),
                        child: Icon(
                          TFIcons.chevronRight,
                          color: colors.textSecondary,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ClaroSelectionDialog extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget body;
  final VoidCallback onClose;

  const _ClaroSelectionDialog({
    required this.title,
    required this.icon,
    required this.body,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final elevation = tfTheme.elevation;

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final localWidth = constraints.maxWidth;
          final localHeight = constraints.maxHeight;
          final dialogWidth = localWidth < 460.0 ? localWidth : 460.0;
          final isNarrow = dialogWidth < 400.0;
          final isTightHeight = localHeight < 420.0;
          final isUltraCompactHeight = localHeight < 280.0;

          final horizontalPad = isNarrow ? spacing.lg : spacing.xxl;
          final headerVerticalPad = isTightHeight ? spacing.md : spacing.lg;
          final bodyVerticalPad = isTightHeight ? spacing.md : spacing.lg;
          final footerVerticalPad = isTightHeight ? spacing.sm : spacing.md;

          final header = Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: headerVerticalPad,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: isNarrow ? 36.0 : 40.0,
                  height: isNarrow ? 36.0 : 40.0,
                  decoration: BoxDecoration(
                    color: colors.infoBackground,
                    borderRadius: radius.borderSm,
                  ),
                  child: Icon(
                    icon,
                    size: isNarrow ? 18.0 : 20.0,
                    color: colors.primary,
                  ),
                ),
                SizedBox(width: spacing.md),
                Expanded(
                  child: Text(
                    title,
                    style: typography.sectionTitle.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          );

          final closeButtonStyle = OutlinedButton.styleFrom(
            foregroundColor: colors.textPrimary,
            backgroundColor: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: radius.borderSm,
            ),
            minimumSize: const Size(0, 44),
            padding: EdgeInsets.symmetric(
              horizontal: spacing.lg,
              vertical: spacing.sm,
            ),
            textStyle: typography.labelLarge,
          ).copyWith(
            side: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.focused)) {
                return borders.sideFocus(colors.borderFocus);
              }
              if (states.contains(WidgetState.hovered)) {
                return borders.sideSubtle(colors.borderStrong);
              }
              return borders.sideSubtle(colors.borderDefault);
            }),
            overlayColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.focused)) {
                return colors.focus;
              }
              if (states.contains(WidgetState.hovered)) {
                return colors.hover;
              }
              return null;
            }),
          );

          final footer = Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: footerVerticalPad,
            ),
            color: colors.surfaceSecondary.withValues(alpha: 0.5),
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              children: [
                OutlinedButton(
                  onPressed: onClose,
                  style: closeButtonStyle,
                  child: const Text('Fechar'),
                ),
              ],
            ),
          );

          final Widget dialogContent;
          if (isUltraCompactHeight) {
            dialogContent = SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Divider(height: 1, thickness: 1, color: colors.borderSubtle),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: bodyVerticalPad,
                    ),
                    child: body,
                  ),
                  Divider(height: 1, thickness: 1, color: colors.borderSubtle),
                  footer,
                ],
              ),
            );
          } else {
            dialogContent = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Divider(height: 1, thickness: 1, color: colors.borderSubtle),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: bodyVerticalPad,
                    ),
                    child: body,
                  ),
                ),
                Divider(height: 1, thickness: 1, color: colors.borderSubtle),
                footer,
              ],
            );
          }

          return ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: dialogWidth,
              maxHeight: localHeight,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius.borderLg,
                boxShadow: elevation.overlay,
              ),
              child: Material(
                key: const Key('claro_selection_dialog_surface'),
                color: colors.surfaceElevated,
                shape: RoundedRectangleBorder(
                  borderRadius: radius.borderLg,
                  side: borders.sideSubtle(colors.borderDefault),
                ),
                clipBehavior: Clip.antiAlias,
                child: dialogContent,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ClaroSelectionOptionTile extends StatefulWidget {
  final String label;
  final String? description;
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final bool isSelected;
  final bool autofocus;
  final VoidCallback onTap;

  const _ClaroSelectionOptionTile({
    required this.label,
    this.description,
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.isSelected,
    required this.autofocus,
    required this.onTap,
  });

  @override
  State<_ClaroSelectionOptionTile> createState() =>
      _ClaroSelectionOptionTileState();
}

class _ClaroSelectionOptionTileState extends State<_ClaroSelectionOptionTile> {
  bool _isHovered = false;
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final motion = tfTheme.motion;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.maxWidth;
        final isCompact = localWidth < 320.0;
        final isTight = localWidth < 320.0 && textScale >= 1.35;

        final backgroundColor = widget.isSelected
            ? colors.selected
            : (_isHovered ? colors.surfaceSecondary : colors.surface);
        final borderColor = _isFocused
            ? colors.borderFocus
            : (widget.isSelected
                ? colors.primary
                : (_isHovered ? colors.borderStrong : colors.borderDefault));
        final borderWidth = (_isFocused || widget.isSelected)
            ? borders.widthStrong
            : borders.widthSubtle;

        final iconContainerSize = isTight ? 32.0 : 36.0;
        final iconSize = isTight ? 18.0 : 20.0;
        final alignTop = widget.description != null || isTight;

        return Semantics(
          button: true,
          selected: widget.isSelected,
          inMutuallyExclusiveGroup: true,
          child: AnimatedContainer(
            duration: motion.fast,
            curve: motion.standardCurve,
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: radius.borderMd,
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: _isFocused
                  ? [
                      BoxShadow(
                        color: colors.focus,
                        blurRadius: 0,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: radius.borderMd,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                autofocus: widget.autofocus,
                onTap: widget.onTap,
                onHover: (hovered) {
                  if (_isHovered != hovered) {
                    setState(() => _isHovered = hovered);
                  }
                },
                onFocusChange: (focused) {
                  if (_isFocused != focused) {
                    setState(() => _isFocused = focused);
                  }
                },
                hoverColor: colors.hover,
                focusColor: colors.focus,
                borderRadius: radius.borderMd,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48.0),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? spacing.md : spacing.lg,
                      vertical: spacing.md,
                    ),
                    child: Row(
                      crossAxisAlignment: alignTop
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: iconContainerSize,
                          height: iconContainerSize,
                          decoration: BoxDecoration(
                            color: widget.iconBackground,
                            borderRadius: radius.borderSm,
                          ),
                          child: Icon(
                            widget.icon,
                            size: iconSize,
                            color: widget.iconColor,
                          ),
                        ),
                        SizedBox(width: spacing.md),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.label,
                                style: typography.cardTitle.copyWith(
                                  fontWeight: widget.isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: widget.isSelected
                                      ? colors.primaryPressed
                                      : colors.textPrimary,
                                ),
                              ),
                              if (widget.description != null) ...[
                                SizedBox(height: spacing.xs),
                                Text(
                                  widget.description!,
                                  style: typography.bodySmall.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        Padding(
                          padding: EdgeInsets.only(
                            top: alignTop ? spacing.xs : 0,
                          ),
                          child: Icon(
                            widget.isSelected
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            size: 20,
                            color: widget.isSelected
                                ? colors.primary
                                : colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// Widget para card com efeito hover
class _HoverCard extends StatefulWidget {
  final TFSemanticColors colors;
  final Widget child;
  final VoidCallback onTap;
  final bool isMobile;

  const _HoverCard({
    required this.colors,
    required this.child,
    required this.onTap,
    required this.isMobile,
  });

  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: _isHovered ? widget.colors.surfaceElevated : widget.colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isHovered
                ? widget.colors.primary.withValues(alpha: 0.55)
                : widget.colors.borderDefault,
            width: _isHovered ? 1.5 : 1.0,
          ),
          boxShadow: _isHovered
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.04),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(16),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

// Widget para ícone com mudança de cor no hover
class _HoverIcon extends StatefulWidget {
  final IconData icon;
  final Color color;
  final Color hoverColor;
  final double size;

  const _HoverIcon({
    required this.icon,
    required this.color,
    required this.hoverColor,
    required this.size,
  });

  @override
  State<_HoverIcon> createState() => _HoverIconState();
}

class _HoverIconState extends State<_HoverIcon> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        child: Icon(
          widget.icon,
          color: _isHovered ? widget.hoverColor : widget.color,
          size: widget.size,
        ),
      ),
    );
  }
}

