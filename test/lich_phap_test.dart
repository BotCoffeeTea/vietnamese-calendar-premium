import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_catalog.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_engine.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_verification.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'kho lịch pháp: đủ 12 Trực, 28 Tú, sao và thần ngày có đủ trường',
    () async {
      final catalog = await LichPhapCatalog.load();
      expect(catalog.truc.length, 12);
      expect(catalog.nhiThapBatTu.length, 28);
      expect(catalog.thanNgay.length, 12);
      expect(catalog.catStars.length, 22);
      expect(catalog.hungStars.length, 20);
      expect(catalog.sources, isNotEmpty);

      final ids = <String>{};
      final allEntries = <LichPhapEntry>[
        ...catalog.truc,
        ...catalog.nhiThapBatTu,
        ...catalog.catStars,
        ...catalog.hungStars,
        ...catalog.thanNgay,
      ];
      for (final entry in allEntries) {
        expect(entry.id, isNotEmpty);
        expect(ids.add(entry.id), isTrue, reason: 'ID trùng: ${entry.id}');
        expect(entry.name, isNotEmpty, reason: entry.id);
        expect(entry.hanViet, isNotEmpty, reason: entry.id);
        expect(entry.meaning, isNotEmpty, reason: entry.id);
        expect(entry.classification, isNotEmpty, reason: entry.id);
        expect(entry.sourceIds, isNotEmpty, reason: entry.id);
        for (final sourceId in entry.sourceIds) {
          expect(
            catalog.sourceById(sourceId),
            isNotNull,
            reason: '${entry.id} dẫn nguồn chưa khai báo: $sourceId',
          );
        }
        expect(entry.confidence, isNotEmpty, reason: entry.id);
        expect(
          entry.calculationMethod.trim(),
          isNotEmpty,
          reason: '${entry.id} thiếu phương pháp tính',
        );
        expect(entry.verificationLabel.trim(), isNotEmpty, reason: entry.id);
        expect(entry.license, isNotEmpty, reason: entry.id);
        expect(entry.version, isNotEmpty, reason: entry.id);
        if (entry.hasImplementedFormula) {
          expect(
            LichPhapEngine.knownFormulas,
            contains(entry.formula),
            reason: entry.id,
          );
          expect(
            catalog.methodFor(entry.formula),
            isNotEmpty,
            reason: entry.id,
          );
        } else {
          expect(entry.formula, isNull, reason: entry.id);
        }
      }

      for (final source in catalog.sources) {
        expect(source.id, isNotEmpty);
        expect(source.title.trim(), isNotEmpty, reason: source.id);
        expect(source.kind.trim(), isNotEmpty, reason: source.id);
        expect(source.note.trim(), isNotEmpty, reason: source.id);
        if (source.url != null) {
          expect(source.url, startsWith('https://'), reason: source.id);
        }
      }
      expect(
        catalog.sources.any((source) => source.url != null),
        isTrue,
      );
      expect(
          catalog.truc.every((entry) => entry.hasImplementedFormula), isTrue);
      expect(catalog.truc.first.formula, 'truc_by_tiet_khi');
      expect(
        LichPhapEngine.knownFormulas,
        contains('truc_by_tiet_khi'),
      );

      expect(catalog.truc.map((entry) => entry.name).toList(), <String>[
        'Kiến',
        'Trừ',
        'Mãn',
        'Bình',
        'Định',
        'Chấp',
        'Phá',
        'Nguy',
        'Thành',
        'Thu',
        'Khai',
        'Bế',
      ]);
      expect(catalog.truc.first.hanViet, '建');
      expect(catalog.truc.last.hanViet, '閉');
      expect(catalog.trucCalculationMethod, contains('tiết khí'));
      expect(catalog.trucVariantNotes, contains('tháng âm lịch'));
    },
  );

  test(
    'Nhị Thập Bát Tú: thứ tự, Hán tự, phương vị và ngũ hành đầy đủ',
    () async {
      final catalog = await LichPhapCatalog.load();
      final tu = catalog.nhiThapBatTu;
      for (var index = 0; index < tu.length; index++) {
        expect(tu[index].order, index + 1, reason: tu[index].id);
        expect(tu[index].direction, isNotNull, reason: tu[index].id);
        expect(tu[index].element, isNotNull, reason: tu[index].id);
        expect(tu[index].hasImplementedFormula, isFalse);
      }
      expect(tu.every((entry) => entry.hasImplementedFormula), isFalse);
      expect(
        tu.every(
          (entry) => entry.sourceIds.contains('wikipedia_nhi_thap_bat_tu'),
        ),
        isTrue,
      );
      expect(
        tu.every((entry) => entry.confidence == 'needs_verification'),
        isTrue,
      );
      expect(
        tu.every((entry) => entry.meaning.contains('Wikipedia tiếng Việt')),
        isTrue,
      );
      expect(
        tu.every((entry) => entry.calculationMethod.trim().isNotEmpty),
        isTrue,
      );
      expect(tu.first.name, 'Giác Mộc Giao');
      expect(tu.first.hanViet, '角木蛟');
      expect(tu.first.direction, 'Đông');
      expect(tu.first.element, 'Mộc');
      expect(tu[11].hanViet, '危月燕');
      expect(tu[11].direction, 'Bắc');
      expect(tu[11].element, 'Nguyệt');
      expect(tu.last.name, 'Chẩn Thủy Dẫn');
      expect(tu.last.hanViet, '軫水蚓');
      expect(tu.last.direction, 'Nam');
      expect(tu.last.element, 'Thủy');
      expect(tu.where((entry) => entry.direction == 'Đông').length, 7);
      expect(tu.where((entry) => entry.direction == 'Bắc').length, 7);
      expect(tu.where((entry) => entry.direction == 'Tây').length, 7);
      expect(tu.where((entry) => entry.direction == 'Nam').length, 7);
      expect(catalog.tuAnchorStatus, 'unverified');
      expect(catalog.tuCalculationMethod, contains('28'));
    },
  );

  test(
    'Trực theo tiết khí: tháng lệnh đổi theo tiết khí, không theo mùng Một',
    () {
      int branchOf(int year, int month, int day) =>
          VietnamCalendarEngine.monthBranchByTietKhi(
            SolarDate(year: year, month: month, day: day),
          );

      // Giữa mỗi tháng lệnh (tránh ngày sát tiết khí vì thuật toán thiên văn
      // gần đúng trong Calendar Engine có thể lệch ngày sát nửa đêm).
      expect(branchOf(2024, 1, 1), 0); // tháng Tý (Đại Tuyết)
      expect(branchOf(2024, 1, 15), 1); // tháng Sửu (Tiểu Hàn)
      expect(branchOf(2024, 2, 10), 2); // tháng Dần (Lập Xuân)
      expect(branchOf(2024, 3, 10), 3); // tháng Mão (Kinh Trập)
      expect(branchOf(2024, 4, 10), 4); // tháng Thìn (Thanh Minh)
      expect(branchOf(2024, 5, 10), 5); // tháng Tỵ (Lập Hạ)
      expect(branchOf(2024, 6, 10), 6); // tháng Ngọ (Mang Chủng)
      expect(branchOf(2024, 7, 10), 7); // tháng Mùi (Tiểu Thử)
      expect(branchOf(2024, 8, 10), 8); // tháng Thân (Lập Thu)
      expect(branchOf(2024, 9, 10), 9); // tháng Dậu (Bạch Lộ)
      expect(branchOf(2024, 10, 10), 10); // tháng Tuất (Hàn Lộ)
      expect(branchOf(2024, 11, 10), 11); // tháng Hợi (Lập Đông)
      expect(branchOf(2024, 12, 10), 0); // tháng Tý (Đại Tuyết)

      final almanac = VietnamCalendarEngine.almanacFor(
        SolarDate(year: 2024, month: 2, day: 10),
      );
      expect(almanac.monthBranchByTietKhi, 'Dần');
      expect(almanac.truc.name, 'Mãn');
      expect(almanac.trucByLunarMonth, 'Mãn');
      expect(almanac.trucDiffersFromLunarMonth, isFalse);

      // 2024-02-04 là ngày Lập Xuân, còn tháng âm lịch mới là tháng Chạp:
      // hai cách tính lệch nhau một Trực và ứng dụng ghi rõ khác biệt.
      final lapXuan = VietnamCalendarEngine.almanacFor(
        SolarDate(year: 2024, month: 2, day: 4),
      );
      expect(lapXuan.monthBranchByTietKhi, 'Dần');
      expect(lapXuan.lunarDate.month, 12);
      expect(lapXuan.truc.name, 'Thành');
      expect(lapXuan.trucByLunarMonth, 'Thu');
      expect(lapXuan.trucDiffersFromLunarMonth, isTrue);
    },
  );

  test(
    'Trực trong lịch vạn niên khớp với kho dữ liệu Trực theo tiết khí',
    () async {
      final catalog = await LichPhapCatalog.load();
      var start = SolarDate(year: 2024, month: 1, day: 1);
      for (var offset = 0; offset < 400; offset++) {
        final date = SolarDate.fromDateTime(
          DateTime(2024, 1, 1).add(Duration(days: offset)),
        );
        final almanac = VietnamCalendarEngine.almanacFor(date);
        final index = VietnamCalendarEngine.trucIndexByTietKhi(date);
        final entry = catalog.trucAt(index)!;
        expect(almanac.truc.name, entry.name, reason: '$date');
        expect(almanac.truc.goodFor, entry.goodFor, reason: '$date');
        expect(almanac.truc.avoid, entry.avoid, reason: '$date');
        expect(
          almanac.truc.isGood,
          const <int>{0, 2, 3, 4, 8, 10}.contains(index),
          reason: '$date',
        );
      }
      start = SolarDate(year: 2024, month: 1, day: 1);
      expect(start.year, 2024);
    },
  );

  test('12 thần ngày hoàng đạo/hắc đạo theo tháng lệnh tiết khí', () async {
    final catalog = await LichPhapCatalog.load();
    // Tháng Dần (2): ngày Tý khởi Thanh Long.
    expect(LichPhapEngine.dayOfficerIndex(monthBranch: 2, dayChi: 0), 0);
    expect(LichPhapEngine.dayOfficerIndex(monthBranch: 2, dayChi: 4), 4);
    // Tháng Tý (0): ngày Thân khởi Thanh Long.
    expect(LichPhapEngine.dayOfficerIndex(monthBranch: 0, dayChi: 8), 0);
    // Tháng Sửu (1): ngày Tuất khởi Thanh Long.
    expect(LichPhapEngine.dayOfficerIndex(monthBranch: 1, dayChi: 10), 0);
    const hoangDao = <String>{
      'Thanh Long',
      'Minh Đường',
      'Kim Quỹ',
      'Thiên Đức',
      'Ngọc Đường',
      'Tư Mệnh',
    };
    for (var index = 0; index < 12; index++) {
      final entry = catalog.thanNgayAt(index)!;
      expect(entry.order, index);
      expect(
        hoangDao.contains(entry.name),
        LichPhapEngine.isHoangDaoIndex(index),
      );
    }

    final first = LichPhapDayInfo.compute(
      solar: SolarDate(year: 2024, month: 2, day: 10),
      catalog: catalog,
    );
    expect(first.thanNgay!.name, 'Kim Quỹ');
    expect(first.isHoangDao, isTrue);

    final second = LichPhapDayInfo.compute(
      solar: SolarDate(year: 2024, month: 2, day: 12),
      catalog: catalog,
    );
    expect(second.thanNgay!.name, 'Bạch Hổ');
    expect(second.isHoangDao, isFalse);
  });

  test(
    'sao tốt/xấu đã xác minh công thức: Nguyệt Phá, Tuế Phá, Tam Sát, Thiên Mã',
    () async {
      final catalog = await LichPhapCatalog.load();

      // 2024-02-11 là ngày Tỵ, tháng Dần, năm Thìn: Tam Sát của năm Thìn
      // (Thân–Tý–Thìn) là Tỵ–Ngọ–Mùi.
      final tamSat = LichPhapDayInfo.compute(
        solar: SolarDate(year: 2024, month: 2, day: 11),
        catalog: catalog,
      );
      expect(
        tamSat.hungHits.map((entry) => entry.id),
        contains('hung_tam_sat'),
      );
      expect(tamSat.catHits, isEmpty);

      // 2024-02-16 là ngày Tuất, xung chi năm Thìn → Tuế Phá.
      final tuePha = LichPhapDayInfo.compute(
        solar: SolarDate(year: 2024, month: 2, day: 16),
        catalog: catalog,
      );
      expect(
        tuePha.hungHits.map((entry) => entry.id),
        contains('hung_tue_pha'),
      );

      // 2024-02-14 là ngày Thân, xung chi tháng Dần → Nguyệt Phá; đồng thời là
      // ngày Thiên Mã theo nhóm tam hợp của tháng Dần → có cả cát tinh và hung
      // tinh trong ngày.
      final conflict = LichPhapDayInfo.compute(
        solar: SolarDate(year: 2024, month: 2, day: 14),
        catalog: catalog,
      );
      expect(
        conflict.hungHits.map((entry) => entry.id),
        contains('hung_nguyet_pha'),
      );
      expect(
        conflict.catHits.map((entry) => entry.id),
        contains('cat_thien_ma'),
      );

      final purpose = conflict.purposes.firstWhere(
        (evaluation) => evaluation.purpose.id == 'xuat_hanh',
      );
      expect(purpose.verdict, 'xung_dot');
      expect(
        purpose.factors.map((factor) => factor.kind).toSet(),
        <LichPhapFactorKind>{
          LichPhapFactorKind.positive,
          LichPhapFactorKind.negative,
        },
      );
      expect(
        purpose.factors.any((factor) => factor.layer == 'Cát tinh'),
        isTrue,
      );
      expect(
        purpose.factors.any((factor) => factor.layer == 'Hung tinh'),
        isTrue,
      );
      expect(purpose.priorityRule, contains('Không cộng điểm'));
      for (final factor in purpose.factors) {
        expect(factor.sourceIds, isNotEmpty);
        expect(factor.ruleSummary, isNotEmpty);
      }

      // Ngày hoàng đạo, Trực Mãn: không có yếu tố kỵ cho cưới hỏi.
      final goodDay = LichPhapDayInfo.compute(
        solar: SolarDate(year: 2024, month: 2, day: 10),
        catalog: catalog,
      );
      expect(goodDay.catHits, isEmpty);
      expect(goodDay.hungHits, isEmpty);
      final marriage = goodDay.purposes.firstWhere(
        (evaluation) => evaluation.purpose.id == 'cuoi_hoi',
      );
      expect(marriage.verdict, 'thuan_loi');
      expect(marriage.factors, isNotEmpty);
    },
  );

  test(
    'đánh giá theo mục đích: đủ 9 mục đích, không có điểm tổng hợp',
    () async {
      final catalog = await LichPhapCatalog.load();
      final day = LichPhapDayInfo.compute(
        solar: SolarDate(year: 2024, month: 2, day: 14),
        catalog: catalog,
      );
      expect(
        day.purposes.map((evaluation) => evaluation.purpose.id).toList(),
        <String>[
          'cuoi_hoi',
          'khai_truong',
          'dong_tho',
          'nhap_trach',
          'xuat_hanh',
          'an_tang',
          'cau_an',
          'ky_ket',
          'giao_dich',
        ],
      );
      for (final evaluation in day.purposes) {
        expect(<String>[
          'thuan_loi',
          'co_yeu_to_ky',
          'xung_dot',
          'khong_co_yeu_to',
        ], contains(evaluation.verdict));
        expect(evaluation.verdictLabel, isNotEmpty);
        expect(
          evaluation.priorityRule.toLowerCase(),
          contains('không cộng điểm'),
        );
      }
      // Tú chưa được tính vì chưa xác minh mốc chu kỳ 28 ngày.
      expect(day.tuComputed, isFalse);
      expect(catalog.catStars.where((e) => e.hasImplementedFormula).length, 1);
      expect(catalog.hungStars.where((e) => e.hasImplementedFormula).length, 3);
    },
  );

  test(
    'nguồn, phương pháp tính và trạng thái kiểm chứng của kho lịch pháp',
    () async {
      final catalog = await LichPhapCatalog.load();
      expect(
        LichPhapVerificationStatus.fromConfidence('verified'),
        LichPhapVerificationStatus.verified,
      );
      expect(
        LichPhapVerificationStatus.fromConfidence('reference'),
        LichPhapVerificationStatus.reference,
      );
      expect(
        LichPhapVerificationStatus.fromConfidence('needs_verification'),
        LichPhapVerificationStatus.unverified,
      );
      expect(
        LichPhapVerificationStatus.fromConfidence(null),
        LichPhapVerificationStatus.unverified,
      );

      final wikipedia = catalog.sourceById('wikipedia_nhi_thap_bat_tu')!;
      expect(wikipedia.url, startsWith('https://vi.wikipedia.org/'));
      expect(wikipedia.author, isNotNull);
      expect(
          wikipedia.verificationStatus, LichPhapVerificationStatus.reference);
      for (final source in catalog.sources) {
        expect(source.title.trim(), isNotEmpty, reason: source.id);
        expect(source.note.trim(), isNotEmpty, reason: source.id);
        if (source.id == 'wikipedia_nhi_thap_bat_tu') continue;
        expect(
            source.verificationStatus, LichPhapVerificationStatus.unverified);
        expect(source.url, isNull, reason: source.id);
        expect(source.author, isNull, reason: source.id);
        expect(source.year, isNull, reason: source.id);
        expect(source.page, isNull, reason: source.id);
      }

      final allEntries = <LichPhapEntry>[
        ...catalog.truc,
        ...catalog.nhiThapBatTu,
        ...catalog.catStars,
        ...catalog.hungStars,
        ...catalog.thanNgay,
      ];
      for (final entry in allEntries) {
        expect(
          entry.calculationMethod.trim(),
          isNotEmpty,
          reason: entry.id,
        );
        expect(
          entry.verificationStatus,
          LichPhapVerificationStatus.unverified,
          reason: entry.id,
        );
        expect(entry.verificationLabel, 'Chưa xác minh', reason: entry.id);
        expect(entry.license.trim(), isNotEmpty, reason: entry.id);
      }

      final starsWithoutFormula = <LichPhapEntry>[
        ...catalog.catStars.where((entry) => entry.formula == null),
        ...catalog.hungStars.where((entry) => entry.formula == null),
      ];
      expect(starsWithoutFormula, isNotEmpty);
      for (final entry in starsWithoutFormula) {
        expect(entry.calculationMethod, contains('Chưa có công thức'));
      }
      for (final entry in catalog.catStars) {
        expect(entry.sourceIds, contains('lich_phap_vn'), reason: entry.id);
      }
      for (final entry in catalog.hungStars) {
        expect(entry.sourceIds, contains('lich_phap_vn'), reason: entry.id);
      }
    },
  );
}
