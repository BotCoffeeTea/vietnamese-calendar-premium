import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/firebase_sync_models.dart';

/// Màn hình nhật ký hoạt động đồng bộ và chẩn đoán.
///
/// Chỉ hiển thị thời điểm, trạng thái, bộ đếm, App Check (bật/debug) và lịch
/// sử gần đây; không hiển thị mã App Check, khóa hay dữ liệu cá nhân.
class FirebaseSyncDiagnosticsScreen extends ConsumerStatefulWidget {
  const FirebaseSyncDiagnosticsScreen({super.key});

  @override
  ConsumerState<FirebaseSyncDiagnosticsScreen> createState() =>
      _FirebaseSyncDiagnosticsScreenState();
}

class _FirebaseSyncDiagnosticsScreenState
    extends ConsumerState<FirebaseSyncDiagnosticsScreen> {
  FirebaseSyncDiagnostics? _diagnostics;
  bool _loading = true;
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
      final diagnostics =
          await ref.read(firebaseSyncEngineProvider).diagnostics();
      if (!mounted) return;
      setState(() {
        _diagnostics = diagnostics;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _diagnostics = null;
        _error = 'Không đọc được nhật ký đồng bộ. Hãy thử lại.';
        _loading = false;
      });
    }
  }

  Future<void> _copyDiagnostics() async {
    final diagnostics = _diagnostics;
    if (diagnostics == null) return;
    await Clipboard.setData(
      ClipboardData(text: diagnostics.toDiagnosticText()),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép chẩn đoán đồng bộ.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final diagnostics = _diagnostics;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhật ký đồng bộ'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Sao chép chẩn đoán',
            onPressed:
                diagnostics == null || _loading ? null : _copyDiagnostics,
            icon: const Icon(Icons.copy_all_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child:
            _loading
                ? const LoadingView(label: 'Đang đọc nhật ký đồng bộ…')
                : _error != null
                ? ErrorView(message: _error!, onRetry: _load)
                : diagnostics == null
                ? EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Chưa có nhật ký đồng bộ',
                  message: 'Chưa đọc được dữ liệu chẩn đoán.',
                  action: OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Làm mới'),
                  ),
                )
                : _buildBody(diagnostics),
      ),
    );
  }

  Widget _buildBody(FirebaseSyncDiagnostics diagnostics) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = diagnostics.status;
    final errors = diagnostics.recentErrors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
      children: [
        const SectionTitle(
          title: 'Chẩn đoán đồng bộ',
          subtitle: 'Không hiển thị mã App Check, khóa hay dữ liệu cá nhân',
        ),
        const SizedBox(height: 10),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _statusIcon(status.state),
                    color: _statusColor(scheme, status.state),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      status.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (status.message != null &&
                  status.message!.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  status.message!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _DiagnosticRow(
                label: 'Đồng bộ gần nhất',
                value: _lastSyncLabel(status.lastSyncAt),
              ),
              _DiagnosticRow(
                label: 'Bản ghi chờ đẩy',
                value: '${status.pendingRecords}',
              ),
              _DiagnosticRow(
                label: 'Xung đột đã ghi',
                value: '${status.conflictCount}',
              ),
              _DiagnosticRow(
                label: 'Số vault',
                value: '${diagnostics.vaultCount}',
              ),
              _DiagnosticRow(
                label: 'Thiết bị hiện tại',
                value: diagnostics.currentDeviceLabel,
              ),
              _DiagnosticRow(
                label: 'Số thiết bị',
                value: '${diagnostics.deviceCount}',
              ),
              _DiagnosticRow(
                label: 'App Check',
                value: diagnostics.appCheckLabel,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Làm mới'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _copyDiagnostics,
                    icon: const Icon(Icons.copy_all_rounded),
                    label: const Text('Sao chép chẩn đoán'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionTitle(
          title: 'Lỗi gần đây',
          subtitle: 'Đã phân loại theo nguyên nhân',
        ),
        const SizedBox(height: 10),
        if (errors.isEmpty)
          const SurfaceCard(
            child: _EmptyRow(
              icon: Icons.check_circle_outline_rounded,
              message: 'Không có lỗi gần đây.',
            ),
          )
        else
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              children: [
                for (var index = 0; index < errors.length; index++) ...[
                  _ErrorRow(entry: errors[index]),
                  if (index < errors.length - 1) const Divider(height: 20),
                ],
              ],
            ),
          ),
        const SizedBox(height: 18),
        const SectionTitle(
          title: 'Bản ghi Firestore bị từ chối',
          subtitle:
              'Phát lại/sai revision hoặc metadata — chỉ metadata, '
              'không có khóa hay plaintext',
        ),
        const SizedBox(height: 10),
        if (diagnostics.rejections.isEmpty)
          const SurfaceCard(
            child: _EmptyRow(
              icon: Icons.verified_outlined,
              message: 'Chưa có bản ghi nào bị từ chối.',
            ),
          )
        else
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              children: [
                for (
                  var index = 0;
                  index < diagnostics.rejections.length;
                  index++
                ) ...[
                  _RejectionRow(entry: diagnostics.rejections[index]),
                  if (index < diagnostics.rejections.length - 1)
                    const Divider(height: 20),
                ],
              ],
            ),
          ),
        const SizedBox(height: 18),
        const SectionTitle(
          title: 'Lịch sử đồng bộ gần đây',
          subtitle: 'Các lần đồng bộ tự động và thủ công',
        ),
        const SizedBox(height: 10),
        if (diagnostics.activity.isEmpty)
          SurfaceCard(
            child: Column(
              children: [
                Icon(
                  Icons.history_toggle_off_rounded,
                  size: 40,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  'Chưa có lần đồng bộ nào.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Lịch sử sẽ hiển thị sau lần đồng bộ đầu tiên.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              children: [
                for (
                  var index = 0;
                  index < diagnostics.activity.length;
                  index++
                ) ...[
                  _ActivityRow(entry: diagnostics.activity[index]),
                  if (index < diagnostics.activity.length - 1)
                    const Divider(height: 20),
                ],
              ],
            ),
          ),
        const SizedBox(height: 18),
        SurfaceCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.privacy_tip_outlined,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bản sao chép chẩn đoán chỉ gồm thời điểm, trạng thái, số '
                  'liệu, App Check và lịch sử gần đây; không gồm mã App Check, '
                  'khóa, token hay nội dung sự kiện, ghi chú hay văn khấn.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  IconData _statusIcon(FirebaseSyncState state) {
    if (state == FirebaseSyncState.synced) return Icons.check_circle_rounded;
    if (state == FirebaseSyncState.waitingForNetwork ||
        state == FirebaseSyncState.conflict ||
        state == FirebaseSyncState.notConfigured) {
      return Icons.warning_amber_rounded;
    }
    if (state == FirebaseSyncState.notSignedIn ||
        state == FirebaseSyncState.signedIn ||
        state == FirebaseSyncState.connecting ||
        state == FirebaseSyncState.syncing) {
      return Icons.info_outline_rounded;
    }
    return Icons.error_rounded;
  }

  Color _statusColor(ColorScheme scheme, FirebaseSyncState state) {
    if (state == FirebaseSyncState.synced) return scheme.primary;
    if (state == FirebaseSyncState.waitingForNetwork ||
        state == FirebaseSyncState.conflict ||
        state == FirebaseSyncState.notConfigured) {
      return scheme.tertiary;
    }
    if (state == FirebaseSyncState.notSignedIn ||
        state == FirebaseSyncState.signedIn ||
        state == FirebaseSyncState.connecting ||
        state == FirebaseSyncState.syncing) {
      return scheme.onSurfaceVariant;
    }
    return scheme.error;
  }

  String _lastSyncLabel(DateTime? lastSync) {
    if (lastSync == null) return 'Chưa đồng bộ';
    return '${_relativeTime(lastSync)} (${_formatDate(lastSync)})';
  }
}

