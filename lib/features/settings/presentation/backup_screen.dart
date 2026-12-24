import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../events/data/ics_service.dart';
import '../../settings/data/backup_service.dart';
import '../domain/app_settings.dart';
import 'settings_controller.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _encryptPasswordController = TextEditingController();
  final _decryptPasswordController = TextEditingController();
  final _importController = TextEditingController();
  final _icsImportController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _encryptPasswordController.dispose();
    _decryptPasswordController.dispose();
    _importController.dispose();
    _icsImportController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sao lưu & khôi phục')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            SurfaceCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Bản sao lưu chứa sự kiện, ghi chú, yêu thích văn khấn, lịch sử '
                      'đọc và cài đặt. Bản không mã hóa là JSON đọc được; hãy cẩn thận '
                      'khi chia sẻ. Bản mã hóa dùng PBKDF2-HMAC-SHA256 và AES-256-GCM; '
                      'không có mật khẩu thì không thể khôi phục.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle(
              title: 'Xuất bản sao lưu',
              subtitle:
                  'Dữ liệu được tạo ngay trên thiết bị, không tự động tải lên Internet',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _exportPlain,
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('Xuất JSON'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _encryptPasswordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mật khẩu mã hóa (tối thiểu 8 ký tự)',
                      prefixIcon: Icon(Icons.key_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : _exportEncrypted,
                    icon: const Icon(Icons.lock_rounded),
                    label: const Text('Xuất bản sao lưu mã hóa'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle(
              title: 'Khôi phục',
              subtitle:
                  'Dán JSON sao lưu thường hoặc sao lưu mã hóa vào ô bên dưới',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                children: [
                  TextField(
                    controller: _importController,
                    minLines: 5,
                    maxLines: 10,
                    decoration: const InputDecoration(
                      labelText: 'Nội dung sao lưu',
                      hintText: 'Dán JSON vào đây…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _decryptPasswordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mật khẩu giải mã (nếu sao lưu được mã hóa)',
                      prefixIcon: Icon(Icons.key_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : _restore,
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text('Khôi phục từ sao lưu'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle(
              title: 'Lịch .ics (iCalendar)',
              subtitle:
                  'Xuất sự kiện hiện có thành .ics hoặc dán .ics để nhập sự kiện mới',
            ),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _exportIcs,
                    icon: const Icon(Icons.event_available_outlined),
                    label: const Text('Xuất lịch .ics'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _icsImportController,
                    minLines: 4,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      labelText: 'Nội dung .ics',
                      hintText: 'Dán nội dung tệp .ics vào đây…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : _importIcs,
                    icon: const Icon(Icons.event_note_outlined),
                    label: const Text('Nhập lịch .ics'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Tệp .ics và thao tác nhập chỉ chạy trên thiết bị, không tự động '
              'gửi lên Internet. Khi nhập, sự kiện trùng theo UID hoặc tiêu đề '
              '+ ngày sẽ được bỏ qua; dữ liệu hiện có không bị ghi đè nếu tệp '
              'lỗi.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Hãy lưu mật khẩu/khóa khôi phục ở nơi an toàn. Ứng dụng không lưu '
              'mật khẩu mã hóa và không thể khôi phục nếu bạn quên mật khẩu.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPlain() async {
    setState(() => _busy = true);
    try {
      final data = await ref.read(backupServiceProvider).exportPlainJson();
      if (!mounted) return;
      await _showOutput(
        title: 'Sao lưu JSON',
        data: data,
        note: 'Bản JSON không được mã hóa. Hãy bảo quản cẩn thận.',
      );
    } catch (error) {
      if (mounted) _showError('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportEncrypted() async {
    setState(() => _busy = true);
    try {
      final data = await ref
          .read(backupServiceProvider)
          .exportEncryptedJson(passphrase: _encryptPasswordController.text);
      if (!mounted) return;
      await _showOutput(
        title: 'Sao lưu mã hóa',
        data: data,
        note:
            'Cần đúng mật khẩu đã nhập để khôi phục. Mật khẩu không được lưu.',
      );
    } catch (error) {
      if (mounted) _showError('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final raw = _importController.text;
    final password = _decryptPasswordController.text;
    if (raw.trim().isEmpty) {
      _showError('Vui lòng dán nội dung sao lưu.');
      return;
    }
    setState(() => _busy = true);
    try {
      final service = ref.read(backupServiceProvider);
      BackupParseResult parsed;
      try {
        parsed = await service.parseBackup(raw, passphrase: password);
      } on BackupException catch (error) {
        if (error.message.contains('mã hóa') && password.isEmpty) {
          throw const BackupException(
            'Bản sao lưu được mã hóa. Vui lòng nhập mật khẩu giải mã.',
          );
        }
        rethrow;
      }
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Khôi phục dữ liệu?'),
            content: Text(
              'Dữ liệu hiện tại (sự kiện, ghi chú, yêu thích, lịch sử đọc và '
              'cài đặt) sẽ được thay thế bằng bản sao lưu'
              '${parsed.exportedAt == null ? '' : ' lúc ${_formatDate(parsed.exportedAt!)}'}'
              '. Hãy chắc chắn bạn đã sao lưu dữ liệu hiện tại nếu cần.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Khôi phục'),
              ),
            ],
          );
        },
      );
      if (confirmed != true) return;

      await service.restorePayload(parsed.payload);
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã khôi phục dữ liệu từ bản sao lưu.')),
      );
    } catch (error) {
      if (mounted) _showError('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportIcs() async {
    setState(() => _busy = true);
    try {
      final data =
          await IcsService(ref.read(eventRepositoryProvider)).exportIcs();
      if (!mounted) return;
      await _showOutput(
        title: 'Lịch .ics đã xuất',
        data: data,
        note:
            'Tệp .ics chứa sự kiện hiện có. Hãy sao chép và lưu thành tệp .ics.',
        copyMessage: 'Đã sao chép lịch .ics.',
      );
    } catch (error) {
      if (mounted) _showError('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importIcs() async {
    final raw = _icsImportController.text;
    if (raw.trim().isEmpty) {
      _showError('Vui lòng dán nội dung .ics.');
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await IcsService(
        ref.read(eventRepositoryProvider),
      ).importIcs(raw);
      if (result.added > 0) {
        ref.invalidate(eventsProvider);
        ref.invalidate(upcomingEventsProvider);
        ref.invalidate(occurrencesOnDateProvider);
        final settings =
            ref.read(settingsProvider).valueOrNull ?? AppSettings.defaults;
        await ref
            .read(reminderSchedulerProvider)
            .syncAll(enabled: settings.notificationsEnabled);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã nhập ${result.added} sự kiện, bỏ qua ${result.skipped} trùng, '
            '${result.errors} lỗi.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) _showError('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showOutput({
    required String title,
    required String data,
    required String note,
    String copyMessage = 'Đã sao chép bản sao lưu.',
  }) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(note, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SelectableText(
                      data,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: data));
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(
                    this.context,
                  ).showSnackBar(SnackBar(content: Text(copyMessage)));
                }
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Sao chép'),
            ),
          ],
        );
      },
    );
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
