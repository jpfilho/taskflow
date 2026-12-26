import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../domain/models/prompt_version.dart';

class PromptVersionHistoryScreen extends StatelessWidget {
  final List<PromptVersion> versions;
  final PromptVersion? currentVersion;
  final ValueChanged<PromptVersion> onRestoreVersion;

  const PromptVersionHistoryScreen({
    super.key,
    required this.versions,
    this.currentVersion,
    required this.onRestoreVersion,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final DateFormat formatter = DateFormat('dd/MM/yyyy HH:mm');

    final sortedVersions = List<PromptVersion>.from(versions)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: colors.borderDefault),
        ),
        title: Text(
          'Histórico de Versões',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
        ),
      ),
      body: sortedVersions.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, size: 44, color: colors.textMuted),
                  const SizedBox(height: 10),
                  Text(
                    'Nenhuma versão salva encontrada.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: sortedVersions.length,
              itemBuilder: (context, index) {
                final ver = sortedVersions[index];
                final isCurrent =
                    currentVersion != null && ver.prompt == currentVersion!.prompt;

                return Container(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                    border: Border.all(
                      color: isCurrent ? colors.primary : colors.borderDefault,
                      width: isCurrent ? 1.5 : 1,
                    ),
                  ),
                  child: ExpansionTile(
                    tilePadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    title: Row(
                      children: [
                        Text(
                          'Versão em ${formatter.format(ver.createdAt)}',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                        ),
                        if (isCurrent) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.infoBackground,
                              borderRadius: BorderRadius.circular(TFRadius.r4),
                              border: Border.all(color: colors.info),
                            ),
                            child: Text(
                              'Ativa',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: colors.primary,
                                  ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        ver.changeNote.isNotEmpty
                            ? ver.changeNote
                            : 'Sem observações.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: colors.textSecondary,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: colors.background,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                                border: Border.all(color: colors.borderDefault),
                              ),
                              child: SelectableText(
                                ver.prompt,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11.5,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            if (!isCurrent) ...[
                              const SizedBox(height: 12),
                              Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.icon(
                                  icon: const Icon(
                                    Icons.settings_backup_restore,
                                    size: 16,
                                  ),
                                  label: const Text('Restaurar esta versão'),
                                  onPressed: () =>
                                      _confirmRestore(context, ver),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  void _confirmRestore(BuildContext context, PromptVersion version) {
    final colors = context.tfColors;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.surfaceElevated,
        title: Text(
          'Restaurar Versão',
          style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
        ),
        content: Text(
          'Deseja restaurar este prompt? Ele substituirá o prompt final atual na tela de edição.',
          style: Theme.of(dialogContext)
              .textTheme
              .bodyMedium
              ?.copyWith(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancelar',
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              onRestoreVersion(version);
              Navigator.pop(context);
            },
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
  }
}
