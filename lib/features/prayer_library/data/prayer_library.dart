import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/prayer_article.dart';
import '../domain/prayer_library_audit.dart';

class PrayerLibrary {
  PrayerLibrary._();

  static const List<String> _assetPaths = <String>[
    'assets/data/prayers.json',
    'assets/data/prayers_extra_1.json',
    'assets/data/prayers_extra_2.json',
  ];

  static List<PrayerArticle>? _cache;

  static Future<List<PrayerArticle>> load() async {
    final cached = _cache;
    if (cached != null) return cached;

    final articles = <PrayerArticle>[];
    for (final assetPath in _assetPaths) {
      final raw = await rootBundle.loadString(assetPath);
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) {
        throw FormatException(
          'Định dạng thư viện văn khấn không hợp lệ: $assetPath',
        );
      }
      final items = decoded['articles'];
      if (items is! List<Object?>) {
        throw FormatException('Thiếu danh sách articles: $assetPath');
      }
      for (final item in items.whereType<Map<Object?, Object?>>()) {
        articles.add(
          PrayerArticle.fromLegacyJson(
            item.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      }
    }

    if (articles.isEmpty) {
      throw const FormatException('Thư viện văn khấn đang trống.');
    }
    final ids = <String>{};
    final titles = <String>{};
    for (final article in articles) {
      if (!ids.add(article.id)) {
        throw FormatException('Trùng ID bài văn khấn: ${article.id}');
      }
      final normalizedTitle = normalizePrayerText(article.title);
      if (!titles.add(normalizedTitle)) {
        throw FormatException(
          'Trùng tiêu đề bài văn khấn: ${article.title}',
        );
      }
      if (article.id.isEmpty ||
          article.title.isEmpty ||
          article.category.isEmpty ||
          article.prayerText.isEmpty ||
          article.intro.isEmpty ||
          article.offeringGuide.isEmpty ||
          article.explanation.isEmpty ||
          article.version.isEmpty ||
          article.sourceReferences.isEmpty ||
          article.sourceReferences.any(
            (reference) => reference.title.isEmpty || reference.note.isEmpty,
          )) {
        throw FormatException(
          'Bài văn khấn thiếu metadata bắt buộc: ${article.id}',
        );
      }
    }

    _cache = List<PrayerArticle>.unmodifiable(articles);
    return _cache!;
  }

  static Future<List<PrayerArticle>> search(String query) async {
    final articles = await load();
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return articles;
    return articles
        .where((article) => article.searchText.contains(normalized))
        .toList(growable: false);
  }

  static Future<List<String>> categories() async {
    final articles = await load();
    final values = articles.map((article) => article.category).toSet().toList();
    values.sort();
    return values;
  }

  /// Danh sách nhóm tra cứu theo từ khóa (Gia tiên, Thổ Công, Rằm…).
  static List<PrayerSearchGroup> groups() {
    return List<PrayerSearchGroup>.unmodifiable(prayerSearchGroups);
  }

  /// Các phát hiện trùng lặp/dị bản của thư viện hiện có.
  static Future<List<PrayerLibraryIssue>> findIssues() async {
    final articles = await load();
    return findPrayerLibraryIssues(articles);
  }
}
