import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/firebase_sync_models.dart';

/// Danh sách vault của tài khoản: tạo, chọn, đổi tên và xóa vault.
class FirebaseSyncVaultsScreen extends ConsumerStatefulWidget {
  const FirebaseSyncVaultsScreen({super.key});

  @override
  ConsumerState<FirebaseSyncVaultsScreen> createState() =>
      _FirebaseSyncVaultsScreenState();
}

class _FirebaseSyncVaultsScreenState
    extends ConsumerState<FirebaseSyncVaultsScreen> {
  List<SyncVaultSummary> _vaults = const <SyncVaultSummary>[];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final vaults = await ref.read(firebaseSyncEngineProvider).listVaults();
      if (!mounted) return;
      setState(() {
        _vaults = vaults;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Không tải được danh sách vault. Hãy thử lại.';
      });
    }
  }

  Future<void> _run(String label, Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askVaultName({
    required String title,
    required String initial,
    required String confirmLabel,
  }) async {
    var value = initial;
    String? errorText;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final theme = Theme.of(context);
            void submit() {
              final trimmed = value.trim();
              if (trimmed.isEmpty) {
                setDialogState(() => errorText = 'Hãy nhập tên vault.');
                return;
              }
              Navigator.pop(dialogContext, trimmed);
            }

            return AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: initial,
                      autofocus: true,
                      maxLength: 80,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: 'Tên vault',
                        hintText: 'Ví dụ: Gia đình, Công việc',
                        errorText: errorText,
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                      ),
                      onChanged: (text) => value = text,
                      onFieldSubmitted: (_) => submit(),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Mỗi vault có khóa riêng. Nếu mất hết thiết bị và khóa '
                      'khôi phục của một vault, dữ liệu của vault đó có thể '
                      'không phục hồi được.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Hủy'),
                ),
                FilledButton(onPressed: submit, child: Text(confirmLabel)),
              ],
            );
          },
        );
      },
    );
    return result;
  }

  Future<bool> _confirmDeleteVault(SyncVaultSummary vault) async {
    var checked = false;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final theme = Theme.of(context);
            final scheme = theme.colorScheme;
            return AlertDialog(
              title: const Text('Xóa vault?'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vault “${vault.displayName}” cùng toàn bộ thiết bị, bản '
                      'ghi mã hóa, metadata và mã liên kết trên Firestore sẽ '
                      'bị xóa. Dữ liệu ứng dụng trên máy vẫn còn. Hành động '
                      'này không thể hoàn tác.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Nếu mất hết thiết bị và khóa khôi phục, dữ liệu E2EE '
                      'của vault này có thể không phục hồi được.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      value: checked,
                      onChanged: (value) {
                        setDialogState(() => checked = value ?? false);
                      },
                      title: const Text(
                        'Tôi đã có khóa khôi phục hoặc mã liên kết của vault '
                        'này',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: checked
                      ? () => Navigator.pop(dialogContext, true)
                      : null,
                  child: const Text('Xóa vault'),
                ),
              ],
            );
          },
        );
      },
    );
    return result == true;
  }

  Future<void> _createVault() async {
    final name = await _askVaultName(
      title: 'Tạo vault mới',
      initial: 'Vault mới',
      confirmLabel: 'Tạo vault',
    );
    if (name == null) return;
    await _run('Đang tạo vault mới…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final vault = await engine.createVault(name);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã tạo và chọn vault “${vault.displayName}”.')),
      );
    });
  }

  Future<void> _selectVault(SyncVaultSummary vault) async {
    await _run('Đang chọn vault…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.selectVault(vault.vaultId);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã chọn vault “${vault.displayName}”.')),
      );
    });
  }

  Future<void> _renameVault(SyncVaultSummary vault) async {
    final name = await _askVaultName(
      title: 'Đổi tên vault',
      initial: vault.name.trim().isEmpty ? vault.displayName : vault.name,
      confirmLabel: 'Lưu',
    );
    if (name == null) return;
    await _run('Đang đổi tên vault…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.renameVault(vault.vaultId, name);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đổi tên vault.')),
      );
    });
  }

  Future<void> _deleteVault(SyncVaultSummary vault) async {
    final confirmed = await _confirmDeleteVault(vault);
    if (!confirmed) return;
    await _run('Đang xóa vault khỏi Firestore…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.deleteVault(vault.vaultId, confirmed: true);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xóa vault “${vault.displayName}”.')),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault của tôi'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _loading || _busy ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading || _busy ? null : _createVault,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tạo vault'),
      ),
      body: SafeArea(
        child: _loading
            ? const LoadingView(label: 'Đang tải danh sách vault…')
            : _error != null
                ? ErrorView(message: _error!, onRetry: _load)
                : _vaults.isEmpty
                    ? EmptyState(
                        icon: Icons.lock_outline_rounded,
                        title: 'Chưa có vault',
                        message:
                            'Tạo vault mới để đồng bộ dữ liệu mã hóa đầu cuối '
                            'trên Firestore. Ứng dụng vẫn dùng bình thường '
                            'khi offline.',
                        action: FilledButton.icon(
                          onPressed: _busy ? null : _createVault,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Tạo vault'),
                        ),
                      )
                    : _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      children: [
        SurfaceCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline_rounded, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Mỗi vault có khóa và dữ liệu mã hóa riêng. Chọn vault nào '
                  'thì ứng dụng đồng bộ dữ liệu trên máy vào vault đó. Nếu mất '
                  'hết thiết bị và khóa khôi phục của một vault, dữ liệu của '
                  'vault đó có thể không phục hồi được.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionTitle(
          title: 'Danh sách vault',
          subtitle: 'Chọn vault hiện tại, đổi tên hoặc xóa',
        ),
        const SizedBox(height: 10),
        for (var index = 0; index < _vaults.length; index++) ...[
          _VaultCard(
            vault: _vaults[index],
            busy: _busy,
            onSelect: () => _selectVault(_vaults[index]),
            onRename: () => _renameVault(_vaults[index]),
            onDelete: () => _deleteVault(_vaults[index]),
          ),
          if (index < _vaults.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _VaultCard extends StatelessWidget {
  const _VaultCard({
    required this.vault,
    required this.busy,
    required this.onSelect,
    required this.onRename,
    required this.onDelete,
  });

  final SyncVaultSummary vault;
  final bool busy;
  final VoidCallback onSelect;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final updated = vault.updatedAt > 0
        ? _relativeTime(
            DateTime.fromMillisecondsSinceEpoch(vault.updatedAt),
          )
        : 'chưa rõ';
    return SurfaceCard(
      borderColor: vault.isCurrent ? scheme.primary : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                vault.isCurrent
                    ? Icons.lock_rounded
                    : Icons.lock_outline_rounded,
                color: vault.isCurrent
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  vault.displayName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (vault.isCurrent)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: scheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Vault hiện tại',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${vault.deviceCount} thiết bị • cập nhật $updated',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (!vault.hasLocalKey) ...[
            const SizedBox(height: 4),
            Text(
              'Thiết bị này chưa có khóa của vault; cần khóa khôi phục hoặc '
              'mã liên kết để mở khóa khi đồng bộ.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.tertiary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!vault.isCurrent)
                FilledButton.tonalIcon(
                  onPressed: busy ? null : onSelect,
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Chọn vault'),
                ),
              TextButton.icon(
                onPressed: busy ? null : onRename,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Đổi tên'),
              ),
              TextButton.icon(
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Xóa'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _relativeTime(DateTime value) {
  final now = DateTime.now();
  final diff = now.difference(value);
  if (diff.isNegative || diff.inSeconds < 60) return 'vừa xong';
  if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
  if (diff.inHours < 24) return '${diff.inHours} giờ trước';
  if (diff.inDays < 30) return '${diff.inDays} ngày trước';
  final months = diff.inDays ~/ 30;
  if (months < 12) return '$months tháng trước';
  return '${diff.inDays ~/ 365} năm trước';
}
