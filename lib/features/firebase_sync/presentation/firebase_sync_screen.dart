import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/backup_screen.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/firebase_sync_models.dart';
import 'firebase_sync_diagnostics_screen.dart';
import 'firebase_sync_vaults_screen.dart';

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
  List<SyncDeviceInfo> _devices = const <SyncDeviceInfo>[];
  SyncVaultInfo? _vaultInfo;
  String? _currentDeviceId;
  FirebaseLinkCode? _activeLinkCode;
  FirebaseLinkJoinRequest? _pendingJoin;
  DateTime? _legacyImportedAt;
  bool _busy = false;
  String? _busyLabel;
  bool _loaded = false;
  final TextEditingController _recoveryKeyController = TextEditingController();
  final TextEditingController _linkCodeController = TextEditingController();
  final TextEditingController _deviceNameController = TextEditingController();

  @override
  void dispose() {
    _recoveryKeyController.dispose();
    _linkCodeController.dispose();
    _deviceNameController.dispose();
    super.dispose();
  }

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
    List<SyncDeviceInfo> devices = const <SyncDeviceInfo>[];
    SyncVaultInfo? vaultInfo;
    String? currentDeviceId;
    DateTime? legacyImportedAt;
    try {
      status = await engine.status();
      history = await engine.recentHistory(limit: 20);
      conflicts = await engine.conflicts(limit: 10);
      legacyImportedAt = await engine.lastLegacyImportAt();
      devices = await engine.devices();
      vaultInfo = await engine.vaultInfo();
      currentDeviceId = await engine.currentDeviceId();
    } catch (_) {
      // Đọc trạng thái lỗi không được làm hỏng màn hình.
    }
    if (!mounted) return;
    setState(() {
      _status =
          status ??
          const FirebaseSyncStatus(
            state: FirebaseSyncState.error,
            configured: false,
            message: 'Không đọc được trạng thái đồng bộ.',
          );
      _history = history;
      _conflicts = conflicts;
      _devices = devices;
      _vaultInfo = vaultInfo;
      _currentDeviceId = currentDeviceId;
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
        child:
            !_loaded || status == null
                ? const LoadingView(label: 'Đang đọc trạng thái đồng bộ…')
                : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
                  children: [
                    SurfaceCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            color: scheme.primary,
                          ),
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
                    const SectionTitle(
                      title: 'Nhật ký hoạt động',
                      subtitle: 'Chẩn đoán đồng bộ, lỗi gần đây và lịch sử',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.receipt_long_outlined),
                        title: const Text('Nhật ký đồng bộ & chẩn đoán'),
                        subtitle: const Text(
                          'Thời điểm, trạng thái, số bản ghi, App Check và lịch sử',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => const FirebaseSyncDiagnosticsScreen(),
                            ),
                          );
                        },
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
                              onPressed:
                                  _busy ||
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
                              value:
                                  status.displayName ??
                                  status.email ??
                                  'Tài khoản Google',
                            ),
                            if (status.email != null &&
                                status.displayName != null)
                              _InfoRow(label: 'Email', value: status.email!),
                            _InfoRow(label: 'Firebase UID', value: status.uid!),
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
                              value:
                                  status.lastSyncAt == null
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
                      title: 'Vault',
                      subtitle:
                          'Tạo, chọn, đổi tên hoặc xóa vault của tài khoản',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.lock_outline_rounded),
                        title: const Text('Quản lý vault'),
                        subtitle: const Text(
                          'Mỗi vault có khóa, thiết bị và dữ liệu mã hóa riêng',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () async {
                          await Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => const FirebaseSyncVaultsScreen(),
                            ),
                          );
                          if (!mounted) return;
                          await _load();
                        },
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Thiết bị đã liên kết',
                      subtitle:
                          'Tên, public key, thời điểm và trạng thái thu hồi',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_devices.isEmpty)
                            Text(
                              'Chưa có thiết bị nào trong vault. Hãy đồng bộ lần '
                              'đầu để tạo vault hoặc thêm thiết bị mới.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            )
                          else
                            for (
                              var index = 0;
                              index < _devices.length;
                              index++
                            ) ...[
                              _DeviceRow(
                                device: _devices[index],
                                isCurrent:
                                    _devices[index].deviceId ==
                                    _currentDeviceId,
                                onRevoke:
                                    _busy
                                        ? null
                                        : () => _revokeDevice(_devices[index]),
                              ),
                              if (index < _devices.length - 1)
                                const Divider(height: 22),
                            ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Khóa vault',
                      subtitle:
                          'Xoay khóa và mã hóa lại toàn bộ bản ghi bằng khóa mới',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Phiên bản khóa vault: '
                            '${_vaultInfo?.keyEnvelopeVersion ?? 1}',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Xoay khóa sẽ sinh khóa vault 256-bit mới, mã hóa lại '
                            'mọi bản ghi trên Firestore và bọc envelope mới cho '
                            'các thiết bị còn hoạt động; thu hồi thiết bị cũng '
                            'tự động xoay khóa như vậy nên thiết bị đã thu hồi '
                            'chỉ còn khóa cũ, không giải mã được dữ liệu mới. '
                            'Bản cũ vẫn trong lịch sử để khôi phục. Nếu đang '
                            'dùng khóa khôi phục, hãy tạo khóa khôi phục mới '
                            'sau khi xoay hoặc thu hồi để bọc khóa mới.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          FilledButton.tonalIcon(
                            onPressed:
                                _busy || status.uid == null
                                    ? null
                                    : _rotateVaultKey,
                            icon: const Icon(Icons.sync_rounded),
                            label: const Text('Xoay khóa vault'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Khóa khôi phục',
                      subtitle:
                          'Ngẫu nhiên, hiển thị một lần, không gửi plaintext lên máy chủ',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _vaultInfo?.hasRecoveryKey == true
                                ? 'Đã tạo/đổi khóa khôi phục lúc '
                                    '${_formatDate(DateTime.fromMillisecondsSinceEpoch(_vaultInfo!.recoveryKeyUpdatedAt ?? _vaultInfo!.updatedAt))}.'
                                : 'Chưa có khóa khôi phục cho vault này.',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Khóa khôi phục chỉ hiển thị một lần khi tạo/đổi; hãy '
                            'lưu ở nơi an toàn. Không gửi khóa lên máy chủ dưới '
                            'dạng plaintext. Nếu mất hết thiết bị đã liên kết và '
                            'mất khóa khôi phục, dữ liệu E2EE có thể không phục '
                            'hồi được.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          FilledButton.tonalIcon(
                            onPressed:
                                _busy || status.uid == null
                                    ? null
                                    : _rotateRecoveryKey,
                            icon: const Icon(Icons.key_rounded),
                            label: const Text('Tạo / đổi khóa khôi phục'),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Khôi phục thiết bị mới bằng khóa khôi phục',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _recoveryKeyController,
                            enabled: !_busy,
                            decoration: const InputDecoration(
                              labelText: 'Khóa khôi phục',
                              hintText: 'XXXX-XXXX-XXXX-…',
                              prefixIcon: Icon(Icons.key_outlined),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.tonalIcon(
                            onPressed:
                                _busy || status.uid == null
                                    ? null
                                    : _recoverWithKey,
                            icon: const Icon(Icons.restore_rounded),
                            label: const Text('Khôi phục & thêm thiết bị này'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Thêm thiết bị mới bằng mã liên kết',
                      subtitle:
                          'Mã một lần CSPRNG, hạn 10 phút, tối đa 5 lượt thử; thiết bị cũ ký challenge',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _deviceNameController,
                            enabled: !_busy,
                            decoration: const InputDecoration(
                              labelText: 'Tên thiết bị mới (tùy chọn)',
                              prefixIcon: Icon(Icons.smartphone_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed:
                                    _busy || status.uid == null
                                        ? null
                                        : _createLinkCode,
                                icon: const Icon(Icons.link_rounded),
                                label: const Text('Tạo mã liên kết'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed:
                                    _busy || status.uid == null
                                        ? null
                                        : _approveLinks,
                                icon: const Icon(Icons.verified_user_outlined),
                                label: const Text('Xác nhận thiết bị mới'),
                              ),
                            ],
                          ),
                          if (_activeLinkCode != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Mã liên kết (chỉ hiển thị một lần):',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              _activeLinkCode!.code,
                              style: theme.textTheme.titleMedium?.copyWith(
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Mã có hiệu lực 10 phút • hết hạn lúc '
                              '${_formatDate(DateTime.fromMillisecondsSinceEpoch(_activeLinkCode!.expiresAt))} '
                              '${_linkRemainingText(_activeLinkCode!.expiresAt)} '
                              '• còn ${_activeLinkCode!.attemptsLeft} lượt thử',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          const SizedBox(height: 12),
                          Text(
                            'Trên thiết bị mới: nhập mã liên kết và gửi yêu cầu. '
                            'Sau khi thiết bị cũ bấm “Xác nhận thiết bị mới”, '
                            'bấm “Kiểm tra xác nhận” trên thiết bị mới.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _linkCodeController,
                            enabled: !_busy,
                            decoration: const InputDecoration(
                              labelText: 'Mã liên kết',
                              hintText: 'XXXX-XXXX-XXXX',
                              prefixIcon: Icon(Icons.pin_outlined),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed:
                                    _busy || status.uid == null
                                        ? null
                                        : _requestLinkJoin,
                                icon: const Icon(Icons.send_rounded),
                                label: const Text('Gửi yêu cầu thêm thiết bị'),
                              ),
                              if (_pendingJoin != null)
                                FilledButton.icon(
                                  onPressed:
                                      _busy || status.uid == null
                                          ? null
                                          : _completeLinkJoin,
                                  icon: const Icon(
                                    Icons.check_circle_outline_rounded,
                                  ),
                                  label: const Text('Kiểm tra xác nhận'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Thiết bị cũ ký challenge bằng khóa riêng Ed25519; '
                            'deviceId không được dùng làm bằng chứng xác thực.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Sao lưu & phục hồi',
                      subtitle: 'Bản sao lưu cục bộ trên thiết bị',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.backup_outlined),
                        title: const Text('Sao lưu hoặc phục hồi dữ liệu'),
                        subtitle: const Text(
                          'Xuất/nhập JSON hoặc bản sao lưu mã hóa',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _busy ? null : _openBackup,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Xóa tài khoản',
                      subtitle:
                          'Xóa tài khoản Google và dữ liệu đồng bộ Firestore theo UID',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dữ liệu cục bộ trên máy vẫn còn sau khi xóa tài '
                            'khoản; dữ liệu đã đồng bộ trên Firestore sẽ bị xóa '
                            'theo Firebase UID. Trước khi xóa, ứng dụng yêu cầu '
                            'xác thực lại bằng Google (có thể cần đăng nhập gần '
                            'đây); nếu xác thực lại thất bại hoặc mất mạng, dữ '
                            'liệu Firestore và trên máy vẫn giữ nguyên để thử '
                            'lại. Nếu mất hết thiết bị và khóa '
                            'khôi phục, dữ liệu E2EE có thể không phục hồi '
                            'được. Hãy sao lưu trước nếu cần.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (status.state ==
                              FirebaseSyncState.reauthRequired) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Cần xác thực lại bằng Google trước khi xóa. Dữ '
                              'liệu vẫn giữ nguyên; bấm nút bên dưới để thử '
                              'lại.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          FilledButton.tonalIcon(
                            onPressed:
                                _busy || status.uid == null
                                    ? null
                                    : _deleteAccount,
                            icon: const Icon(Icons.delete_forever_rounded),
                            label: Text(
                              status.state == FirebaseSyncState.reauthRequired
                                  ? 'Xác thực lại và xóa tài khoản'
                                  : 'Xóa tài khoản và dữ liệu đồng bộ',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle(
                      title: 'Vault Cloudflare cũ',
                      subtitle:
                          'Giữ nguyên mã Cloudflare; chỉ đọc để nhập dữ liệu',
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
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
                                  onPressed:
                                      _busy ? null : () => _restore(entry),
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

  Future<void> _rotateVaultKey() async {
    final confirmed = await _confirm(
      title: 'Xoay khóa vault?',
      message:
          'Toàn bộ bản ghi trên Firestore sẽ được mã hóa lại bằng khóa '
          'vault mới; mọi thiết bị còn hoạt động nhận envelope mới, thiết bị '
          'đã thu hồi không giải được khóa mới. Bản cũ vẫn trong lịch sử để '
          'khôi phục. Nếu mất mạng giữa chừng, dữ liệu trên máy vẫn giữ '
          'nguyên và lần đồng bộ sau sẽ hoàn tất xoay khóa.',
    );
    if (!confirmed) return;
    await _run('Đang xoay khóa vault và mã hóa lại bản ghi…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.rotateVaultKey();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Đã xoay khóa vault; các thiết bị khác sẽ nhận khóa mới khi đồng '
              'bộ. Nếu đang dùng khóa khôi phục, hãy tạo khóa khôi phục mới.',
            ),
          ),
        );
      }
    });
  }

  Future<void> _rotateRecoveryKey() async {
    await _run('Đang tạo khóa khôi phục mới…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final recoveryKey = await engine.rotateRecoveryKey();
      if (!mounted) return;
      var saved = false;
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              final theme = Theme.of(context);
              return AlertDialog(
                title: const Text('Khóa khôi phục mới'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Khóa này chỉ hiển thị một lần. Hãy lưu ở nơi an toàn; '
                        'không gửi lên máy chủ dưới dạng plaintext.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      SelectableText(
                        recoveryKey,
                        style: theme.textTheme.titleMedium?.copyWith(
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: saved,
                        onChanged:
                            (value) =>
                                setDialogState(() => saved = value ?? false),
                        title: const Text('Tôi đã lưu khóa ở nơi an toàn'),
                      ),
                      Text(
                        'Nếu mất hết thiết bị và khóa khôi phục, dữ liệu E2EE '
                        'có thể không phục hồi được.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                actions: [
                  FilledButton(
                    onPressed:
                        saved ? () => Navigator.pop(dialogContext, true) : null,
                    child: const Text('Đã lưu, tiếp tục'),
                  ),
                ],
              );
            },
          );
        },
      );
      if (confirmed != true || !mounted) return;
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Đã tạo/đổi khóa khôi phục; khóa chỉ hiển thị một lần.',
            ),
          ),
        );
      }
    });
  }

  Future<void> _recoverWithKey() async {
    final key = _recoveryKeyController.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Hãy nhập khóa khôi phục.')));
      return;
    }
    await _run('Đang khôi phục bằng khóa khôi phục…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.recoverWithRecoveryKey(
        key,
        deviceName: _deviceNameController.text.trim(),
      );
      final result = await engine.sync();
      if (!mounted) return;
      if (result.state == FirebaseSyncState.synced) {
        await _refreshAfterDataChange();
      }
      _recoveryKeyController.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã khôi phục khóa vault cho thiết bị này. '
              '${_resultMessage(result)}',
            ),
          ),
        );
      }
    });
  }

  Future<void> _createLinkCode() async {
    await _run('Đang tạo mã liên kết…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final code = await engine.createLinkCode();
      if (!mounted) return;
      setState(() => _activeLinkCode = code);
    });
  }

  Future<void> _approveLinks() async {
    await _run('Đang ký xác nhận thiết bị mới…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final count = await engine.approvePendingLinkJoins();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? 'Đã xác nhận $count thiết bị mới. Hãy bấm “Kiểm tra xác nhận” trên thiết bị mới.'
                : 'Chưa có thiết bị mới nào chờ xác nhận. Hãy nhập mã liên kết trên thiết bị mới trước.',
          ),
        ),
      );
    });
  }

  Future<void> _requestLinkJoin() async {
    final code = _linkCodeController.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Hãy nhập mã liên kết.')));
      return;
    }
    await _run('Đang gửi yêu cầu liên kết…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final request = await engine.requestLinkJoin(
        code,
        deviceName: _deviceNameController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _pendingJoin = request);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã gửi yêu cầu. Trên thiết bị cũ, mở màn hình này và bấm '
            '“Xác nhận thiết bị mới”.',
          ),
        ),
      );
    });
  }

  Future<void> _completeLinkJoin() async {
    final request = _pendingJoin;
    if (request == null) return;
    await _run('Đang kiểm tra xác nhận…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final done = await engine.completeLinkJoin(request);
      if (!mounted) return;
      if (!done) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Thiết bị cũ chưa xác nhận. Hãy bấm “Xác nhận thiết bị mới” '
              'trên thiết bị cũ rồi thử lại.',
            ),
          ),
        );
        return;
      }
      final result = await engine.sync();
      if (!mounted) return;
      if (result.state == FirebaseSyncState.synced) {
        await _refreshAfterDataChange();
      }
      if (!mounted) return;
      setState(() {
        _pendingJoin = null;
        _linkCodeController.clear();
      });
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã thêm thiết bị này vào vault. ${_resultMessage(result)}',
            ),
          ),
        );
      }
    });
  }

  Future<void> _revokeDevice(SyncDeviceInfo device) async {
    if (device.deviceId == _currentDeviceId) return;
    final confirmed = await _confirm(
      title: 'Thu hồi thiết bị?',
      message:
          'Thiết bị “${device.deviceName}” sẽ bị thu hồi khỏi vault và '
          'không đồng bộ được nữa, kể cả sau khi có mạng lại. Ứng dụng sẽ tự '
          'động xoay khóa vault: sinh khóa mới, mã hóa lại toàn bộ bản ghi và '
          'bọc envelope mới cho các thiết bị còn hoạt động, nên thiết bị bị thu '
          'hồi chỉ còn khóa cũ và không giải mã được dữ liệu mới. Thiết bị bị '
          'thu hồi muốn vào lại phải xác minh mới bằng khóa khôi phục hoặc mã '
          'liên kết. Nếu đang dùng khóa khôi phục, hãy tạo khóa khôi phục mới '
          'sau khi thu hồi.',
    );
    if (!confirmed) return;
    await _run('Đang thu hồi thiết bị và xoay khóa vault…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.revokeDevice(device.deviceId);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã thu hồi thiết bị “${device.deviceName}” và xoay khóa vault. '
              'Thiết bị bị thu hồi chỉ còn khóa cũ, không giải mã được dữ '
              'liệu mới. Nếu đang dùng khóa khôi phục, hãy tạo khóa khôi phục '
              'mới.',
            ),
          ),
        );
      }
    });
  }

  Future<void> _openBackup() async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => const BackupScreen()));
    if (!mounted) return;
    await _load();
  }

  Future<void> _deleteAccount() async {
    final confirmed = await _confirm(
      title: 'Xóa tài khoản?',
      message:
          'Tài khoản Google cùng toàn bộ dữ liệu đồng bộ trên Firestore '
          '(theo Firebase UID) sẽ bị xóa. Dữ liệu cục bộ trên máy vẫn còn. '
          'Ứng dụng sẽ yêu cầu xác thực lại bằng Google trước khi xóa; nếu '
          'xác thực lại thất bại hoặc mất mạng, dữ liệu vẫn giữ nguyên để thử '
          'lại. Hành động này không thể hoàn tác. Nếu mất hết thiết bị và khóa '
          'khôi phục, dữ liệu E2EE có thể không phục hồi được.',
    );
    if (!confirmed) return;
    await _run('Đang xác thực lại và xóa tài khoản…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      await engine.deleteAccountAndCloudData();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Đã xóa tài khoản và dữ liệu đồng bộ Firestore. Dữ liệu trên máy vẫn còn.',
            ),
          ),
        );
      }
    });
    await _load();
  }

  Future<void> _signIn() async {
    await _run('Đang đăng nhập bằng Google…', () async {
      final engine = ref.read(firebaseSyncEngineProvider);
      final result = await engine.signInWithGoogle();
      if (result.uid == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Chưa đăng nhập. Bạn vẫn dùng ứng dụng offline bình thường.',
              ),
            ),
          );
        }
        return;
      }
      if (result.state == FirebaseSyncState.synced) {
        await _refreshAfterDataChange();
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_resultMessage(result))));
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
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_resultMessage(result))));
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
            content: Text(
              'Đã đăng xuất. Dữ liệu trên máy vẫn được giữ nguyên.',
            ),
          ),
        );
      }
    });
  }

  Future<void> _restore(SyncHistoryEntry entry) async {
    final confirmed = await _confirm(
      title: 'Khôi phục phiên bản cũ?',
      message:
          'Dữ liệu hiện tại của bản ghi ${entry.recordId} sẽ được thay '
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
      message:
          'Dữ liệu sự kiện, ghi chú, yêu thích và cài đặt hiện tại trên '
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
    final AppSettings settings =
        ref.read(settingsProvider).valueOrNull ??
        await ref.read(settingsProvider.future);
    await ref
        .read(reminderSchedulerProvider)
        .syncAll(enabled: settings.notificationsEnabled);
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
      case 'rotation':
        return 'trước khi xoay khóa';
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

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _linkRemainingText(int expiresAt) {
    final remainingMs = expiresAt - DateTime.now().millisecondsSinceEpoch;
    if (remainingMs <= 0) return '(đã hết hạn)';
    final minutes = (remainingMs + 59999) ~/ 60000;
    return '(còn khoảng $minutes phút)';
  }

  String _formatDate(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$hour:$minute $day/$month/${value.year}';
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.device,
    required this.isCurrent,
    this.onRevoke,
  });

  final SyncDeviceInfo device;
  final bool isCurrent;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final revoked = device.revokedAt != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isCurrent
                  ? Icons.smartphone_rounded
                  : Icons.devices_other_rounded,
              size: 20,
              color: revoked ? scheme.error : scheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                device.deviceName,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (isCurrent) ...[
              _DeviceTag(
                label: 'Thiết bị này',
                color: scheme.primaryContainer,
                foreground: scheme.onPrimaryContainer,
              ),
              const SizedBox(width: 6),
            ],
            if (revoked)
              _DeviceTag(
                label: 'Đã thu hồi',
                color: scheme.errorContainer,
                foreground: scheme.onErrorContainer,
              )
            else if (!isCurrent)
              _DeviceTag(
                label: 'Đang hoạt động',
                color: scheme.secondaryContainer,
                foreground: scheme.onSecondaryContainer,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Public key (Ed25519):',
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        SelectableText(
          device.identityPublicKey,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 2),
        Text(
          'Public key trao đổi (X25519):',
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        SelectableText(
          device.exchangePublicKey,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Tạo lúc ${_formatDeviceTime(device.createdAt)} • hoạt động gần '
          'nhất ${_formatDeviceTime(device.lastSeenAt)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (revoked)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Thu hồi lúc ${_formatDeviceTime(device.revokedAt!)}',
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
        if (!isCurrent && !revoked && onRevoke != null) ...[
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onRevoke,
              icon: const Icon(Icons.block_rounded, size: 18),
              label: const Text('Thu hồi thiết bị'),
            ),
          ),
        ],
      ],
    );
  }
}

class _DeviceTag extends StatelessWidget {
  const _DeviceTag({
    required this.label,
    required this.color,
    required this.foreground,
  });

  final String label;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

String _formatDeviceTime(int millis) {
  final value = DateTime.fromMillisecondsSinceEpoch(millis);
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$hour:$minute $day/$month/${value.year}';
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
