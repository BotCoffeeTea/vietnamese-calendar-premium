import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/local_data_change_notifier.dart';
import '../../../core/providers.dart';
import '../domain/firebase_sync_models.dart';

/// Tự đồng bộ khi dữ liệu local thay đổi, khi mở/trở lại ứng dụng và khi
/// mạng có lại.
///
/// Các thay đổi liên tiếp (sự kiện, ghi chú, nhắc, bài văn khấn riêng, yêu
/// thích, lịch sử, cài đặt) được gộp bằng debounce ngắn trước khi đồng bộ. Lỗi
/// mạng/timeout/token hết hạn được thử lại có backoff giới hạn; khi chưa đăng
/// nhập hoặc chưa cấu hình Firebase thì không làm gì và không báo lỗi, dữ liệu
/// local vẫn dùng bình thường.
class FirebaseSyncAutoSync extends ConsumerStatefulWidget {
  const FirebaseSyncAutoSync({super.key, required this.child});

  final Widget child;

  /// Thời gian gộp các thay đổi local liên tiếp trước khi đồng bộ.
  static const Duration localChangeDebounce = Duration(milliseconds: 1500);

  /// Backoff giới hạn cho lỗi mạng/timeout/token hết hạn/lỗi tạm thời.
  static const List<Duration> retryDelays = <Duration>[
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(seconds: 60),
    Duration(seconds: 120),
    Duration(seconds: 300),
  ];

  @override
  ConsumerState<FirebaseSyncAutoSync> createState() =>
      _FirebaseSyncAutoSyncState();
}

class _FirebaseSyncAutoSyncState extends ConsumerState<FirebaseSyncAutoSync>
    with WidgetsBindingObserver {
  StreamSubscription<void>? _changeSubscription;
  Timer? _debounceTimer;
  Timer? _retryTimer;
  int _retryStep = 0;
  bool _syncing = false;
  bool _pendingSync = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _changeSubscription =
        LocalDataChangeNotifier.instance.stream.listen((_) {
      _scheduleDebouncedSync();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoSync();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _changeSubscription?.cancel();
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _autoSync();
    }
  }

  void _scheduleDebouncedSync() {
    if (_disposed) return;
    _debounceTimer?.cancel();
    _pendingSync = true;
    _debounceTimer = Timer(FirebaseSyncAutoSync.localChangeDebounce, () {
      _debounceTimer = null;
      _autoSync();
    });
  }

  Future<void> _autoSync({bool isRetry = false}) async {
    if (_disposed) return;
    if (_syncing) {
      // Không đồng bộ trùng khi đang đồng bộ; hẹn một lượt sau khi xong.
      _pendingSync = true;
      return;
    }
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    if (!isRetry) _retryStep = 0;
    final engine = ref.read(firebaseSyncEngineProvider);
    if (!engine.isConfigured) {
      _pendingSync = false;
      return;
    }
    _syncing = true;
    _pendingSync = false;
    try {
      final current = await engine.status();
      if (_disposed) return;
      if (current.uid == null) {
        _retryStep = 0;
        return;
      }
      final result = await engine.sync();
      if (_disposed) return;
      final state = result.state;
      if (_isRetryable(state)) {
        _scheduleRetry();
      } else {
        _retryStep = 0;
        _retryTimer?.cancel();
        _retryTimer = null;
      }
    } catch (_) {
      // Lỗi bất ngờ không được làm hỏng trải nghiệm offline.
      _scheduleRetry();
    } finally {
      _syncing = false;
      if (!_disposed && _pendingSync) {
        _pendingSync = false;
        scheduleMicrotask(_autoSync);
      }
    }
  }

  bool _isRetryable(FirebaseSyncState state) {
    return state == FirebaseSyncState.waitingForNetwork ||
        state == FirebaseSyncState.authError ||
        state == FirebaseSyncState.quotaExceeded ||
        state == FirebaseSyncState.error;
  }

  void _scheduleRetry() {
    if (_disposed) return;
    _retryTimer?.cancel();
    _retryTimer = null;
    final delays = FirebaseSyncAutoSync.retryDelays;
    if (_retryStep >= delays.length) return;
    final delay = delays[_retryStep];
    _retryStep += 1;
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      _autoSync(isRetry: true);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
