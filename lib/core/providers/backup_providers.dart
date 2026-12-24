import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/data/backup_service.dart';
import 'core_providers.dart';
import 'events_providers.dart';
import 'notes_providers.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    ref.watch(appDatabaseProvider),
    ref.watch(eventRepositoryProvider),
    ref.watch(notesRepositoryProvider),
  );
});
