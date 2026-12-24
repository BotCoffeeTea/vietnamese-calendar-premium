import 'package:flutter/foundation.dart';

enum NoteLabel {
  important('Quan trọng'),
  family('Gia đình'),
  work('Công việc'),
  other('Khác');

  const NoteLabel(this.label);

  final String label;
}

NoteLabel? parseNoteLabel(Object? value) {
  if (value is! String) return null;
  for (final label in NoteLabel.values) {
    if (label.name == value) return label;
  }
  return null;
}

@immutable
class NoteItem {
  const NoteItem({
    required this.id,
    required this.title,
    required this.content,
    this.eventId,
    this.pinned = false,
    this.label,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String title;
  final String content;
  final String? eventId;
  final bool pinned;
  final NoteLabel? label;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  NoteItem copyWith({
    String? title,
    String? content,
    String? eventId,
    bool? pinned,
    NoteLabel? label,
    bool clearLabel = false,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return NoteItem(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      eventId: eventId ?? this.eventId,
      pinned: pinned ?? this.pinned,
      label: clearLabel ? null : (label ?? this.label),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'content': content,
      'event_id': eventId,
      'pinned': pinned ? 1 : 0,
      'label': label?.name,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'deleted_at': deletedAt?.millisecondsSinceEpoch,
    };
  }

  factory NoteItem.fromMap(Map<String, Object?> map) {
    return NoteItem(
      id: map['id']! as String,
      title: (map['title'] ?? '') as String,
      content: (map['content'] ?? '') as String,
      eventId: map['event_id'] as String?,
      pinned: ((map['pinned'] as num?)?.toInt() ?? 0) == 1,
      label: parseNoteLabel(map['label']),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as int?) ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as int?) ?? 0,
      ),
      deletedAt:
          map['deleted_at'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(map['deleted_at']! as int),
    );
  }
}
