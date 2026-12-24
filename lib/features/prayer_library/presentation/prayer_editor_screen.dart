import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/prayer_article.dart';

/// Màn hình viết mới hoặc chỉnh sửa một bài văn khấn riêng.
///
/// - `base == null`: viết bài riêng mới.
/// - `base` là bài trong thư viện: tạo bản chỉnh sửa riêng, không ghi đè bài gốc.
/// - `base` là bài riêng: cập nhật chính bài riêng đó.
class PrayerEditorScreen extends ConsumerStatefulWidget {
  const PrayerEditorScreen({super.key, this.base});

  final PrayerArticle? base;

  @override
  ConsumerState<PrayerEditorScreen> createState() => _PrayerEditorScreenState();
}

class _PrayerEditorScreenState extends ConsumerState<PrayerEditorScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _category;
  late final TextEditingController _occasion;
  late final TextEditingController _tradition;
  late final TextEditingController _intro;
  late final TextEditingController _offeringGuide;
  late final TextEditingController _prayerText;
  late final TextEditingController _explanation;
  bool _saving = false;

  bool get _isEditingPersonal => widget.base?.isPersonal ?? false;

  @override
  void initState() {
    super.initState();
    final base = widget.base;
    _title = TextEditingController(text: base?.title ?? '');
    _category = TextEditingController(text: base?.category ?? '');
    _occasion = TextEditingController(text: base?.occasion ?? '');
    _tradition = TextEditingController(text: base?.tradition ?? '');
    _intro = TextEditingController(
      text:
          base?.intro ??
          'Bài văn khấn riêng do người dùng tự soạn, lưu trên thiết bị; '
              'nội dung chỉ mang tính tham khảo.',
    );
    _offeringGuide = TextEditingController(
      text:
          base?.offeringGuide ??
          'Lễ vật tùy tâm, tùy điều kiện và phong tục từng vùng miền; '
              'quan trọng là lòng thành.',
    );
    _prayerText = TextEditingController(text: base?.prayerText ?? '');
    _explanation = TextEditingController(
      text:
          base?.explanation ??
          'Bài riêng có thể được chỉnh sửa bất cứ lúc nào; nên đối chiếu thêm '
              'với phong tục gia đình và vùng miền.',
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _occasion.dispose();
    _tradition.dispose();
    _intro.dispose();
    _offeringGuide.dispose();
    _prayerText.dispose();
    _explanation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = widget.base;
    final title =
        _isEditingPersonal
            ? 'Sửa bài riêng'
            : base != null
            ? 'Lưu bài riêng'
            : 'Viết bài riêng';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
            children: [
              Text(
                base == null
                    ? 'Bài riêng chỉ lưu trên thiết bị này.'
                    : base.isPersonal
                    ? 'Đang sửa bài riêng lưu trên thiết bị.'
                    : 'Bài riêng được lưu trên thiết bị, không ghi đè bài '
                        'gốc. Nguồn và trạng thái quyền giữ theo bài gốc.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Tên bài văn khấn',
                ),
                textInputAction: TextInputAction.next,
                validator:
                    (value) =>
                        (value ?? '').trim().isEmpty
                            ? 'Vui lòng nhập tên bài.'
                            : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _category,
                decoration: const InputDecoration(
                  labelText: 'Danh mục',
                  helperText:
                      'Ví dụ: Gia tiên, Rằm, Tết, Cưới hỏi… '
                      'hoặc nhóm riêng của bạn.',
                ),
                textInputAction: TextInputAction.next,
                validator:
                    (value) =>
                        (value ?? '').trim().isEmpty
                            ? 'Vui lòng nhập danh mục.'
                            : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _occasion,
                decoration: const InputDecoration(
                  labelText: 'Dịp sử dụng (không bắt buộc)',
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tradition,
                decoration: const InputDecoration(
                  labelText: 'Truyền thống / vùng miền (không bắt buộc)',
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _intro,
                decoration: const InputDecoration(
                  labelText: 'Giới thiệu',
                  helperText: 'Bối cảnh và tính chất tham khảo của bài.',
                  alignLabelWithHint: true,
                ),
                minLines: 3,
                maxLines: null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _offeringGuide,
                decoration: const InputDecoration(
                  labelText: 'Hướng dẫn lễ vật',
                  alignLabelWithHint: true,
                ),
                minLines: 3,
                maxLines: null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _prayerText,
                decoration: const InputDecoration(
                  labelText: 'Nội dung bài khấn',
                  helperText:
                      'Có thể dùng dấu … để chừa chỗ điền tên, ngày tháng.',
                  alignLabelWithHint: true,
                ),
                minLines: 8,
                maxLines: null,
                validator:
                    (value) =>
                        (value ?? '').trim().isEmpty
                            ? 'Vui lòng nhập nội dung bài khấn.'
                            : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _explanation,
                decoration: const InputDecoration(
                  labelText: 'Giải thích / lưu ý khi hành lễ',
                  alignLabelWithHint: true,
                ),
                minLines: 3,
                maxLines: null,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(_saving ? 'Đang lưu…' : 'Lưu bài riêng'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    final base = widget.base;
    final now = DateTime.now().millisecondsSinceEpoch;
    final PrayerArticle article;
    if (base == null) {
      article = PrayerArticle(
        id: 'personal_$now',
        title: _title.text.trim(),
        category: _category.text.trim(),
        occasion: _occasion.text.trim(),
        tradition: _tradition.text.trim(),
        intro: _intro.text.trim(),
        offeringGuide: _offeringGuide.text.trim(),
        prayerText: _prayerText.text.trim(),
        explanation: _explanation.text.trim(),
        sourceReferences: const <PrayerSourceReference>[
          PrayerSourceReference(
            title: 'Người dùng tự soạn',
            note:
                'Bài riêng lưu trên thiết bị, chưa có nguồn tham khảo đối chiếu.',
          ),
        ],
        editorialStatus: PrayerEditorialStatus.own,
        licenseStatus: PrayerLicenseStatus.ownContent,
        version: '1.0',
        isPersonal: true,
      );
    } else if (base.isPersonal) {
      article = PrayerArticle(
        id: base.id,
        title: _title.text.trim(),
        category: _category.text.trim(),
        occasion: _occasion.text.trim(),
        tradition: _tradition.text.trim(),
        intro: _intro.text.trim(),
        offeringGuide: _offeringGuide.text.trim(),
        prayerText: _prayerText.text.trim(),
        explanation: _explanation.text.trim(),
        sourceReferences: base.sourceReferences,
        editorialStatus: base.editorialStatus,
        licenseStatus: base.licenseStatus,
        version: base.version,
        basedOnId: base.basedOnId,
        isPersonal: true,
      );
    } else {
      article = PrayerArticle(
        id: 'personal_${base.id}_$now',
        title: _title.text.trim(),
        category: _category.text.trim(),
        occasion: _occasion.text.trim(),
        tradition: _tradition.text.trim(),
        intro: _intro.text.trim(),
        offeringGuide: _offeringGuide.text.trim(),
        prayerText: _prayerText.text.trim(),
        explanation: _explanation.text.trim(),
        sourceReferences: base.sourceReferences,
        editorialStatus: base.editorialStatus,
        licenseStatus: base.licenseStatus,
        version: base.version,
        basedOnId: base.id,
        isPersonal: true,
      );
    }

    try {
      await ref.read(prayerRepositoryProvider).savePersonalArticle(article);
      ref.invalidate(personalPrayerArticlesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu bài riêng trên thiết bị.')),
      );
      Navigator.of(context).pop(article);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được bài riêng: $error')),
      );
    }
  }
}
