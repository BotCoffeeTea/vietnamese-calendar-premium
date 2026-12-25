import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_library.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_article.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_library_audit.dart';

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
          article.sourceStatus,
          PrayerSourceStatus.unverified,
          reason: article.id,
        );
        expect(article.sourceStatus.label, 'Chưa xác minh', reason: article.id);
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
        expect(
          article.sourceReferences.any(
            (reference) =>
                reference.url != null && reference.url!.trim().isNotEmpty,
          ),
          isTrue,
          reason: article.id,
        );
        for (final reference in article.sourceReferences) {
          expect(reference.title.trim(), isNotEmpty, reason: article.id);
          expect(reference.note.trim(), isNotEmpty, reason: article.id);
          if (reference.url != null) {
            expect(reference.url!.trim(), isNotEmpty, reason: article.id);
            expect(reference.url, startsWith('https://'), reason: article.id);
          }
        }
        expect(article.source.trim(), isNotEmpty, reason: article.id);
        expect(article.license.trim(), isNotEmpty, reason: article.id);
      }
    },
  );

  test(
    'nguồn tham khảo lưu tác giả/năm/trang hoặc URL và không tự nâng trạng thái',
    () {
      const reference = PrayerSourceReference(
        title: 'Văn khấn cổ truyền Việt Nam',
        note: 'Chưa đối chiếu bản in.',
        author: 'Nguyễn Văn A',
        year: '2000',
        page: '12',
        url: 'https://example.com/van-khan',
      );
      final restored = PrayerSourceReference.fromJson(reference.toJson());
      expect(restored.title, reference.title);
      expect(restored.note, reference.note);
      expect(restored.author, 'Nguyễn Văn A');
      expect(restored.year, '2000');
      expect(restored.page, '12');
      expect(restored.url, 'https://example.com/van-khan');

      const noteOnly = PrayerSourceReference(
        title: 'Ghi chú nguồn cũ',
        note: 'Chưa đối chiếu ấn phẩm in.',
      );
      final restoredNote = PrayerSourceReference.fromJson(noteOnly.toJson());
      expect(restoredNote.author, isNull);
      expect(restoredNote.year, isNull);
      expect(restoredNote.page, isNull);
      expect(restoredNote.url, isNull);

      expect(
        PrayerEditorialStatus.fromName('verified'),
        PrayerEditorialStatus.verified,
      );
      expect(
        PrayerEditorialStatus.fromName('reference'),
        PrayerEditorialStatus.reference,
      );
      expect(
        PrayerEditorialStatus.fromName('needsVerification'),
        PrayerEditorialStatus.needsVerification,
      );
      expect(PrayerEditorialStatus.verified.label, 'Đã xác minh');
      expect(PrayerEditorialStatus.reference.label, 'Tham khảo');
      expect(PrayerEditorialStatus.needsVerification.label, 'Chưa xác minh');
    },
  );

  test('phát hiện trùng lặp và dị bản của 100 bài', () async {
    final articles = await PrayerLibrary.load();
    final issues = findPrayerLibraryIssues(articles);
    final variants = issues
        .where((issue) => issue.kind == PrayerLibraryIssueKind.variant)
        .toList(growable: false);
    expect(variants.map((issue) => issue.articleIds.first).toSet(), <String>{
      'gia-tien-dip-gio-dong',
      'gia-tien-dip-tet-dong',
      'mung-mot-dong',
    });
    expect(variants.length, 3);
    expect(
      issues.where((issue) => issue.kind == PrayerLibraryIssueKind.duplicateId),
      isEmpty,
    );
    expect(
      issues.where(
        (issue) => issue.kind == PrayerLibraryIssueKind.duplicateTitle,
      ),
      isEmpty,
    );
    expect(
      issues.where(
        (issue) => issue.kind == PrayerLibraryIssueKind.duplicateContent,
      ),
      isEmpty,
    );
    for (final variant in variants) {
      expect(variant.isDuplicate, isFalse);
      expect(
        variant.articleIds.length,
        greaterThan(1),
        reason: variant.message,
      );
    }
    expect(
      articles
          .map((article) => normalizePrayerText(article.title))
          .toSet()
          .length,
      100,
    );
    expect(
      articles.map((article) => article.id.toLowerCase()).toSet().length,
      100,
    );
  });

  test(
    'audit báo trùng ID, tiêu đề, nội dung và dị bản bằng dữ liệu dựng sẵn',
    () {
      PrayerArticle article({
        required String id,
        required String title,
        required String content,
        String category = 'Mùng 1',
        String occasion = 'Mùng 1',
      }) {
        return PrayerArticle(
          id: id,
          title: title,
          category: category,
          occasion: occasion,
          tradition: 'Việt Nam',
          intro: 'Giới thiệu tham khảo.',
          offeringGuide: 'Lễ vật tùy tâm.',
          prayerText: content,
          explanation: 'Nội dung tham khảo, không bắt buộc.',
          sourceReferences: const <PrayerSourceReference>[
            PrayerSourceReference(
              title: 'Ghi chú kiểm thử',
              note: 'Chưa đối chiếu bản in.',
            ),
          ],
          editorialStatus: PrayerEditorialStatus.needsVerification,
          licenseStatus: PrayerLicenseStatus.unverified,
          version: '1.0',
        );
      }

      final duplicates = findPrayerLibraryIssues(<PrayerArticle>[
        article(
          id: 'trung',
          title: 'Văn khấn trùng',
          content: 'Nội dung trùng.',
        ),
        article(
          id: 'trung',
          title: 'Văn khấn trùng',
          content: 'Nội dung trùng.',
        ),
      ]);
      expect(
        duplicates.map((issue) => issue.kind).toSet(),
        <PrayerLibraryIssueKind>{
          PrayerLibraryIssueKind.duplicateId,
          PrayerLibraryIssueKind.duplicateTitle,
          PrayerLibraryIssueKind.duplicateContent,
        },
      );

      final variantIssues = findPrayerLibraryIssues(<PrayerArticle>[
        article(id: 'goc', title: 'Văn khấn mùng Một', content: 'Bản gốc.'),
        article(
          id: 'di-ban',
          title: 'Văn khấn mùng Một (dị bản)',
          content: 'Bản dị bản.',
        ),
      ]);
      final variant = variantIssues.singleWhere(
        (issue) => issue.kind == PrayerLibraryIssueKind.variant,
      );
      expect(variant.articleIds, <String>['di-ban', 'goc']);
      expect(variant.message, contains('Văn khấn mùng Một'));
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
