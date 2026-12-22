import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_library.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_article.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'thư viện có đủ 100 bài hợp lệ, ID duy nhất và metadata đầy đủ',
    () async {
      final articles = await PrayerLibrary.load();
      expect(articles.length, 100);
      expect(articles.map((article) => article.id).toSet().length, 100);
      for (final article in articles) {
        expect(article.title.trim(), isNotEmpty, reason: article.id);
        expect(article.category.trim(), isNotEmpty, reason: article.id);
        expect(article.occasion.trim(), isNotEmpty, reason: article.id);
        expect(article.tradition.trim(), isNotEmpty, reason: article.id);
        expect(article.intro.trim(), isNotEmpty, reason: article.id);
        expect(article.offeringGuide.trim(), isNotEmpty, reason: article.id);
        expect(article.prayerText.trim(), isNotEmpty, reason: article.id);
        expect(article.explanation.trim(), isNotEmpty, reason: article.id);
        expect(article.version.trim(), isNotEmpty, reason: article.id);
        expect(article.content, article.prayerText);
        expect(article.region, article.tradition);
        expect(article.isPersonal, isFalse);
        expect(article.basedOnId, isNull);
        expect(
          article.editorialStatus,
          PrayerEditorialStatus.needsVerification,
          reason: article.id,
        );
        expect(
          article.licenseStatus,
          PrayerLicenseStatus.unverified,
          reason: article.id,
        );
        expect(
          article.sourceReferences.length,
          greaterThanOrEqualTo(2),
          reason: article.id,
        );
        expect(
          article.sourceReferences.any(
            (reference) =>
                reference.url ==
                'https://lichngaytot.com/van-khan-co-truyen.html',
          ),
          isTrue,
          reason: article.id,
        );
        for (final reference in article.sourceReferences) {
          expect(reference.title.trim(), isNotEmpty, reason: article.id);
          expect(reference.note.trim(), isNotEmpty, reason: article.id);
        }
        expect(article.source.trim(), isNotEmpty, reason: article.id);
        expect(article.license.trim(), isNotEmpty, reason: article.id);
      }
    },
  );

  test('tìm kiếm và danh mục hoạt động trên thư viện 100 bài', () async {
    final results = await PrayerLibrary.search('gia tiên');
    expect(results, isNotEmpty);
    final sourceResults = await PrayerLibrary.search('lichngaytot');
    expect(sourceResults.length, 100);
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

  test(
    'nhóm tra cứu có đủ 20 nhóm và khớp theo tiêu đề, danh mục, dịp',
    () async {
      final groups = PrayerLibrary.groups();
      expect(groups.length, 20);
      expect(groups.map((group) => group.id).toList(), <String>[
        'gia_tien',
        'tho_cong',
        'mung_mot',
        'ram',
        'giao_thua',
        'tet',
        'tao_quan',
        'ram_thang_gieng',
        'thanh_minh',
        'doan_ngo',
        'ram_thang_bay',
        'trung_thu',
        'gio',
        'nhap_trach',
        'dong_tho',
        'khai_truong',
        'cuoi_hoi',
        'cau_an',
        'chua',
        'dinh_den_mieu_phu',
      ]);
      final articles = await PrayerLibrary.load();
      final byGroup = <String, List<PrayerArticle>>{
        for (final group in groups)
          group.id: articles.where(group.matches).toList(growable: false),
      };
      expect(byGroup['gia_tien'], isNotEmpty);
      expect(byGroup['tho_cong'], isNotEmpty);
      expect(byGroup['mung_mot'], isNotEmpty);
      expect(byGroup['ram'], isNotEmpty);
      expect(byGroup['giao_thua'], isNotEmpty);
      expect(byGroup['tet'], isNotEmpty);
      expect(byGroup['tao_quan'], isNotEmpty);
      expect(byGroup['ram_thang_gieng'], isNotEmpty);
      expect(byGroup['ram_thang_bay'], isNotEmpty);
      expect(byGroup['trung_thu'], isNotEmpty);
      expect(byGroup['gio'], isNotEmpty);
      expect(byGroup['nhap_trach'], isNotEmpty);
      expect(byGroup['dong_tho'], isNotEmpty);
      expect(byGroup['khai_truong'], isNotEmpty);
      expect(byGroup['cuoi_hoi'], isNotEmpty);
      expect(byGroup['cau_an'], isNotEmpty);
      expect(byGroup['chua'], isNotEmpty);
      expect(byGroup['dinh_den_mieu_phu'], isNotEmpty);
      // Thư viện 100 bài hiện chưa có bài riêng cho Thanh Minh và Đoan Ngọ.
      expect(byGroup['thanh_minh'], isEmpty);
      expect(byGroup['doan_ngo'], isEmpty);

      final groupById = <String, PrayerSearchGroup>{
        for (final group in groups) group.id: group,
      };
      final ramThangGieng = articles.firstWhere(
        (article) => article.title.contains('Rằm tháng Giêng'),
      );
      expect(groupById['ram_thang_gieng']!.matches(ramThangGieng), isTrue);
      expect(groupById['ram']!.matches(ramThangGieng), isTrue);

      final giaTienThuong = articles.firstWhere(
        (article) => article.id == 'gia-tien-ngay-thuong',
      );
      expect(giaTienThuong.prayerText.contains('Thổ Công'), isTrue);
      expect(groupById['tho_cong']!.matches(giaTienThuong), isFalse);
      expect(groupById['gia_tien']!.matches(giaTienThuong), isTrue);
    },
  );
}
