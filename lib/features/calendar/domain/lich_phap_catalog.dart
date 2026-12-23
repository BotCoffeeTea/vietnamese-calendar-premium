import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'lich_phap_verification.dart';

/// Một nguồn tham khảo của kho lịch pháp.
class LichPhapSource {
  const LichPhapSource({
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

  /// Tác giả của sách/nguồn nếu đã xác minh được; không tự điền.
  final String? author;

  /// Năm xuất bản nếu đã xác minh được; không tự điền.
  final String? year;

  /// Trang trích dẫn nếu đã xác minh được; không tự điền.
  final String? page;

  /// URL nguồn công khai nếu có.
  final String? url;

  final LichPhapVerificationStatus verificationStatus;
}

/// Một bản ghi lịch pháp có cấu trúc (Trực, Tú, sao tốt/xấu, thần ngày).
class LichPhapEntry {
  const LichPhapEntry({
    required this.id,
    required this.name,
    required this.hanViet,
    required this.aliases,
    required this.meaning,
    required this.classification,
    required this.polarity,
    required this.goodFor,
    required this.avoid,
    required this.formula,
    required this.direction,
    required this.element,
    required this.order,
    required this.calculationMethod,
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
  final String classification;

  /// `cat`, `hung`, `hoang_dao` hoặc `hac_dao` (rỗng với Trực và Tú).
  final String polarity;
  final List<String> goodFor;
  final List<String> avoid;

  /// Mã công thức đã triển khai trong [LichPhapEngine]; null nếu chưa có
  /// công thức được xác minh (không tự bịa công thức).
  final String? formula;
  final String? direction;
  final String? element;
  final int? order;
  final String calculationMethod;
  final List<String> sourceIds;
  final String confidence;
  final String variantNotes;
  final String license;
  final String version;

  bool get hasImplementedFormula => formula != null;

  LichPhapVerificationStatus get verificationStatus =>
      LichPhapVerificationStatus.fromConfidence(confidence);

  String get verificationLabel => verificationStatus.label;

  String get label => hanViet.isEmpty ? name : '$name ($hanViet)';
}

/// Kho dữ liệu lịch pháp tĩnh trong `assets/data/lich_phap/`.
class LichPhapCatalog {
  const LichPhapCatalog({
    required this.sources,
    required this.truc,
    required this.nhiThapBatTu,
    required this.catStars,
    required this.hungStars,
    required this.thanNgay,
    required this.calculationMethods,
    required this.trucCalculationMethod,
    required this.trucVariantNotes,
    required this.tuCalculationMethod,
    required this.tuAnchorStatus,
    required this.tuVariantNotes,
    required this.saoVariantNotes,
    required this.licenseStatus,
  });

  static const String _base = 'assets/data/lich_phap';
  static const List<String> assetPaths = <String>[
    '$_base/sources.json',
    '$_base/truc.json',
    '$_base/nhi_thap_bat_tu.json',
    '$_base/sao.json',
  ];

  static Future<LichPhapCatalog>? _cached;

  static Future<LichPhapCatalog> load() => _cached ??= _loadAll();

  static Future<LichPhapCatalog> _loadAll() async {
    final raw = <String>[];
    for (final path in assetPaths) {
      raw.add(await rootBundle.loadString(path));
    }
    return LichPhapCatalog.fromJsonStrings(
      sourcesJson: raw[0],
      trucJson: raw[1],
      tuJson: raw[2],
      saoJson: raw[3],
    );
  }

  factory LichPhapCatalog.fromJsonStrings({
    required String sourcesJson,
    required String trucJson,
    required String tuJson,
    required String saoJson,
  }) {
    final sourcesMap = _asMap(jsonDecode(sourcesJson));
    final trucMap = _asMap(jsonDecode(trucJson));
    final tuMap = _asMap(jsonDecode(tuJson));
    final saoMap = _asMap(jsonDecode(saoJson));

    final sources = _asList(sourcesMap['sources'])
        .map(_asMap)
        .map(
          (map) => LichPhapSource(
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

    final calculationMethods = _stringMap(saoMap['calculationMethods']);
    final thanNgay = _entries(
      _asList(saoMap['thanNgay']),
      calculationMethods: calculationMethods,
    )..sort((a, b) => (a.order ?? 0).compareTo(b.order ?? 0));

    return LichPhapCatalog(
      sources: sources,
      truc: _entries(
        _asList(trucMap['entries']),
        calculationMethods: calculationMethods,
      ),
      nhiThapBatTu: _entries(
        _asList(tuMap['entries']),
        calculationMethods: calculationMethods,
      ),
      catStars: _entries(
        _asList(saoMap['cat']),
        calculationMethods: calculationMethods,
      ),
      hungStars: _entries(
        _asList(saoMap['hung']),
        calculationMethods: calculationMethods,
      ),
      thanNgay: thanNgay,
      calculationMethods: calculationMethods,
      trucCalculationMethod: _str(trucMap['calculationMethod']),
      trucVariantNotes: _str(trucMap['variantNotes']),
      tuCalculationMethod: _str(tuMap['calculationMethod']),
      tuAnchorStatus: _str(tuMap['anchorStatus']),
      tuVariantNotes: _str(tuMap['variantNotes']),
      saoVariantNotes: _str(saoMap['variantNotes']),
      licenseStatus: _str(trucMap['licenseStatus']),
    );
  }

  final List<LichPhapSource> sources;
  final List<LichPhapEntry> truc;
  final List<LichPhapEntry> nhiThapBatTu;
  final List<LichPhapEntry> catStars;
  final List<LichPhapEntry> hungStars;
  final List<LichPhapEntry> thanNgay;
  final Map<String, String> calculationMethods;
  final String trucCalculationMethod;
  final String trucVariantNotes;
  final String tuCalculationMethod;
  final String tuAnchorStatus;
  String get tuAnchorLabel =>
      tuAnchorStatus == 'verified' ? 'Đã xác minh' : 'Chưa xác minh';
  final String tuVariantNotes;
  final String saoVariantNotes;
  final String licenseStatus;

  LichPhapSource? sourceById(String id) {
    for (final source in sources) {
      if (source.id == id) return source;
    }
    return null;
  }

  List<LichPhapEntry> get implementedCatStars =>
      catStars.where((entry) => entry.hasImplementedFormula).toList();

  List<LichPhapEntry> get implementedHungStars =>
      hungStars.where((entry) => entry.hasImplementedFormula).toList();

  LichPhapEntry? trucAt(int index) {
    if (index < 0 || index >= truc.length) return null;
    return truc[index];
  }

  LichPhapEntry? thanNgayAt(int index) {
    for (final entry in thanNgay) {
      if (entry.order == index) return entry;
    }
    return null;
  }

  LichPhapEntry? entryById(String id) {
    for (final group in <List<LichPhapEntry>>[
      truc,
      nhiThapBatTu,
      catStars,
      hungStars,
      thanNgay,
    ]) {
      for (final entry in group) {
        if (entry.id == id) return entry;
      }
    }
    return null;
  }

  String methodFor(String? formula) {
    if (formula == null) return '';
    return calculationMethods[formula] ?? '';
  }

  String sourceTitles(List<String> ids) {
    return ids.map((id) => sourceById(id)?.title ?? id).join('; ');
  }

  String sourceLine(List<String> ids) => 'Nguồn: ${sourceTitles(ids)}';

  static List<LichPhapEntry> _entries(
    List<Object?> raw, {
    Map<String, String> calculationMethods = const <String, String>{},
  }) {
    return raw
        .map(_asMap)
        .map(
          (map) => _entry(
            map,
            calculationMethods: calculationMethods,
          ),
        )
        .toList(growable: false);
  }

  static LichPhapEntry _entry(
    Map<String, Object?> map, {
    Map<String, String> calculationMethods = const <String, String>{},
  }) {
    final formula = map['formula'] is String ? map['formula']! as String : null;
    final explicitMethod = _str(map['calculationMethod']);
    final fallbackMethod = formula == null
        ? 'Chưa có công thức được xác minh trong bản này; chỉ ghi nhận tên, '
            'phân loại, ý nghĩa tham khảo và nguồn.'
        : (calculationMethods[formula] ??
            'Công thức $formula đã triển khai; chưa đối chiếu bản in.');
    return LichPhapEntry(
      id: _str(map['id']),
      name: _str(map['name']),
      hanViet: _str(map['hanViet']),
      aliases: _strings(map['aliases']),
      meaning: _str(map['meaning']),
      classification: _str(map['classification']),
      polarity: _str(map['polarity']),
      goodFor: _strings(map['goodFor']),
      avoid: _strings(map['avoid']),
      formula: formula,
      direction:
          map['direction'] is String ? map['direction']! as String : null,
      element: map['element'] is String ? map['element']! as String : null,
      order: map['order'] is num ? (map['order']! as num).toInt() : null,
      calculationMethod:
          explicitMethod.isNotEmpty ? explicitMethod : fallbackMethod,
      sourceIds: _strings(map['sources']),
      confidence: _str(map['confidence']),
      variantNotes: _str(map['variantNotes']),
      license: _str(map['license']),
      version: _str(map['version']),
    );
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

  static Map<String, String> _stringMap(Object? raw) {
    final map = _asMap(raw);
    return map.map((key, value) => MapEntry(key, _str(value)));
  }
}
