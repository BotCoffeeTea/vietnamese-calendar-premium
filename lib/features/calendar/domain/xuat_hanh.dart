import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'lich_phap_verification.dart';

/// Một nguồn văn bản của kho xuất hành.
class XuatHanhSource {
  const XuatHanhSource({
    required this.id,
    required this.title,
    required this.kind,
    required this.note,
    this.author,
    this.year,
    this.page,
    this.url,
    this.verificationStatus = LichPhapVerificationStatus.unverified,
  });

  final String id;
  final String title;
  final String kind;
  final String note;
  final String? author;
  final String? year;
  final String? page;
  final String? url;
  final LichPhapVerificationStatus verificationStatus;
}

/// Mô tả một trong bốn hệ thống xuất hành.
class XuatHanhSystem {
  const XuatHanhSystem({
    required this.id,
    required this.name,
    required this.systemName,
    required this.status,
    required this.statusLabel,
    required this.meaning,
    required this.calculationMethod,
    required this.cycle,
    required this.note,
    required this.sourceIds,
    required this.confidence,
    required this.version,
  });

  final String id;
  final String name;
  final String systemName;

  /// `implemented` nếu đã có bảng hiện có; `unverified` nếu chưa xác minh
  /// thuật toán (ví dụ giờ xuất hành Lý Thuần Phong).
  final String status;
  final String statusLabel;
  final String meaning;
  final String calculationMethod;
  final String cycle;
  final String note;
  final List<String> sourceIds;
  final String confidence;
  final String version;

  bool get isUnverified => status == 'unverified';
}

/// Một trạng thái trong hệ giờ xuất hành sáu trạng thái.
class XuatHanhState {
  const XuatHanhState({
    required this.id,
    required this.name,
    required this.hanViet,
    required this.aliases,
    required this.meaning,
    required this.notion,
    required this.notionLabel,
    required this.calculationMethod,
    required this.cycle,
    required this.goodFor,
    required this.avoid,
    required this.sourceIds,
    required this.confidence,
    required this.variantNotes,
    required this.license,
    required this.version,
  });

  final String id;
  final String name;
  final String hanViet;
  final List<String> aliases;
  final String meaning;
  final String notion;
  final String notionLabel;
  final String calculationMethod;
  final String cycle;
  final List<String> goodFor;
  final List<String> avoid;
  final List<String> sourceIds;
  final String confidence;
  final String variantNotes;
  final String license;
  final String version;

  String get label => hanViet.isEmpty ? name : '$name ($hanViet)';
}

/// Một hướng Tài Thần hoặc Hỷ Thần theo thiên can ngày.
class XuatHanhDirection {
  const XuatHanhDirection({
    required this.id,
    required this.systemId,
    required this.can,
    required this.canIndex,
    required this.direction,
    required this.meaning,
    required this.notion,
    required this.notionLabel,
    required this.calculationMethod,
    required this.cycle,
    required this.goodFor,
    required this.avoid,
    required this.sourceIds,
    required this.confidence,
    required this.variantNotes,
    required this.license,
    required this.version,
  });

  final String id;
  final String systemId;
  final String can;
  final int canIndex;
  final String direction;
  final String meaning;
  final String notion;
  final String notionLabel;
  final String calculationMethod;
  final String cycle;
  final List<String> goodFor;
  final List<String> avoid;
  final List<String> sourceIds;
  final String confidence;
  final String variantNotes;
  final String license;
  final String version;
}

/// Một mục đích tra cứu xuất hành.
class XuatHanhPurpose {
  const XuatHanhPurpose({
    required this.id,
    required this.label,
    required this.note,
    required this.focusDirections,
    required this.tableIds,
  });

  final String id;
  final String label;
  final String note;

  /// Các hướng cần xem kèm: `tai_than`, `hy_than`.
  final List<String> focusDirections;

  /// Các bảng hệ thống liên quan của mục đích này.
  final List<String> tableIds;
}

/// Kho dữ liệu xuất hành trong `assets/data/lich_phap/xuat_hanh.json`.
class XuatHanhCatalog {
  const XuatHanhCatalog({
    required this.sources,
    required this.licenseStatus,
    required this.variantNotes,
    required this.confidence,
    required this.referenceFrame,
    required this.systems,
    required this.states,
    required this.taiThanDirections,
    required this.hyThanDirections,
    required this.purposes,
  });

  static const String _base = 'assets/data/lich_phap';
  static const List<String> assetPaths = <String>[
    '$_base/sources.json',
    '$_base/xuat_hanh.json',
  ];

  static Future<XuatHanhCatalog>? _cached;

  static Future<XuatHanhCatalog> load() => _cached ??= _loadAll();

  static Future<XuatHanhCatalog> _loadAll() async {
    final sourcesJson = await rootBundle.loadString(assetPaths[0]);
    final xuatHanhJson = await rootBundle.loadString(assetPaths[1]);
    return XuatHanhCatalog.fromJsonStrings(
      sourcesJson: sourcesJson,
      xuatHanhJson: xuatHanhJson,
    );
  }

