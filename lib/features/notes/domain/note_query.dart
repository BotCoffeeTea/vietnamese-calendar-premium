import 'note_item.dart';

/// Lọc theo từ khóa/nhãn và sắp xếp ghi chú ghim lên đầu danh sách.
class NoteQuery {
  const NoteQuery({this.search = '', this.label});

  final String search;
  final NoteLabel? label;

  bool get isActive => search.trim().isNotEmpty || label != null;

  List<NoteItem> apply(List<NoteItem> notes) {
    final normalized = search.trim().toLowerCase();
    final filtered =
        notes.where((note) {
          if (label != null && note.label != label) return false;
          if (normalized.isEmpty) return true;
          return '${note.title} ${note.content}'.toLowerCase().contains(
            normalized,
          );
        }).toList();
    filtered.sort((a, b) => _compare(a, b));
    return filtered;
  }

  int _compare(NoteItem a, NoteItem b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    final byUpdated = b.updatedAt.compareTo(a.updatedAt);
    if (byUpdated != 0) return byUpdated;
    return a.id.compareTo(b.id);
  }
}
