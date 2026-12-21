import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('thư viện có đủ 100 bài hợp lệ, ID duy nhất và metadata đầy đủ', () async {
    final articles = await PrayerLibrary.load();
    expect(articles.length, 100);
    expect(articles.map((article) => article.id).toSet().length, 100);
    for (final article in articles) {
      expect(article.title.trim(), isNotEmpty, reason: article.id);
      expect(article.category.trim(), isNotEmpty, reason: article.id);
      expect(article.content.trim(), isNotEmpty, reason: article.id);
      expect(article.source.trim(), isNotEmpty, reason: article.id);
      expect(article.license.trim(), isNotEmpty, reason: article.id);
      expect(article.version.trim(), isNotEmpty, reason: article.id);
    }
  });

  test('tìm kiếm và danh mục hoạt động trên thư viện 100 bài', () async {
    final results = await PrayerLibrary.search('gia tiên');
    expect(results, isNotEmpty);
    final categories = await PrayerLibrary.categories();
    expect(
      categories,
      containsAll(<String>[
        'Gia tiên',
        'Ngày giỗ',
        'Mùng 1',
        'Rằm',
        'Tết',
        'Giao thừa',
        'Thần Tài',
        'Thổ Công',
        'Táo Quân',
        'Vu Lan',
        'Nhập trạch',
        'Động thổ',
        'Khai trương',
        'Cưới hỏi',
        'Tang lễ',
        'Nghi lễ khác',
      ]),
    );
  });
}
