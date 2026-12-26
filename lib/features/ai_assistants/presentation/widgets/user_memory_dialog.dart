import 'package:flutter/material.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../data/services/taskflow_ai_gateway_service.dart';

class UserMemoryDialog extends StatefulWidget {
  final TaskflowAiGatewayService gatewayService;
  final ValueChanged<int>? onFactsCountChanged;

  const UserMemoryDialog({
    super.key,
    required this.gatewayService,
    this.onFactsCountChanged,
  });

  @override
  State<UserMemoryDialog> createState() => _UserMemoryDialogState();
}

class _UserMemoryDialogState extends State<UserMemoryDialog> {
  final _factController = TextEditingController();
  String _selectedCategory = 'preferencia';
  List<AiUserMemoryFact> _facts = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _loadFacts();
  }

  @override
  void dispose() {
    _factController.dispose();
    super.dispose();
  }

  Future<void> _loadFacts() async {
    setState(() => _isLoading = true);
    final snap = await widget.gatewayService.getUserMemory();
    if (!mounted) return;
    setState(() {
      _facts = snap.facts;
      _isLoading = false;
    });
    widget.onFactsCountChanged?.call(_facts.length);
  }

  Future<void> _addFact() async {
    final text = _factController.text.trim();
    if (text.isEmpty || _isSaving) return;
    setState(() {
      _isSaving = true;
      _errorMsg = null;
    });
    try {
      final updated = await widget.gatewayService.addUserMemoryFact(
        text,
        category: _selectedCategory,
      );
      if (!mounted) return;
      _factController.clear();
      setState(() {
        _facts = updated;
        _isSaving = false;
      });
      widget.onFactsCountChanged?.call(_facts.length);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMsg = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _deleteFact(String? factId) async {
    try {
      final updated =
          await widget.gatewayService.deleteUserMemoryFact(factId: factId);
      if (!mounted) return;
      setState(() => _facts = updated);
      widget.onFactsCountChanged?.call(_facts.length);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? colors.info : colors.primary;

    return AlertDialog(
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r12),
        side: BorderSide(color: colors.borderDefault),
      ),
      title: Row(
        children: [
          Icon(Icons.psychology_alt_outlined, color: accent, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Memória Pessoal do Usuário',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
            ),
          ),
          if (_facts.isNotEmpty)
            TextButton.icon(
              onPressed: () => _deleteFact(null),
              icon: Icon(Icons.delete_sweep_outlined,
                  size: 16, color: colors.danger),
              label: Text(
                'Limpar tudo',
                style: TextStyle(fontSize: 12, color: colors.danger),
              ),
            ),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.infoBackground,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Text(
                'Estas preferências e contextos pertencem exclusivamente ao seu usuário logado e são lembrados por todos os assistentes (você também pode pedir no chat: "Lembre que acompanho prioritariamente a SE Teresina").',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: colors.textPrimary,
                    ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 145,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    isExpanded: true,
                    dropdownColor: colors.surfaceElevated,
                    decoration: InputDecoration(
                      labelText: 'Categoria',
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      filled: true,
                      fillColor: colors.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                        borderSide: BorderSide(color: colors.borderDefault),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'preferencia',
                        child: Text('Preferência'),
                      ),
                      DropdownMenuItem(
                        value: 'operacional',
                        child: Text('Operacional'),
                      ),
                      DropdownMenuItem(
                        value: 'equipamento',
                        child: Text('Equipamento'),
                      ),
                      DropdownMenuItem(
                        value: 'formato',
                        child: Text('Formato'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedCategory = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _factController,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          color: colors.textPrimary,
                        ),
                    decoration: InputDecoration(
                      labelText: 'Nova lembrança para seus assistentes',
                      hintText:
                          'Ex.: Prefiro tabelas compactas e foco na SE Teresina (TSD)',
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      filled: true,
                      fillColor: colors.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                        borderSide: BorderSide(color: colors.borderDefault),
                      ),
                    ),
                    onSubmitted: (_) => _addFact(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _isSaving ? null : _addFact,
                  child: const Text('Adicionar'),
                ),
              ],
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 6),
              Text(
                _errorMsg!,
                style: TextStyle(fontSize: 12, color: colors.danger),
              ),
            ],
            const SizedBox(height: 12),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _facts.isEmpty
                      ? Center(
                          child: Text(
                            'Nenhuma memória salva para o seu usuário ainda.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colors.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _facts.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (ctx, idx) {
                            final fact = _facts[idx];
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius:
                                    BorderRadius.circular(TFRadius.r8),
                                border:
                                    Border.all(color: colors.borderDefault),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceSecondary,
                                      borderRadius:
                                          BorderRadius.circular(TFRadius.r4),
                                    ),
                                    child: Text(
                                      fact.category.toUpperCase(),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      fact.text,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontSize: 12.5,
                                            color: colors.textPrimary,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.close,
                                      size: 16,
                                      color: colors.textSecondary,
                                    ),
                                    tooltip: 'Remover memória',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _deleteFact(fact.id),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton.tonal(
          onPressed: () => Navigator.pop(context),
          child: const Text('Concluir'),
        ),
      ],
    );
  }
}
