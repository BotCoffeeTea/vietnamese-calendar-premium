import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/notes/data/notes_repository.dart';
import '../../features/notes/domain/note_item.dart';
import 'core_providers.dart';

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  return NotesRepository(ref.watch(appDatabaseProvider));
});

final notesProvider = FutureProvider<List<NoteItem>>((ref) async {
  return ref.watch(notesRepositoryProvider).getAll();
});
