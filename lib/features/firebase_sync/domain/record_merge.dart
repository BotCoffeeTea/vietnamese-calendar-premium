import 'dart:convert';

import 'firebase_sync_models.dart';

/// Kết quả hợp nhất một bản ghi từ hai thiết bị.
class SyncMergeResult {
  const SyncMergeResult({
    required this.fields,
    required this.conflictingFields,
    required this.winner,
  });

  final Map<String, Object?> fields;

  /// Các trường mà cả hai bên cùng sửa thành giá trị khác nhau.
  final List<String> conflictingFields;

  /// `local`, `remote` hoặc `same` (không có xung đột trường).
  final String winner;
}

/// So sánh hai tập trường bất kể thứ tự khóa, coi 1 và 1.0 là bằng nhau.
bool syncFieldsEqual(Map<String, Object?>? a, Map<String, Object?>? b) {
  if (a == null || b == null) return a == null && b == null;
  return encodeSyncFields(a) == encodeSyncFields(b);
}

/// Hợp nhất ba chiều cho một bản ghi.
///
/// - Trường chỉ một bên đổi so với [base] thì lấy bên đó.
/// - Hai bên cùng đổi thành giá trị khác nhau thì ghi vào
///   [SyncMergeResult.conflictingFields] và chọn bên thắng theo thứ tự có thể
///   dự đoán: `(revision, deviceId)` lớn hơn thắng. Không phụ thuộc đồng hồ
///   thiết bị.
SyncMergeResult mergeSyncRecordFields({
  required Map<String, Object?>? base,
  required Map<String, Object?> local,
  required Map<String, Object?> remote,
  required int localRevision,
  required int remoteRevision,
  required String localDeviceId,
  required String remoteDeviceId,
}) {
  final keys =
      <String>{
          ...local.keys,
          ...remote.keys,
          if (base != null) ...base.keys,
        }.toList()
        ..sort();

  final bool remoteWins =
      remoteRevision > localRevision ||
      (remoteRevision == localRevision &&
          remoteDeviceId.compareTo(localDeviceId) > 0);

  final merged = <String, Object?>{};
  final conflicts = <String>[];

  for (final key in keys) {
    final localValue = local[key];
    final remoteValue = remote[key];
    final baseValue = base?[key];

    final localCanonical = _canonicalScalar(localValue);
    final remoteCanonical = _canonicalScalar(remoteValue);

    if (localCanonical == remoteCanonical) {
      if (local.containsKey(key)) merged[key] = localValue;
      continue;
    }
    if (base != null) {
      final baseCanonical = _canonicalScalar(baseValue);
      if (localCanonical == baseCanonical) {
        // Thiết bị này không đổi trường, bản trên máy chủ đổi.
        merged[key] = remoteValue;
        continue;
      }
      if (remoteCanonical == baseCanonical) {
        // Bản trên máy chủ không đổi trường, thiết bị này đổi.
        merged[key] = localValue;
        continue;
      }
    }
    // Cùng sửa một trường thành giá trị khác nhau (hoặc không có bản gốc).
    conflicts.add(key);
    merged[key] = remoteWins ? remoteValue : localValue;
  }

  final winner = conflicts.isEmpty ? 'same' : (remoteWins ? 'remote' : 'local');
  return SyncMergeResult(
    fields: merged,
    conflictingFields: conflicts,
    winner: winner,
  );
}

String _canonicalScalar(Object? value) {
  if (value == null) return 'null';
  if (value is num) {
    if (value.isNaN || value.isInfinite) return 'null';
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }
  if (value is bool) return value ? 'true' : 'false';
  if (value is Map) {
    final entries =
        value.entries
            .map((entry) => '${entry.key}:${_canonicalScalar(entry.value)}')
            .toList()
          ..sort();
    return '{${entries.join(',')}}';
  }
  if (value is List) {
    return '[${value.map(_canonicalScalar).join(',')}]';
  }
  return jsonEncode(value.toString());
}