class _DiagnosticRow extends StatelessWidget {
  const _DiagnosticRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorRow extends StatelessWidget {
  const _ErrorRow({required this.entry});

  final SyncActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final message = entry.message;
    final time = _relativeTime(
      DateTime.fromMillisecondsSinceEpoch(entry.timestamp),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.error_outline_rounded, size: 20, color: scheme.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                entry.categoryLabel,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              time,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        if (message != null && message.isNotEmpty) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RejectionRow extends StatelessWidget {
  const _RejectionRow({required this.entry});

  final SyncRejectedRecord entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final when = DateTime.fromMillisecondsSinceEpoch(entry.detectedAt);
    final known = entry.knownRevision;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            Icons.replay_circle_filled_outlined,
            size: 20,
            color: scheme.tertiary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.reasonLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${entry.recordType} • ${entry.recordId}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Revision Firestore: ${entry.remoteRevision}'
                '${known == null ? '' : ' • đã biết: $known'}'
                ' • ${_relativeTime(when)}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.entry});

  final SyncActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final message = entry.message;
    final when = DateTime.fromMillisecondsSinceEpoch(entry.timestamp);
    final color = _entryColor(scheme, entry.state);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(_entryIcon(entry.state), size: 20, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.state.label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (message != null && message.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 2),
              Text(
                '${entry.categoryLabel} • ${_relativeTime(when)}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

IconData _entryIcon(FirebaseSyncState state) {
  if (state == FirebaseSyncState.synced) return Icons.check_circle_rounded;
  if (state == FirebaseSyncState.waitingForNetwork ||
      state == FirebaseSyncState.conflict ||
      state == FirebaseSyncState.notConfigured) {
    return Icons.warning_amber_rounded;
  }
  if (state == FirebaseSyncState.notSignedIn ||
      state == FirebaseSyncState.signedIn ||
      state == FirebaseSyncState.connecting ||
      state == FirebaseSyncState.syncing) {
    return Icons.info_outline_rounded;
  }
  return Icons.error_rounded;
}

Color _entryColor(ColorScheme scheme, FirebaseSyncState state) {
  if (state == FirebaseSyncState.synced) return scheme.primary;
  if (state == FirebaseSyncState.waitingForNetwork ||
      state == FirebaseSyncState.conflict ||
      state == FirebaseSyncState.notConfigured) {
    return scheme.tertiary;
  }
  if (state == FirebaseSyncState.notSignedIn ||
      state == FirebaseSyncState.signedIn ||
      state == FirebaseSyncState.connecting ||
      state == FirebaseSyncState.syncing) {
    return scheme.onSurfaceVariant;
  }
  return scheme.error;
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

String _formatDate(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$hour:$minute $day/$month/${value.year}';
}