  factory XuatHanhCatalog.fromJsonStrings({
    required String sourcesJson,
    required String xuatHanhJson,
  }) {
    final sourcesMap = _asMap(jsonDecode(sourcesJson));
    final xuatMap = _asMap(jsonDecode(xuatHanhJson));

    final sources = _asList(sourcesMap['sources'])
        .map(_asMap)
        .map(
          (map) => XuatHanhSource(
            id: _str(map['id']),
            title: _str(map['title']),
            kind: _str(map['kind']),
            note: _str(map['note']),
            author: _str(map['author']).isEmpty ? null : _str(map['author']),
            year: _str(map['year']).isEmpty ? null : _str(map['year']),
            page: _str(map['page']).isEmpty ? null : _str(map['page']),
            url: _str(map['url']).isEmpty ? null : _str(map['url']),
            verificationStatus: LichPhapVerificationStatus.fromConfidence(
              _str(map['verificationStatus']),
            ),
          ),
        )
        .toList(growable: false);

    final systems = _asList(xuatMap['systems'])
        .map(_asMap)
        .map(
          (map) => XuatHanhSystem(
            id: _str(map['id']),
            name: _str(map['name']),
            systemName: _str(map['systemName']),
            status: _str(map['status']),
            statusLabel: _str(map['statusLabel']),
            meaning: _str(map['meaning']),
            calculationMethod: _str(map['calculationMethod']),
            cycle: _str(map['cycle']),
            note: _str(map['note']),
            sourceIds: _strings(map['sources']),
            confidence: _str(map['confidence']),
            version: _str(map['version']),
          ),
        )
        .toList(growable: false);

    final states = _asList(xuatMap['states'])
        .map(_asMap)
        .map(
          (map) => XuatHanhState(
            id: _str(map['id']),
            name: _str(map['name']),
            hanViet: _str(map['hanViet']),
            aliases: _strings(map['aliases']),
            meaning: _str(map['meaning']),
            notion: _str(map['notion']),
            notionLabel: _str(map['notionLabel']),
            calculationMethod: _str(map['calculationMethod']),
            cycle: _str(map['cycle']),
            goodFor: _strings(map['goodFor']),
            avoid: _strings(map['avoid']),
            sourceIds: _strings(map['sources']),
            confidence: _str(map['confidence']),
            variantNotes: _str(map['variantNotes']),
            license: _str(map['license']),
            version: _str(map['version']),
          ),
        )
        .toList(growable: false);

    final taiThan = _directions(
      _asList(xuatMap['huongTaiThan']),
      systemId: 'huong_tai_than',
    );
    final hyThan = _directions(
      _asList(xuatMap['huongHyThan']),
      systemId: 'huong_hy_than',
    );

    final purposes = _asList(xuatMap['purposes'])
        .map(_asMap)
        .map(
          (map) => XuatHanhPurpose(
            id: _str(map['id']),
            label: _str(map['label']),
            note: _str(map['note']),
            focusDirections: _strings(map['focusDirections']),
            tableIds: _strings(map['tables']),
          ),
        )
        .toList(growable: false);

    return XuatHanhCatalog(
      sources: sources,
      licenseStatus: _str(xuatMap['licenseStatus']),
      variantNotes: _str(xuatMap['variantNotes']),
      confidence: _str(xuatMap['confidence']),
      referenceFrame: _str(xuatMap['referenceFrame']),
      systems: systems,
      states: states,
      taiThanDirections: taiThan,
      hyThanDirections: hyThan,
      purposes: purposes,
    );
  }

  final List<XuatHanhSource> sources;
  final String licenseStatus;
  final String variantNotes;
  final String confidence;
  final String referenceFrame;
  final List<XuatHanhSystem> systems;
  final List<XuatHanhState> states;
  final List<XuatHanhDirection> taiThanDirections;
  final List<XuatHanhDirection> hyThanDirections;
  final List<XuatHanhPurpose> purposes;

  XuatHanhSource? sourceById(String id) {
    for (final source in sources) {
      if (source.id == id) return source;
    }
    return null;
  }

  XuatHanhSystem? systemById(String id) {
    for (final system in systems) {
      if (system.id == id) return system;
    }
    return null;
  }

  XuatHanhPurpose? purposeById(String id) {
    for (final purpose in purposes) {
      if (purpose.id == id) return purpose;
    }
    return null;
  }

  XuatHanhDirection? taiThanForCan(int canIndex) {
    for (final direction in taiThanDirections) {
      if (direction.canIndex == canIndex) return direction;
    }
    return null;
  }

  XuatHanhDirection? hyThanForCan(int canIndex) {
    for (final direction in hyThanDirections) {
      if (direction.canIndex == canIndex) return direction;
    }
    return null;
  }

  String sourceTitles(List<String> ids) {
    return ids.map((id) => sourceById(id)?.title ?? id).join('; ');
  }

  String sourceLine(List<String> ids) => 'Nguồn: ${sourceTitles(ids)}';

  static List<XuatHanhDirection> _directions(
    List<Object?> raw, {
    required String systemId,
  }) {
    return raw
        .map(_asMap)
        .map((map) {
          return XuatHanhDirection(
            id: _str(map['id']),
            systemId: systemId,
            can: _str(map['can']),
            canIndex:
                map['canIndex'] is num ? (map['canIndex']! as num).toInt() : -1,
            direction: _str(map['direction']),
            meaning: _str(map['meaning']),
            notion: _str(map['notion']),
            notionLabel: _str(map['notionLabel']),
            calculationMethod: _str(map['calculationMethod']),
            cycle: _str(map['cycle']),
            goodFor: _strings(map['goodFor']),
            avoid: _strings(map['avoid']),
            sourceIds: _strings(map['sources']),
            confidence: _str(map['confidence']),
            variantNotes: _str(map['variantNotes']),
            license: _str(map['license']),
            version: _str(map['version']),
          );
        })
        .toList(growable: false);
  }

  static Map<String, Object?> _asMap(Object? raw) {
    if (raw is Map<Object?, Object?>) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, Object?>{};
  }

  static List<Object?> _asList(Object? raw) {
    if (raw is List<Object?>) return raw;
    return const <Object?>[];
  }

  static String _str(Object? raw) => raw is String ? raw : '';

  static List<String> _strings(Object? raw) {
    if (raw is! List<Object?>) return const <String>[];
    return raw.whereType<String>().toList(growable: false);
  }
}
