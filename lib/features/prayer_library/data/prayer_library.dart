import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/prayer_article.dart';

class PrayerLibrary {
  PrayerLibrary._();

  static List<PrayerArticle>? _cache;

  static Future<List<PrayerArticle>> load() async {
    final cached = _cache;
    if (cached != null) return cached;

    final raw = await rootBundle.loadString('assets/data/prayers.json');
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Định dạng thư viện văn khấn không hợp lệ.');
    }
    final items = decoded['articles'];
    if (items is! List<Object?>) {
      throw const FormatException('Thiếu danh sách articles.');
    }
    final articles = items
        .whereType<Map<Object?, Object?>>()
        .map(
          (item) => PrayerArticle.fromJson(
            item.map(
              (key, value) => MapEntry(key.toString(), value),
            ),
          ),
        )
        .toList(growable: false);
    _cache = articles;
    return articles;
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
}
