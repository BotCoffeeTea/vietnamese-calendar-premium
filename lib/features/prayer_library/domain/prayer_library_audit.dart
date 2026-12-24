import 'prayer_article.dart';

/// Loại phát hiện khi rà soát dữ liệu thư viện văn khấn.
enum PrayerLibraryIssueKind {
  duplicateId('Trùng ID'),
  duplicateTitle('Trùng tiêu đề'),
  duplicateContent('Trùng nội dung'),
  variant('Bài dị bản');

  const PrayerLibraryIssueKind(this.label);

  final String label;
}

/// Một phát hiện khi kiểm tra trùng lặp/dị bản của thư viện văn khấn.
///
/// Chỉ báo cáo để người biên tập đối chiếu; không tự tạo nguồn, không tự gộp
/// hay xóa bài.
class PrayerLibraryIssue {
  const PrayerLibraryIssue({
    required this.kind,
    required this.articleIds,
    required this.message,
  });

  final PrayerLibraryIssueKind kind;

  /// ID bài liên quan: bài trùng hoặc bài dị bản (và các bài cùng dịp nếu có).
  final List<String> articleIds;

  final String message;

  bool get isDuplicate => kind != PrayerLibraryIssueKind.variant;
}

/// Chuẩn hóa tiêu đề/nội dung để so trùng: chữ thường, gộp khoảng trắng.
String normalizePrayerText(String value) {
  return value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Tìm bài trùng ID, trùng tiêu đề, trùng nội dung và bài dị bản.
///
/// Tiêu đề bài dị bản được nhận diện qua chữ “dị bản” (không dấu hoặc có dấu)
/// và được đối chiếu với các bài cùng danh mục + dịp để người biên tập so
/// sánh, không tự động gộp.
List<PrayerLibraryIssue> findPrayerLibraryIssues(List<PrayerArticle> articles) {
  final issues = <PrayerLibraryIssue>[];

  final byId = <String, List<PrayerArticle>>{};
  final byTitle = <String, List<PrayerArticle>>{};
  final byContent = <String, List<PrayerArticle>>{};
  for (final article in articles) {
    byId
        .putIfAbsent(article.id.trim().toLowerCase(), () => <PrayerArticle>[])
        .add(article);
    byTitle
        .putIfAbsent(
          normalizePrayerText(article.title),
          () => <PrayerArticle>[],
        )
        .add(article);
    byContent
        .putIfAbsent(
          normalizePrayerText(article.prayerText),
          () => <PrayerArticle>[],
        )
        .add(article);
  }

  byId.forEach((id, group) {
    if (group.length > 1) {
      issues.add(
        PrayerLibraryIssue(
          kind: PrayerLibraryIssueKind.duplicateId,
          articleIds: group
              .map((article) => article.id)
              .toList(growable: false),
          message: 'Trùng ID bài văn khấn: $id',
        ),
      );
    }
  });

  byTitle.forEach((title, group) {
    if (group.length > 1) {
      issues.add(
        PrayerLibraryIssue(
          kind: PrayerLibraryIssueKind.duplicateTitle,
          articleIds: group
              .map((article) => article.id)
              .toList(growable: false),
          message: 'Trùng tiêu đề bài văn khấn: $title',
        ),
      );
    }
  });

  byContent.forEach((content, group) {
    if (group.length > 1) {
      issues.add(
        PrayerLibraryIssue(
          kind: PrayerLibraryIssueKind.duplicateContent,
          articleIds: group
              .map((article) => article.id)
              .toList(growable: false),
          message: 'Trùng nội dung bài văn khấn (${group.length} bài).',
        ),
      );
    }
  });

  for (final article in articles) {
    final title = normalizePrayerText(article.title);
    if (!title.contains('dị bản') && !title.contains('di ban')) {
      continue;
    }
    final category = normalizePrayerText(article.category);
    final occasion = normalizePrayerText(article.occasion);
    final related = articles
        .where(
          (other) =>
              other.id != article.id &&
              normalizePrayerText(other.category) == category &&
              normalizePrayerText(other.occasion) == occasion,
        )
        .map((other) => other.id)
        .toList(growable: false);
    issues.add(
      PrayerLibraryIssue(
        kind: PrayerLibraryIssueKind.variant,
        articleIds: <String>[article.id, ...related],
        message:
            related.isEmpty
                ? 'Bài dị bản theo tiêu đề: ${article.title} '
                    '(chưa tìm thấy bài cùng dịp để đối chiếu).'
                : 'Bài dị bản theo tiêu đề: ${article.title}; '
                    'cùng dịp với: ${related.join(', ')}.',
      ),
    );
  }

  return List<PrayerLibraryIssue>.unmodifiable(issues);
}
