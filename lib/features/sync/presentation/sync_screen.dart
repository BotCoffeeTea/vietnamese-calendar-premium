import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import '../data/sync_service.dart';

class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  final _urlController = TextEditingController();
  final _linkCodeController = TextEditingController();
  final _recoveryController = TextEditingController();
  SyncStatus? _status;
  SyncLinkCode? _activeLink;
  bool _busy = false;
  String? _busyLabel;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _linkCodeController.dispose();
    _recoveryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = _status;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đồng bộ E2EE'),
        actions: [
          IconButton(
            tooltip: 'Làm mới trạng thái',
            onPressed: _busy ? null : _loadStatus,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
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
                      'Đồng bộ tùy chọn, không cần email hay số điện thoại. Dữ '
                      'liệu sự kiện, ghi chú, yêu thích và cài đặt được mã hóa '
                      'AES-256-GCM trên thiết bị trước khi gửi. Máy chủ chỉ thấy '
                      'bản mã, mã thiết bị, thời gian và kích thước; không thấy '
                      'plaintext hay khóa giải mã. Máy chủ vẫn thấy metadata như '
                      'địa chỉ IP, mã thiết bị và thời điểm đồng bộ.',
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
              title: 'Máy chủ đồng bộ',
              subtitle: 'Cloudflare Worker HTTPS đã triển khai (tùy chọn)',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                children: [
                  TextField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Địa chỉ Worker',
                      hintText: 'https://lichviet-sync.xxx.workers.dev',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _saveUrl,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Lưu địa chỉ máy chủ'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle(
              title: 'Trạng thái thiết bị',
              subtitle: 'Khóa riêng và khóa vault nằm trong Secure Storage',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StatusRow(
                    label: 'Máy chủ',
                    value: status?.serverUrl ?? 'Chưa cấu hình',
                  ),
                  _StatusRow(
                    label: 'Đã đăng ký',
                    value: (status?.registered ?? false) ? 'Có' : 'Chưa',
                  ),
                  _StatusRow(
                    label: 'Mã thiết bị',
                    value: status?.deviceId ?? 'Chưa tạo',
                  ),
                  _StatusRow(
                    label: 'Vault',
                    value: status?.vaultId ?? 'Chưa tạo',
                  ),
                  _StatusRow(
                    label: 'Phiên bản gần nhất',
                    value: '${status?.lastVersion ?? 0}',
                  ),
                  _StatusRow(
                    label: 'Đồng bộ gần nhất',
                    value:
                        status?.lastSyncAt == null
                            ? 'Chưa đồng bộ'
                            : _formatDate(status!.lastSyncAt!),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : _push,
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: const Text('Đẩy dữ liệu lên'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _pull,
                        icon: const Icon(Icons.cloud_download_outlined),
                        label: const Text('Tải dữ liệu về'),
                      ),
                      if (status?.registered != true)
                        FilledButton.tonalIcon(
                          onPressed: _busy ? null : _register,
                          icon: const Icon(Icons.devices_outlined),
                          label: const Text('Đăng ký thiết bị'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle(
              title: 'Liên kết thiết bị mới',
              subtitle:
                  'Mã 6 số có thời hạn, khóa vault được bọc bằng X25519 + AES-GCM',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Thiết bị cũ tạo mã, thiết bị mới nhập mã. Sau đó bấm hoàn tất '
                    'trên thiết bị cũ để chuyển khóa vault sang thiết bị mới.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _createLinkCode,
                        icon: const Icon(Icons.qr_code_2_rounded),
                        label: const Text('Tạo mã liên kết'),
                      ),
                      if (_activeLink != null)
                        FilledButton.icon(
                          onPressed: _busy ? null : _completeLink,
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: const Text('Hoàn tất liên kết'),
                        ),
                    ],
                  ),
                  if (_activeLink != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mã liên kết',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _activeLink!.code,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Hết hạn lúc ${_formatDate(_activeLink!.expiresAt)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _linkCodeController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            labelText: 'Nhập mã 6 số trên thiết bị mới',
                            counterText: '',
                            prefixIcon: Icon(Icons.pin_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: _busy ? null : _joinLink,
                        child: const Text('Liên kết'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle(
              title: 'Khóa khôi phục',
              subtitle:
                  'Khôi phục vault khi mất thiết bị cũ; hãy lưu khóa an toàn',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _createRecoveryKey,
                    icon: const Icon(Icons.key_rounded),
                    label: const Text('Tạo khóa khôi phục'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _recoveryController,
                          decoration: const InputDecoration(
                            labelText: 'Nhập khóa khôi phục',
                            hintText: 'XXXX-XXXX-XXXX-…',
                            prefixIcon: Icon(Icons.password_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: _busy ? null : _recover,
                        child: const Text('Khôi phục'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Khóa khôi phục không được lưu trên máy chủ. Ứng dụng không thể '
                    'khôi phục giúp bạn nếu mất khóa.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: ListTile(
                leading: Icon(Icons.link_off_rounded, color: scheme.error),
                title: const Text('Thu hồi thiết bị này'),
                subtitle: const Text(
                  'Xóa quyền truy cập đồng bộ của thiết bị hiện tại trên máy chủ. '
                  'Dữ liệu trên máy vẫn được giữ.',
                ),
                onTap: _busy ? null : _revoke,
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
            const SizedBox(height: 12),
            Text(
              'Lưu ý: đồng bộ dùng mô hình ảnh chụp (snapshot) có phiên bản. Nếu '
              'máy chủ có phiên bản mới hơn, ứng dụng sẽ hỏi bạn tải bản mới về '
              'hoặc ghi đè lên máy chủ. Xung đột được ghi lại trong bảng '
              'conflict_records để kiểm tra.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadStatus() async {
    final status = await ref.read(syncServiceProvider).status();
    final url = await ref.read(syncServiceProvider).serverUrl();
    if (!mounted) return;
    setState(() {
      _status = status;
      if (url != null && url.isNotEmpty && _urlController.text.isEmpty) {
        _urlController.text = url;
      }
    });
  }

  Future<void> _saveUrl() async {
    await _run('Đang lưu địa chỉ…', () async {
      await ref.read(syncServiceProvider).setServerUrl(_urlController.text);
      await _loadStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu địa chỉ máy chủ đồng bộ.')),
        );
      }
    });
  }

  Future<void> _register() async {
    await _run('Đang đăng ký thiết bị…', () async {
      await ref.read(syncServiceProvider).register();
      await _loadStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã đăng ký thiết bị với máy chủ.')),
        );
      }
    });
  }

  Future<void> _push() async {
    await _run('Đang mã hóa và đẩy dữ liệu…', () async {
      try {
        await ref.read(syncServiceProvider).push();
        await _loadStatus();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã đẩy dữ liệu mã hóa lên máy chủ.')),
          );
        }
      } on SyncConflictException catch (error) {
        if (!mounted) return;
        final action = await showDialog<String>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Xung đột đồng bộ'),
              content: Text(
                'Máy chủ đang ở phiên bản ${error.serverVersion}, mới hơn phiên '
                'bản thiết bị đã biết. Bạn muốn tải bản mới về (thay thế dữ liệu '
                'trên máy) hay ghi đè dữ liệu trên máy lên máy chủ?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, 'cancel'),
                  child: const Text('Hủy'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, 'overwrite'),
                  child: const Text('Ghi đè lên máy chủ'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, 'pull'),
                  child: const Text('Tải bản mới về'),
                ),
              ],
            );
          },
        );
        if (action == 'overwrite') {
          await ref.read(syncServiceProvider).push(force: true);
          await _loadStatus();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Đã ghi đè dữ liệu lên máy chủ.')),
            );
          }
        } else if (action == 'pull') {
          await _pullConfirmed();
        }
      }
    });
  }

  Future<void> _pull() async {
    final confirmed = await _confirm(
      title: 'Tải dữ liệu từ máy chủ?',
      message:
          'Dữ liệu hiện tại trên thiết bị (sự kiện, ghi chú, yêu thích, lịch sử '
          'đọc và cài đặt) sẽ được thay thế bằng bản mới nhất trên máy chủ.',
    );
    if (!confirmed) return;
    await _run('Đang tải và giải mã dữ liệu…', _pullConfirmed);
  }

  Future<void> _pullConfirmed() async {
    final downloaded = await ref.read(syncServiceProvider).pull(apply: true);
    ref.invalidate(settingsProvider);
    ref.invalidate(eventsProvider);
    ref.invalidate(upcomingEventsProvider);
    ref.invalidate(occurrencesOnDateProvider);
    ref.invalidate(notesProvider);
    ref.invalidate(prayerFavoritesProvider);
    ref.invalidate(prayerRecentProvider);
    ref.invalidate(personalPrayerArticlesProvider);
    final AppSettings settings =
        ref.read(settingsProvider).valueOrNull ??
        await ref.read(settingsProvider.future);
    await ref
        .read(reminderSchedulerProvider)
        .syncAll(enabled: settings.notificationsEnabled);
    await _loadStatus();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            downloaded
                ? 'Đã tải và khôi phục dữ liệu từ máy chủ.'
                : 'Máy chủ chưa có dữ liệu để tải.',
          ),
        ),
      );
    }
  }

  Future<void> _createLinkCode() async {
    await _run('Đang tạo mã liên kết…', () async {
      final link = await ref.read(syncServiceProvider).createLinkCode();
      if (!mounted) return;
      setState(() => _activeLink = link);
    });
  }

  Future<void> _completeLink() async {
    final link = _activeLink;
    if (link == null) return;
    await _run('Đang hoàn tất liên kết…', () async {
      await ref.read(syncServiceProvider).completeLink(link);
      if (mounted) {
        setState(() => _activeLink = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã gửi khóa vault mã hóa cho thiết bị mới.'),
          ),
        );
      }
    });
  }

  Future<void> _joinLink() async {
    final code = _linkCodeController.text.trim();
    if (code.length != 6) {
      _showError('Mã liên kết gồm 6 chữ số.');
      return;
    }
    await _run('Đang chờ thiết bị cũ hoàn tất liên kết…', () async {
      await ref.read(syncServiceProvider).joinLink(code);
      if (!mounted) return;
      await _loadStatus();
      final pullNow = await _confirm(
        title: 'Đã liên kết thiết bị',
        message:
            'Thiết bị đã nhận khóa vault. Tải dữ liệu từ máy chủ về thiết bị này '
            'ngay bây giờ? Dữ liệu hiện tại trên thiết bị sẽ được thay thế.',
      );
      if (pullNow) await _pullConfirmed();
    });
  }

  Future<void> _createRecoveryKey() async {
    await _run('Đang tạo khóa khôi phục…', () async {
      final code = await ref.read(syncServiceProvider).createRecoveryKey();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Khóa khôi phục'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hãy lưu khóa này ở nơi an toàn, ngoài thiết bị. Khóa chỉ được '
                  'hiển thị một lần và không lưu trên máy chủ.',
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SelectableText(
                    code,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Đóng'),
              ),
              FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: code));
                  if (mounted) {
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã sao chép khóa khôi phục.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Sao chép'),
              ),
            ],
          );
        },
      );
    });
  }

  Future<void> _recover() async {
    final code = _recoveryController.text.trim();
    if (code.isEmpty) {
      _showError('Vui lòng nhập khóa khôi phục.');
      return;
    }
    await _run('Đang khôi phục khóa vault…', () async {
      await ref.read(syncServiceProvider).recover(code);
      await _loadStatus();
      if (!mounted) return;
      final pullNow = await _confirm(
        title: 'Đã nhận khóa vault',
        message:
            'Tải dữ liệu từ máy chủ về thiết bị này ngay bây giờ? Dữ liệu hiện tại '
            'trên thiết bị sẽ được thay thế.',
      );
      if (pullNow) await _pullConfirmed();
    });
  }

  Future<void> _revoke() async {
    final confirmed = await _confirm(
      title: 'Thu hồi thiết bị này?',
      message:
          'Thiết bị hiện tại sẽ không thể đồng bộ cho đến khi đăng ký lại. Dữ '
          'liệu trên máy vẫn được giữ. Các thiết bị khác vẫn tiếp tục đồng bộ.',
    );
    if (!confirmed) return;
    await _run('Đang thu hồi thiết bị…', () async {
      await ref.read(syncServiceProvider).revokeThisDevice();
      await _loadStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã thu hồi quyền đồng bộ của thiết bị.'),
          ),
        );
      }
    });
  }

  Future<bool> _confirm({
    required String title,
    required String message,
  }) async {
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

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatDate(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$hour:$minute $day/$month/${value.year}';
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.value});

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
