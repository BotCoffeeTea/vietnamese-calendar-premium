import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/firebase_sync_models.dart';

/// Màn hình Đăng nhập Google và đồng bộ Firestore E2EE (tùy chọn).
class FirebaseSyncScreen extends ConsumerStatefulWidget {
  const FirebaseSyncScreen({super.key});

  @override
  ConsumerState<FirebaseSyncScreen> createState() => _FirebaseSyncScreenState();
}

class _FirebaseSyncScreenState extends ConsumerState<FirebaseSyncScreen> {
  FirebaseSyncStatus? _status;
  List<SyncHistoryEntry> _history = const <SyncHistoryEntry>[];
  List<SyncConflictEntry> _conflicts = const <SyncConflictEntry>[];
  DateTime? _legacyImportedAt;
  bool _busy = false;
  String? _busyLabel;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final engine = ref.read(firebaseSyncEngineProvider);
    FirebaseSyncStatus? status;
    List<SyncHistoryEntry> history = const <SyncHistoryEntry>[];
    List<SyncConflictEntry> conflicts = const <SyncConflictEntry>[];
    DateTime? legacyImportedAt;
    try {
      status = await engine.status();
      history = await engine.recentHistory(limit: 20);
      conflicts = await engine.conflicts(limit: 10);
      legacyImportedAt = await engine.lastLegacyImportAt();
    } catch (_) {
      // Đọc trạng thái lỗi không được làm hỏng màn hình.
    }
    if (!mounted) return;
    setState(() {
      _status = status ??
          const FirebaseSyncStatus(
            state: FirebaseSyncState.error,
            configured: false,
            message: 'Không đọc được trạng thái đồng bộ.',
          );
      _history = history;
      _conflicts = conflicts;
      _legacyImportedAt = legacyImportedAt;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = _status;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đồng bộ Firebase'),
        actions: [
          IconButton(
            tooltip: 'Làm mới trạng thái',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: !_loaded || status == null
            ? const LoadingView(label: 'Đang đọc trạng thái đồng bộ…')
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
                children: [
                  SurfaceCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.lock_outline_rounded, color: scheme.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Đăng nhập bằng Google là tùy chọn. Không đăng nhập '
                            'vẫn dùng đủ lịch, sự kiện, ghi chú và văn khấn '
                            'offline. Sự kiện/lịch, ghi chú, nhắc việc, yêu '
                            'thích và cài đặt được mã hóa ngay trên thiết bị '
                            '(AES-256-GCM hoặc XChaCha20-Poly1305 bằng khóa '
                            'vault) trước khi ghi lên Firestore; Firestore chỉ '
                            'nhận bản mã và metadata, không nhận plaintext hay '
                            'khóa giải mã. Firebase UID ổn định dùng cho đường '
                            'dẫn dữ liệu, không dùng Gmail làm khóa mã hóa.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (status.state == FirebaseSyncState.notConfigured) ...[
                    const SectionTitle(
                      title: 'Chưa cấu hình Firebase',
                      subtitle: 'Bản dựng cần thông tin client Firebase',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      child: Text(
                        'Thêm --dart-define-from-file=firebase_config.json khi '
                        'build với FIREBASE_PROJECT_ID, FIREBASE_API_KEY, '
                        'FIREBASE_APP_ID, FIREBASE_MESSAGING_SENDER_ID '
                        '(và FIREBASE_IOS_APP_ID, GOOGLE_SERVER_CLIENT_ID, '
                        'GOOGLE_IOS_CLIENT_ID cho iOS). Cấu hình client không '
                        'phải khóa bí mật; xem docs/auth/GOOGLE_SIGN_IN.md.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  const SectionTitle(
                    title: 'Tài khoản & đồng bộ',
                    subtitle: 'Google Sign-In + Firebase Authentication',
                  ),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (status.uid == null) ...[
                          Text(
                            'Chưa đăng nhập. Đăng nhập bằng tài khoản Google '
                            'để bật đồng bộ hai chiều giữa Android và iOS.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: _busy ||
                                    status.state ==
                                        FirebaseSyncState.notConfigured
                                ? null
                                : _signIn,
                            icon: const Icon(Icons.login_rounded),
                            label: const Text('Đăng nhập bằng Google'),
                          ),
                        ] else ...[
                          _InfoRow(
                            label: 'Tài khoản',
                            value: status.displayName ??
                                status.email ??
                                'Tài khoản Google',
                          ),
                          _InfoRow(
                            label: 'Firebase UID',
                            value: status.uid!,
                          ),
                          _InfoRow(
                            label: 'Trạng thái đồng bộ',
                            value: status.label,
                          ),
                          if (status.message != null)
                            _InfoRow(
                              label: 'Ghi chú',
                              value: status.message!,
                            ),
                          _InfoRow(
                            label: 'Đồng bộ gần nhất',
                            value: status.lastSyncAt == null
                                ? 'Chưa đồng bộ'
                                : _formatDate(status.lastSyncAt!),
                          ),
                          _InfoRow(
                            label: 'Bản ghi chờ đẩy',
                            value: '${status.pendingRecords}',
                          ),
                          _InfoRow(
                            label: 'Xung đột đã ghi',
                            value: '${status.conflictCount}',
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              FilledButton.icon(
                                onPressed: _busy ? null : _syncNow,
                                icon: const Icon(Icons.sync_rounded),
                                label: const Text('Đồng bộ ngay'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: _busy ? null : _signOut,
                                icon: const Icon(Icons.logout_rounded),
                                label: const Text('Đăng xuất'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionTitle(
                    title: 'Vault Cloudflare cũ',
                    subtitle: 'Giữ nguyên mã Cloudflare; chỉ đọc để nhập dữ liệu',
                  ),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nếu thiết bị đã từng đồng bộ với Cloudflare Worker, '
                          'có thể nhập ảnh chụp đã mã hóa từ đó. Dữ liệu hiện '
                          'trên máy sẽ được thay thế bằng dữ liệu vault cũ, sau '
                          'đó bản ghi sẽ được mã hóa lại và đẩy lên Firestore '
                          'ở lần đồng bộ kế tiếp.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          onPressed: _busy ? null : _importLegacy,
                          icon: const Icon(Icons.cloud_download_outlined),
                          label: const Text('Nhập vault Cloudflare cũ'),
                        ),
                        if (_legacyImportedAt != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Đã nhập lúc ${_formatDate(_legacyImportedAt!)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_conflicts.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Lịch sử xung đột',
                      subtitle: 'Hai thiết bị cùng sửa một trường',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final conflict in _conflicts)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '${conflict.recordId} • trường: '
                                '${conflict.conflictingFields.join(', ')} • '
                                'máy chủ rev ${conflict.remoteRevision} vs máy '
                                'này rev ${conflict.localRevision} • '
                                '${_resolutionLabel(conflict.resolution)}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (_history.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Phiên bản gần đây',
                      subtitle: 'Có thể khôi phục một phiên bản cũ',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Column(
                        children: [
                          for (final entry in _history)
                            ListTile(
                              dense: true,
                              leading: Icon(
                                entry.source == 'remote'
                                    ? Icons.cloud_download_outlined
                                    : Icons.edit_outlined,
                                size: 20,
                              ),
                              title: Text(
                                '${entry.recordId} • rev ${entry.revision}',
                                style: theme.textTheme.bodySmall,
                              ),
                              subtitle: Text(
                                '${_sourceLabel(entry.source)} • '
                                '${_formatDate(DateTime.fromMillisecondsSinceEpoch(entry.savedAt))}',
                                style: theme.textTheme.bodySmall,
                              ),
                              trailing: TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _restore(entry),
                                child: const Text('Khôi phục'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'Lưu ý: khi Firestore tạm thời không truy cập được, dữ liệu '
                    'trên máy vẫn dùng bình thường và đồng bộ sẽ tự thử lại khi '
                    'có Internet. Khi hai thiết bị cùng sửa một trường, ứng '
                    'dụng chọn bên thắng theo (revision, deviceId) và lưu lại '
                    'lịch sử để khôi phục. Nếu mất hết thiết bị và khóa khôi '
                    'phục, dữ liệu E2EE có thể không phục hồi được.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _busyLabel ?? 'Đang xử lý…',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Future<void> _signIn() async {
    await _run('Đang đăng nhập bằng Google…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final result = await engine.signInWithGoogle();
      if (result.uid == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Chưa đăng nhập. Bạn vẫn dùng ứng dụng offline bình thường.'),
            ),
          );
        }
        return;
      }
      if (result.state == FirebaseSyncState.synced) {
        await _refreshAfterDataChange();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_resultMessage(result))),
        );
      }
    });
  }

  Future<void> _syncNow() async {
    await _run('Đang mã hóa và đồng bộ…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final result = await engine.sync();
      if (result.state == FirebaseSyncState.synced) {
        await _refreshAfterDataChange();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_resultMessage(result))),
        );
      }
    });
  }

  Future<void> _signOut() async {
    await _run('Đang đăng xuất…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.signOut();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã đăng xuất. Dữ liệu trên máy vẫn được giữ nguyên.'),
          ),
        );
      }
    });
  }

  Future<void> _restore(SyncHistoryEntry entry) async {
    final confirmed = await _confirm(
      title: 'Khôi phục phiên bản cũ?',
      message: 'Dữ liệu hiện tại của bản ghi ${entry.recordId} sẽ được thay '
          'bằng phiên bản rev ${entry.revision} (${_sourceLabel(entry.source)}). '
          'Sau đó lần đồng bộ tới sẽ hợp nhất và đẩy lên như một bản mới.',
    );
    if (!confirmed) return;
    await _run('Đang khôi phục phiên bản cũ…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.restoreHistory(entry.id);
      await _refreshAfterDataChange();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã khôi phục phiên bản cũ vào dữ liệu trên máy.'),
          ),
        );
      }
    });
  }

  Future<void> _importLegacy() async {
    final confirmed = await _confirm(
      title: 'Nhập vault Cloudflare cũ?',
      message: 'Dữ liệu sự kiện, ghi chú, yêu thích và cài đặt hiện tại trên '
          'máy sẽ được thay thế bằng dữ liệu vault lấy từ Cloudflare Worker '
          'đã cấu hình trong mục “Đồng bộ E2EE”. Bạn nên sao lưu trước nếu cần.',
    );
    if (!confirmed) return;
    await _run('Đang tải vault Cloudflare cũ…', () async {
      final importer = ref.read(legacyCloudflareVaultImporterProvider);
      final result = await importer.importVault();
      await _refreshAfterDataChange();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã nhập ${result.events} sự kiện, ${result.notes} ghi chú, '
              '${result.favorites} yêu thích, ${result.history} lịch sử đọc. '
              'Hãy đăng nhập Google và đồng bộ để đẩy lên Firestore.',
            ),
          ),
        );
      }
    });
  }

  Future<void> _refreshAfterDataChange() async {
    ref.invalidate(settingsProvider);
    ref.invalidate(eventsProvider);
    ref.invalidate(upcomingEventsProvider);
    ref.invalidate(occurrencesOnDateProvider);
    ref.invalidate(notesProvider);
    ref.invalidate(prayerFavoritesProvider);
    ref.invalidate(prayerRecentProvider);
    ref.invalidate(personalPrayerArticlesProvider);
    final AppSettings settings = ref.read(settingsProvider).valueOrNull ??
        await ref.read(settingsProvider.future);
    await ref.read(reminderSchedulerProvider).syncAll(
          enabled: settings.notificationsEnabled,
        );
  }

  String _resultMessage(FirebaseSyncStatus status) {
    final message = status.message;
    if (status.state == FirebaseSyncState.synced) {
      return 'Đã đồng bộ: ${status.lastSyncAt == null ? '' : _formatDate(status.lastSyncAt!)}';
    }
    if (message != null && message.isNotEmpty) return message;
    return status.label;
  }

  String _resolutionLabel(String resolution) {
    switch (resolution) {
      case 'merged_local':
        return 'giữ giá trị trên máy này';
      case 'merged_remote':
        return 'giữ giá trị trên máy chủ';
      default:
        return 'đã hợp nhất';
    }
  }

  String _sourceLabel(String source) {
    switch (source) {
      case 'remote':
        return 'từ máy chủ';
      case 'merge':
        return 'hợp nhất';
      default:
        return 'trên máy này';
    }
  }

  Future<void> _run(String label, Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = label;
    });
    try {
      await action();
    } catch (error) {
      _showError('$error');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  Future<bool> _confirm({required String title, required String message}) async {
    if (!mounted) return false;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tiếp tục'),
            ),
          ],
        );
      },
    );
    return result == true;
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _formatDate(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$hour:$minute $day/$month/${value.year}';
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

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
            width: 132,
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
