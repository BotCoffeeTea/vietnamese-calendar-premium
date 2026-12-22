import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/firebase_sync_models.dart';

/// Tự đồng bộ khi mở ứng dụng/trở lại ứng dụng và thử lại khi đang chờ mạng.
///
/// Không chặn khởi động ứng dụng; khi chưa đăng nhập hoặc chưa cấu hình
/// Firebase thì không làm gì.
class FirebaseSyncAutoSync extends ConsumerStatefulWidget {
  const FirebaseSyncAutoSync({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  ConsumerState<FirebaseSyncAutoSync> createState() =>
      _FirebaseSyncAutoSyncState();
}

class _FirebaseSyncAutoSyncState extends ConsumerState<FirebaseSyncAutoSync>
    with WidgetsBindingObserver {
  static const List<int> _retrySeconds = <int>[15, 30, 60, 120, 300];

  Timer? _retryTimer;
  int _retryStep = 0;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoSync();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _retryTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _autoSync();
    }
  }

  Future<void> _autoSync() async {
    if (!mounted || _syncing) return;
    final engine = ref.read(firebaseSyncEngineProvider);
    if (!engine.isConfigured) return;
    _syncing = true;
    try {
      final current = await engine.status();
      if (current.uid == null) return;
      final result = await engine.sync();
      _scheduleRetryIfNeeded(result.state);
    } catch (_) {
      // Đồng bộ không được làm hỏng trải nghiệm offline.
    } finally {
      _syncing = false;
    }
  }

  void _scheduleRetryIfNeeded(FirebaseSyncState state) {
    _retryTimer?.cancel();
    _retryTimer = null;
    if (!mounted) return;
    if (state != FirebaseSyncState.waitingForNetwork) {
      _retryStep = 0;
      return;
    }
    final index = _retryStep.clamp(0, _retrySeconds.length - 1);
    _retryStep += 1;
    _retryTimer = Timer(
      Duration(seconds: _retrySeconds[index]),
      _autoSync,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
