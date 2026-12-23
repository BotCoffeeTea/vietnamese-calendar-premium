import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/almanac.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/can_chi.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_verification.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/xuat_hanh.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('kho xuất hành: đủ bốn hệ thống, nguồn và trạng thái dữ liệu', () async {
    final catalog = await XuatHanhCatalog.load();
    expect(catalog.systems.map((system) => system.id).toList(), <String>[
      'gio_hoang_dao',
      'gio_xuat_hanh',
      'huong_tai_than',
      'huong_hy_than',
    ]);
    for (final system in catalog.systems) {
      expect(system.name, isNotEmpty, reason: system.id);
      expect(system.systemName, isNotEmpty, reason: system.id);
      expect(system.statusLabel, isNotEmpty, reason: system.id);
      expect(system.meaning, isNotEmpty, reason: system.id);
      expect(system.calculationMethod, isNotEmpty, reason: system.id);
      expect(system.cycle, isNotEmpty, reason: system.id);
      expect(system.confidence, isNotEmpty, reason: system.id);
      expect(system.version, isNotEmpty, reason: system.id);
      expect(system.sourceIds, isNotEmpty, reason: system.id);
      for (final sourceId in system.sourceIds) {
        expect(
          catalog.sourceById(sourceId),
          isNotNull,
          reason: '${system.id} dẫn nguồn chưa khai báo: $sourceId',
        );
      }
    }

    final gioXuatHanh = catalog.systemById('gio_xuat_hanh')!;
    expect(gioXuatHanh.isUnverified, isTrue);
    expect(gioXuatHanh.status, 'unverified');
    expect(gioXuatHanh.statusLabel.toLowerCase(), contains('chưa xác minh'));
    expect(gioXuatHanh.systemName.toLowerCase(), contains('lý thuần phong'));
    expect(gioXuatHanh.calculationMethod.toLowerCase(), contains('chưa'));

    final hoangDao = catalog.systemById('gio_hoang_dao')!;
    expect(hoangDao.status, 'implemented');
    expect(hoangDao.meaning.toLowerCase(), contains('12 giờ'));
    expect(hoangDao.cycle.toLowerCase(), contains('12'));

    final taiSystem = catalog.systemById('huong_tai_than')!;
    final hySystem = catalog.systemById('huong_hy_than')!;
    expect(taiSystem.note.toLowerCase(), contains('thay cho giờ'));
    expect(hySystem.note.toLowerCase(), contains('thay cho giờ'));
    expect(taiSystem.calculationMethod.toLowerCase(), contains('thiên can'));
    expect(hySystem.calculationMethod.toLowerCase(), contains('thiên can'));

    expect(catalog.referenceFrame.toLowerCase(), contains('la bàn'));
    expect(catalog.referenceFrame.toLowerCase(), contains('không phải'));
    expect(catalog.referenceFrame.toLowerCase(), contains('thiên can'));
    expect(catalog.licenseStatus, isNotEmpty);
    expect(catalog.variantNotes, isNotEmpty);
    expect(catalog.confidence, 'needs_verification');
    for (final source in catalog.sources) {
      expect(source.id, isNotEmpty);
      expect(source.title.trim(), isNotEmpty, reason: source.id);
      expect(source.kind.trim(), isNotEmpty, reason: source.id);
      expect(source.note.trim(), isNotEmpty, reason: source.id);
      if (source.id == 'wikipedia_nhi_thap_bat_tu') {
        expect(source.url, startsWith('https://vi.wikipedia.org/'));
        expect(
          source.verificationStatus,
          LichPhapVerificationStatus.reference,
        );
      } else {
        expect(
          source.verificationStatus,
          LichPhapVerificationStatus.unverified,
        );
        expect(source.url, isNull, reason: source.id);
      }
    }
  });

  test(
    'sáu trạng thái giờ xuất hành: đủ tên, ý nghĩa, tốt/xấu và nguồn',
    () async {
      final catalog = await XuatHanhCatalog.load();
      expect(catalog.states.map((state) => state.name).toList(), <String>[
        'Đại An',
        'Lưu Niên',
        'Tốc Hỷ',
        'Xích Khẩu',
        'Tiểu Cát',
        'Không Vong',
      ]);
      expect(catalog.states.map((state) => state.id).toSet().length, 6);
      for (final state in catalog.states) {
        expect(state.id, isNotEmpty);
        expect(state.name, isNotEmpty, reason: state.id);
        expect(state.hanViet, isNotEmpty, reason: state.id);
        expect(state.meaning, isNotEmpty, reason: state.id);
        expect(state.notion, anyOf('tot', 'xau'), reason: state.id);
        expect(state.notionLabel, isNotEmpty, reason: state.id);
        expect(state.calculationMethod, isNotEmpty, reason: state.id);
        expect(
          state.calculationMethod.toLowerCase(),
          contains('chưa'),
          reason: state.id,
        );
        expect(
          state.cycle.toLowerCase(),
          contains('6 trạng thái'),
          reason: state.id,
        );
        expect(state.goodFor, isNotEmpty, reason: state.id);
        expect(state.sourceIds, isNotEmpty, reason: state.id);
        for (final sourceId in state.sourceIds) {
          expect(
            catalog.sourceById(sourceId),
            isNotNull,
            reason: '${state.id} dẫn nguồn chưa khai báo: $sourceId',
          );
        }
        expect(state.confidence, 'needs_verification', reason: state.id);
        expect(state.variantNotes, isNotEmpty, reason: state.id);
        expect(state.license, isNotEmpty, reason: state.id);
        expect(state.version, isNotEmpty, reason: state.id);
      }
      expect(catalog.states.where((state) => state.notion == 'tot').length, 3);
      expect(catalog.states.where((state) => state.notion == 'xau').length, 3);
      expect(catalog.states[0].notionLabel.toLowerCase(), contains('tốt'));
      expect(catalog.states[1].notionLabel.toLowerCase(), contains('xấu'));
      expect(catalog.states[1].aliases, contains('Lưu Liên'));
    },
  );

  test(
    'hướng Tài Thần/Hỷ Thần theo thiên can ngày khớp bảng hiện có',
    () async {
      final catalog = await XuatHanhCatalog.load();
      expect(catalog.taiThanDirections.length, 10);
      expect(catalog.hyThanDirections.length, 10);
      expect(catalog.taiThanDirections.map((d) => d.can).toList(), CanChi.cans);
      expect(catalog.hyThanDirections.map((d) => d.can).toList(), CanChi.cans);

      final directionIds = <String>{};
      for (var index = 0; index < CanChi.cans.length; index++) {
        final tai = catalog.taiThanForCan(index);
        final hy = catalog.hyThanForCan(index);
        expect(tai, isNotNull, reason: CanChi.cans[index]);
        expect(hy, isNotNull, reason: CanChi.cans[index]);
        expect(tai!.systemId, 'huong_tai_than');
        expect(hy!.systemId, 'huong_hy_than');
        expect(tai.id, isNot(hy.id));
        expect(directionIds.add(tai.id), isTrue);
        expect(directionIds.add(hy.id), isTrue);
        expect(tai.can, CanChi.cans[index]);
        expect(hy.can, CanChi.cans[index]);
        expect(tai.canIndex, index);
        expect(hy.canIndex, index);
        expect(tai.direction, AlmanacRules.taiThanDirectionForCan(index));
        expect(hy.direction, AlmanacRules.hyThanDirectionForCan(index));
        for (final direction in <XuatHanhDirection>[tai, hy]) {
          expect(direction.direction, isNotEmpty, reason: direction.id);
          expect(direction.meaning, isNotEmpty, reason: direction.id);
          expect(direction.notion, 'tot', reason: direction.id);
          expect(direction.notionLabel, isNotEmpty, reason: direction.id);
          expect(direction.calculationMethod, isNotEmpty, reason: direction.id);
          expect(
            direction.calculationMethod.toLowerCase(),
            contains('thiên can'),
            reason: direction.id,
          );
          expect(direction.cycle, isNotEmpty, reason: direction.id);
          expect(
            direction.cycle.toLowerCase(),
            contains('10'),
            reason: direction.id,
          );
          expect(direction.goodFor, isNotEmpty, reason: direction.id);
          expect(direction.sourceIds, isNotEmpty, reason: direction.id);
          for (final sourceId in direction.sourceIds) {
            expect(
              catalog.sourceById(sourceId),
              isNotNull,
              reason: '${direction.id} dẫn nguồn chưa khai báo: $sourceId',
            );
          }
          expect(direction.confidence, 'needs_verification');
          expect(direction.variantNotes, isNotEmpty, reason: direction.id);
          expect(direction.license, isNotEmpty, reason: direction.id);
          expect(direction.version, isNotEmpty, reason: direction.id);
        }
      }
      expect(directionIds.length, 20);
      expect(catalog.taiThanForCan(0)!.direction, 'Đông Nam');
      expect(catalog.hyThanForCan(0)!.direction, 'Đông Bắc');
    },
  );

  test('lịch vạn niên khớp bảng xuất hành theo can ngày', () async {
    final catalog = await XuatHanhCatalog.load();
    final ngayGiap = SolarDate(year: 2024, month: 2, day: 10);
    final almanac = VietnamCalendarEngine.almanacFor(ngayGiap);
    expect(almanac.dayCanChi.name, 'Giáp Thìn');
    expect(almanac.auspiciousHours.length, 6);
    expect(almanac.taiThan.direction, 'Đông Nam');
    expect(almanac.hyThan.direction, 'Đông Bắc');
    expect(
      catalog.taiThanForCan(almanac.dayCanChi.canIndex)!.direction,
      almanac.taiThan.direction,
    );
    expect(
      catalog.hyThanForCan(almanac.dayCanChi.canIndex)!.direction,
      almanac.hyThan.direction,
    );

    for (var offset = 0; offset < 10; offset++) {
      final date = SolarDate.fromDateTime(
        DateTime(2024, 1, 1).add(Duration(days: offset)),
      );
      final day = VietnamCalendarEngine.almanacFor(date);
      final canIndex = day.dayCanChi.canIndex;
      expect(
        day.taiThan.direction,
        catalog.taiThanForCan(canIndex)!.direction,
        reason: '$date',
      );
      expect(
        day.hyThan.direction,
        catalog.hyThanForCan(canIndex)!.direction,
        reason: '$date',
      );
      expect(
        day.hyThan.direction,
        AlmanacRules.hyThanDirectionForCan(canIndex),
      );
      expect(
        day.taiThan.direction,
        AlmanacRules.taiThanDirectionForCan(canIndex),
      );
    }
  });

  test(
    'mục đích tra cứu xuất hành: đủ 7 mục đích, ghi chú và bảng liên quan',
    () async {
      final catalog = await XuatHanhCatalog.load();
      expect(
        catalog.purposes.map((purpose) => purpose.label).toList(),
        <String>[
          'Cầu tài',
          'Cầu hỷ',
          'Công việc',
          'Gặp đối tác',
          'Đi xa',
          'Khai trương',
          'Nhập trạch',
        ],
      );
      expect(catalog.purposes.map((purpose) => purpose.id).toSet().length, 7);
      final systemIds = catalog.systems.map((system) => system.id).toSet();
      for (final purpose in catalog.purposes) {
        expect(purpose.note, isNotEmpty, reason: purpose.id);
        expect(purpose.tableIds, isNotEmpty, reason: purpose.id);
        for (final tableId in purpose.tableIds) {
          expect(
            systemIds,
            contains(tableId),
            reason: '${purpose.id} dẫn bảng chưa khai báo: $tableId',
          );
        }
        for (final direction in purpose.focusDirections) {
          expect(<String>['tai_than', 'hy_than'], contains(direction));
        }
      }
      final cauTai = catalog.purposeById('cau_tai')!;
      expect(cauTai.focusDirections, contains('tai_than'));
      expect(cauTai.note.toLowerCase(), contains('tham khảo'));
      final cauHy = catalog.purposeById('cau_hy')!;
      expect(cauHy.focusDirections, contains('hy_than'));
      final diXa = catalog.purposeById('di_xa')!;
      expect(diXa.focusDirections, isEmpty);
      expect(diXa.note.toLowerCase(), contains('an toàn giao thông'));
    },
  );
}
