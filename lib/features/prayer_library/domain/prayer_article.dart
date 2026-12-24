import 'package:flutter/foundation.dart';

/// Một nguồn tham khảo của bài văn khấn.
///
/// `note` ghi rõ nguồn đó đã được đối chiếu hay chưa; không tự nhận là nguồn
/// gốc nếu chưa xác minh.
@immutable
class PrayerSourceReference {
  const PrayerSourceReference({
    required this.title,
    required this.note,
    this.author,
    this.year,
    this.page,
    this.url,
  });

  final String title;
  final String note;

  /// Tác giả của sách/nguồn nếu đã xác minh được; không tự điền.
  final String? author;

  /// Năm xuất bản của sách/nguồn nếu đã xác minh được; không tự điền.
  final String? year;

  /// Trang trích dẫn nếu đã xác minh được; không tự điền.
  final String? page;

  final String? url;

  factory PrayerSourceReference.fromJson(Map<String, Object?> json) {
    return PrayerSourceReference(
      title: (json['title'] ?? '') as String,
      note: (json['note'] ?? '') as String,
      author: json['author'] as String?,
      year: json['year'] as String?,
      page: json['page'] as String?,
      url: json['url'] as String?,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'title': title,
      'note': note,
      if (author != null) 'author': author,
      if (year != null) 'year': year,
      if (page != null) 'page': page,
      if (url != null) 'url': url,
    };
  }
}

/// Trạng thái biên tập của bài văn khấn: đã xác minh, tham khảo, bản sưu tầm,
/// bản biên soạn, chưa xác minh hay bản tự soạn.
enum PrayerEditorialStatus {
  verified(
    'Đã xác minh',
    'Đã đối chiếu với ấn phẩm in hoặc nguồn học thuật cụ thể; chỉ dùng khi có '
        'bằng chứng và người đối chiếu.',
  ),
  reference(
    'Tham khảo',
    'Biên soạn theo lưu truyền dân gian hoặc tài liệu tham khảo; chưa đối '
        'chiếu bản in cụ thể.',
  ),
  collected(
    'Bản sưu tầm',
    'Ghi lại theo nguồn sưu tầm; cần dẫn rõ nguồn gốc khi đối chiếu.',
  ),
  adapted(
    'Bản biên soạn',
    'Biên soạn theo lưu truyền dân gian hoặc tài liệu tham khảo; chưa đối '
        'chiếu bản in cụ thể.',
  ),
  needsVerification(
    'Chưa xác minh',
    'Bản biên soạn theo lưu truyền dân gian; chưa đối chiếu bản in hoặc '
        'nguồn học thuật cụ thể (cần đối chiếu thêm).',
  ),
  own(
    'Bản tự soạn',
    'Do người dùng tự soạn và tự chịu trách nhiệm về nội dung.',
  );

  const PrayerEditorialStatus(this.label, this.description);

  final String label;
  final String description;

  static PrayerEditorialStatus fromName(String? name) {
    for (final value in PrayerEditorialStatus.values) {
      if (value.name == name) return value;
    }
    return PrayerEditorialStatus.needsVerification;
  }
}

/// Mức kiểm chứng nguồn/biên tập để hiển thị cho người dùng.
///
/// Không thay đổi dữ liệu đã lưu; được suy ra từ [PrayerEditorialStatus].
enum PrayerSourceStatus {
  verified(
    'Đã xác minh',
    'Nguồn đã được đối chiếu với ấn phẩm in hoặc nguồn học thuật cụ thể.',
  ),
  reference(
    'Tham khảo',
    'Nguồn hoặc bản biên soạn theo lưu truyền dân gian; dùng để tham khảo, '
        'chưa đối chiếu bản in cụ thể.',
  ),
  unverified(
    'Chưa xác minh',
    'Chưa đối chiếu nguồn hoặc ấn phẩm in cụ thể; chỉ dùng để tham khảo.',
  );

  const PrayerSourceStatus(this.label, this.description);

  final String label;
  final String description;
}

