import 'package:flutter/foundation.dart';

@immutable
class PrayerArticle {
  const PrayerArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.region,
    required this.occasion,
    required this.content,
    required this.source,
    required this.license,
    required this.version,
  });

  final String id;
  final String title;
  final String category;
  final String region;
  final String occasion;
  final String content;
  final String source;
  final String license;
  final String version;

  String get searchText =>
      '$title $category $region $occasion $content'.toLowerCase();

  factory PrayerArticle.fromJson(Map<String, Object?> json) {
    return PrayerArticle(
      id: (json['id'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      category: (json['category'] ?? '') as String,
      region: (json['region'] ?? '') as String,
      occasion: (json['occasion'] ?? '') as String,
      content: (json['content'] ?? '') as String,
      source: (json['source'] ?? '') as String,
      license: (json['license'] ?? '') as String,
      version: (json['version'] ?? '1.0') as String,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'category': category,
      'region': region,
      'occasion': occasion,
      'content': content,
      'source': source,
      'license': license,
      'version': version,
    };
  }
}