/// Trạng thái quyền sử dụng của bài văn khấn.
enum PrayerLicenseStatus {
  unverified(
    'Chưa xác minh quyền sử dụng',
    'Nội dung truyền thống biên tập mới; sử dụng cá nhân, phi thương mại; '
        'có thể có dị bản vùng miền; chưa xác minh quyền sử dụng đối với ấn phẩm in cụ thể.',
  ),
  publicDomain(
    'Đã xác minh công cộng',
    'Đã xác minh nội dung thuộc phạm vi công cộng; chỉ dùng khi có bằng chứng.',
  ),
  permissionGranted(
    'Đã có sự cho phép',
    'Đã được chủ quyền cho phép sử dụng lại nội dung; chỉ dùng khi có bằng chứng.',
  ),
  ownContent(
    'Nội dung tự soạn',
    'Người dùng tự soạn và tự chịu trách nhiệm về nội dung.',
  );

  const PrayerLicenseStatus(this.label, this.description);

  final String label;
  final String description;

  static PrayerLicenseStatus fromName(String? name) {
    for (final value in PrayerLicenseStatus.values) {
      if (value.name == name) return value;
    }
    return PrayerLicenseStatus.unverified;
  }
}

/// Một bài văn khấn trong thư viện hoặc bản riêng của người dùng.
@immutable
class PrayerArticle {
  const PrayerArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.occasion,
    required this.tradition,
    required this.intro,
    required this.offeringGuide,
    required this.prayerText,
    required this.explanation,
    required this.sourceReferences,
    required this.editorialStatus,
    required this.licenseStatus,
    required this.version,
    this.basedOnId,
    this.isPersonal = false,
  });

  final String id;
  final String title;
  final String category;
  final String occasion;
  final String tradition;
  final String intro;
  final String offeringGuide;
  final String prayerText;
  final String explanation;
  final List<PrayerSourceReference> sourceReferences;
  final PrayerEditorialStatus editorialStatus;
  final PrayerLicenseStatus licenseStatus;
  final String version;

  /// ID bài gốc nếu đây là bản chỉnh sửa riêng từ một bài có sẵn.
  final String? basedOnId;

  /// `true` nếu bài được người dùng lưu riêng trên thiết bị.
  final bool isPersonal;

  /// Tương thích với màn hình cũ: nội dung bài khấn.
  String get content => prayerText;

  /// Tương thích: tên các nguồn tham khảo đã ghi.
  String get source =>
      sourceReferences.map((reference) => reference.title).join('; ');

  /// Tương thích: nhãn và mô tả trạng thái quyền sử dụng.
  String get license => '${licenseStatus.label}: ${licenseStatus.description}';

  /// Mức kiểm chứng nguồn/biên tập hiển thị cho người dùng.
  ///
  /// Chỉ suy ra từ `editorialStatus`, không tự nâng trạng thái khi chưa có
  /// nguồn được đối chiếu.
  PrayerSourceStatus get sourceStatus {
    switch (editorialStatus) {
      case PrayerEditorialStatus.verified:
        return PrayerSourceStatus.verified;
      case PrayerEditorialStatus.reference:
      case PrayerEditorialStatus.collected:
      case PrayerEditorialStatus.adapted:
      case PrayerEditorialStatus.own:
        return PrayerSourceStatus.reference;
      case PrayerEditorialStatus.needsVerification:
        return PrayerSourceStatus.unverified;
    }
  }

  /// Tương thích: truyền thống/vùng miền của bài.
  String get region => tradition;

  String get searchText =>
      '$title $category $occasion $tradition '
              '$intro $offeringGuide $prayerText $explanation '
              '${sourceReferences.map((reference) => '${reference.title} ${reference.note} ${reference.author ?? ''} ${reference.year ?? ''} ${reference.page ?? ''} ${reference.url ?? ''}').join(' ')}'
          .toLowerCase();

  /// Đọc bài theo cấu trúc dữ liệu mới (bài riêng hoặc JSON mới).
  factory PrayerArticle.fromJson(Map<String, Object?> json) {
    final referencesRaw = json['sourceReferences'];
    final references = <PrayerSourceReference>[];
    if (referencesRaw is List<Object?>) {
      for (final item in referencesRaw.whereType<Map<Object?, Object?>>()) {
        references.add(
          PrayerSourceReference.fromJson(
            item.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      }
    }
    return PrayerArticle(
      id: (json['id'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      category: (json['category'] ?? '') as String,
      occasion: (json['occasion'] ?? '') as String,
      tradition: (json['tradition'] ?? '') as String,
      intro: (json['intro'] ?? '') as String,
      offeringGuide: (json['offeringGuide'] ?? '') as String,
      prayerText: (json['prayerText'] ?? json['content'] ?? '') as String,
      explanation: (json['explanation'] ?? '') as String,
      sourceReferences: List<PrayerSourceReference>.unmodifiable(references),
      editorialStatus: PrayerEditorialStatus.fromName(
        json['editorialStatus'] as String?,
      ),
      licenseStatus: PrayerLicenseStatus.fromName(
        json['licenseStatus'] as String?,
      ),
      version: (json['version'] ?? '1.0') as String,
      basedOnId: json['basedOnId'] as String?,
      isPersonal: json['isPersonal'] == true,
    );
  }

  /// Chuyển một bài trong dữ liệu cũ (9 trường) sang cấu trúc mới.
  ///
  /// Không bịa nguồn: ghi chú nguồn cũ được giữ nguyên trong
  /// `sourceReferences`, còn trang lichngaytot.com chỉ là nguồn tham khảo do
  /// người dùng cung cấp và chưa được đối chiếu.
  factory PrayerArticle.fromLegacyJson(Map<String, Object?> json) {
    final occasion = (json['occasion'] ?? '') as String;
    final category = (json['category'] ?? '') as String;
    final legacySource = (json['source'] ?? '') as String;
    final occasionLabel = occasion.isEmpty ? 'thường ngày' : occasion;
    return PrayerArticle(
      id: (json['id'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      category: category,
      occasion: occasion,
      tradition: (json['region'] ?? '') as String,
      intro:
          'Bài văn khấn thuộc nhóm “$category”, dịp $occasionLabel. '
          'Nội dung được biên tập ngắn gọn theo lưu truyền dân gian, chỉ mang '
          'tính tham khảo, không bắt buộc, có thể có dị bản theo vùng miền và '
          'gia đình. Khi hành lễ có thể đọc tên người, ngày tháng theo phong '
          'tục địa phương.',
      offeringGuide:
          'Lễ vật tùy tâm, tùy điều kiện và phong tục từng vùng '
          'miền; thường là hương, hoa, trà quả, trầu cau, bánh kẹo hoặc mâm '
          'cúng truyền thống. Không bắt buộc đầy đủ các món; quan trọng là '
          'lòng thành.',
      prayerText: (json['content'] ?? '') as String,
      explanation:
          'Khi hành lễ nên ăn mặc chỉnh tề, giữ lòng thành kính, '
          'đọc rõ ràng, không vội vàng. Tên người, ngày tháng trong bài có '
          'thể thay bằng thông tin thực tế. Mỗi vùng miền và gia đình có thể '
          'có cách khấn khác; bài này chỉ là bản tham khảo, chưa đối chiếu '
          'với ấn phẩm in cụ thể.',
      sourceReferences: List<PrayerSourceReference>.unmodifiable(
        <PrayerSourceReference>[
          PrayerSourceReference(
            title: 'Ghi chú nguồn của bộ dữ liệu cũ',
            note:
                legacySource.isEmpty
                    ? 'Không có ghi chú nguồn trong dữ liệu cũ.'
                    : legacySource,
          ),
          const PrayerSourceReference(
            title: 'Nguồn tham khảo do người dùng cung cấp',
            note:
                'Trang lichngaytot.com do người dùng chỉ định để tham khảo; '
                'đã mở xác nhận trang tổng hợp tồn tại nhưng trang chỉ liệt kê '
                'nhóm bài và liên kết, không dẫn sách/tác giả/năm/trang cho '
                'từng bài; chưa tải hoặc đối chiếu nội dung từng bài, không '
                'khẳng định đây là nguồn gốc của bài.',
            url: 'https://lichngaytot.com/van-khan-co-truyen.html',
          ),
        ],
      ),
      editorialStatus: PrayerEditorialStatus.needsVerification,
      licenseStatus: PrayerLicenseStatus.unverified,
      version: (json['version'] ?? '1.0') as String,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'category': category,
      'occasion': occasion,
      'tradition': tradition,
      'intro': intro,
      'offeringGuide': offeringGuide,
      'prayerText': prayerText,
      'explanation': explanation,
      'sourceReferences': sourceReferences
          .map((reference) => reference.toJson())
          .toList(growable: false),
      'editorialStatus': editorialStatus.name,
      'licenseStatus': licenseStatus.name,
      'version': version,
      if (basedOnId != null) 'basedOnId': basedOnId,
      if (isPersonal) 'isPersonal': true,
    };
  }
}

/// Một nhóm tra cứu văn khấn theo từ khóa.
@immutable
class PrayerSearchGroup {
  const PrayerSearchGroup({
    required this.id,
    required this.label,
    required this.keywords,
  });

  final String id;
  final String label;
  final List<String> keywords;

  /// Từ khóa chỉ xét tiêu đề, danh mục, dịp và truyền thống để tránh bài nào
  /// cũng khớp vì nhắc tới Thổ Công hay Gia tiên trong phần nội dung.
  bool matches(PrayerArticle article) {
    final header =
        '${article.title} ${article.category} '
                '${article.occasion} ${article.tradition}'
            .toLowerCase();
    return keywords.any((keyword) => header.contains(keyword));
  }
}

const List<PrayerSearchGroup> prayerSearchGroups = <PrayerSearchGroup>[
  PrayerSearchGroup(id: 'gia_tien', label: 'Gia tiên', keywords: ['gia tiên']),
  PrayerSearchGroup(id: 'tho_cong', label: 'Thổ Công', keywords: ['thổ công']),
  PrayerSearchGroup(
    id: 'mung_mot',
    label: 'Mùng Một',
    keywords: ['mùng một', 'mùng 1', 'mồng một', 'mồng 1'],
  ),
  PrayerSearchGroup(id: 'ram', label: 'Rằm', keywords: ['rằm']),
  PrayerSearchGroup(
    id: 'giao_thua',
    label: 'Giao thừa',
    keywords: ['giao thừa'],
  ),
  PrayerSearchGroup(
    id: 'tet',
    label: 'Tết',
    keywords: ['tết', 'nguyên đán', 'tất niên', 'khai xuân', 'xông đất'],
  ),
  PrayerSearchGroup(id: 'tao_quan', label: 'Táo Quân', keywords: ['táo quân']),
  PrayerSearchGroup(
    id: 'ram_thang_gieng',
    label: 'Rằm tháng Giêng',
    keywords: ['rằm tháng giêng', 'rằm tháng 1', 'nguyên tiêu'],
  ),
  PrayerSearchGroup(
    id: 'thanh_minh',
    label: 'Thanh Minh',
    keywords: ['thanh minh', 'tảo mộ'],
  ),
  PrayerSearchGroup(
    id: 'doan_ngo',
    label: 'Đoan Ngọ',
    keywords: ['đoan ngọ', 'giết sâu bọ'],
  ),
  PrayerSearchGroup(
    id: 'ram_thang_bay',
    label: 'Rằm tháng Bảy',
    keywords: ['rằm tháng bảy', 'rằm tháng 7', 'vu lan', 'báo hiếu'],
  ),
  PrayerSearchGroup(
    id: 'trung_thu',
    label: 'Trung Thu',
    keywords: ['trung thu', 'trăng rằm'],
  ),
  PrayerSearchGroup(id: 'gio', label: 'Giỗ', keywords: ['giỗ']),
  PrayerSearchGroup(
    id: 'nhap_trach',
    label: 'Nhập trạch',
    keywords: ['nhập trạch'],
  ),
  PrayerSearchGroup(
    id: 'dong_tho',
    label: 'Động thổ',
    keywords: ['động thổ', 'khởi công', 'đào móng'],
  ),
  PrayerSearchGroup(
    id: 'khai_truong',
    label: 'Khai trương',
    keywords: ['khai trương', 'mở hàng'],
  ),
  PrayerSearchGroup(
    id: 'cuoi_hoi',
    label: 'Cưới hỏi',
    keywords: [
      'cưới',
      'ăn hỏi',
      'lễ hỏi',
      'thành hôn',
      'xin dâu',
      'rước dâu',
      'dạm ngõ',
    ],
  ),
  PrayerSearchGroup(
    id: 'cau_an',
    label: 'Cầu an',
    keywords: ['cầu an', 'cầu duyên', 'cầu tự', 'giải hạn', 'cúng sao'],
  ),
  PrayerSearchGroup(
    id: 'chua',
    label: 'Chùa',
    keywords: ['chùa', 'cúng phật', 'phật', 'quan âm'],
  ),
  PrayerSearchGroup(
    id: 'dinh_den_mieu_phu',
    label: 'Đình đền miếu phủ',
    keywords: ['đình', 'đền', 'miếu', 'phủ', 'thành hoàng', 'tổ nghề'],
  ),
];
