import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/prayer_article.dart';
import 'prayer_editor_screen.dart';

class PrayerDetailScreen extends ConsumerStatefulWidget {
  const PrayerDetailScreen({super.key, required this.article});

  final PrayerArticle article;

  @override
  ConsumerState<PrayerDetailScreen> createState() => _PrayerDetailScreenState();
}

class _PrayerDetailScreenState extends ConsumerState<PrayerDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final FlutterTts _tts = FlutterTts();
  Timer? _autoScrollTimer;
  double _fontSize = 18;
  bool _autoScroll = false;
  bool _isSpeaking = false;
  bool _focusMode = false;
  PrayerArticle? _resolvedArticle;

  @override
  void initState() {
    super.initState();
    _tts.setLanguage('vi-VN');
    _tts.setSpeechRate(0.45);
    _tts.setCompletionHandler(() {
      if (!mounted) return;
      setState(() => _isSpeaking = false);
    });
    Future<void>.microtask(() async {
      await ref.read(prayerRepositoryProvider).recordRead(widget.article.id);
      if (mounted) ref.invalidate(prayerRecentProvider);
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _scrollController.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final personal =
        ref.watch(personalPrayerArticlesProvider).valueOrNull ??
        const <PrayerArticle>[];

    var article = widget.article;
    PrayerArticle? personalCopy;
    if (widget.article.isPersonal) {
      for (final item in personal) {
        if (item.id == widget.article.id) {
          article = item;
          personalCopy = item;
          break;
        }
      }
      if (personalCopy == null) {
        // Bài riêng vừa bị xóa hoặc chưa tải xong: vẫn hiển thị bài hiện có.
        personalCopy = widget.article;
      }
    } else {
      for (final item in personal) {
        if (item.isPersonal && item.basedOnId == widget.article.id) {
          personalCopy = item;
          break;
        }
      }
    }

    final favorites = ref.watch(prayerFavoritesProvider);
    final isFavorite = favorites.valueOrNull?.contains(article.id) ?? false;
    final isPersonal = article.isPersonal;
    _resolvedArticle = article;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          article.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: isFavorite ? 'Bỏ yêu thích' : 'Yêu thích',
            onPressed: _toggleFavorite,
            icon: Icon(
              isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
            ),
          ),
          IconButton(
            tooltip: _editTooltip(isPersonal, personalCopy),
            onPressed: () => _openEditor(article, personalCopy),
            icon: const Icon(Icons.edit_note_rounded),
          ),
          IconButton(
            tooltip: _focusMode ? 'Thoát chế độ đọc' : 'Chế độ đọc',
            onPressed: () => setState(() => _focusMode = !_focusMode),
            icon: Icon(
              _focusMode
                  ? Icons.chrome_reader_mode_rounded
                  : Icons.chrome_reader_mode_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          controller: _scrollController,
          padding: EdgeInsets.fromLTRB(20, 8, 20, _focusMode ? 48 : 32),
          children: [
            if (!_focusMode) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetaChip(label: article.category),
                  if (article.occasion.isNotEmpty)
                    _MetaChip(label: article.occasion),
                  if (article.tradition.isNotEmpty)
                    _MetaChip(label: article.tradition),
                  _MetaChip(label: 'Phiên bản ${article.version}'),
                  if (isPersonal)
                    _MetaChip(label: 'Bài riêng', emphasized: true),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Bài văn khấn mang tính tham khảo, không bắt buộc; '
                        'có thể có dị bản theo vùng miền và gia đình.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (article.intro.isNotEmpty) ...[
                const SizedBox(height: 12),
                _SectionCard(title: 'Giới thiệu', body: article.intro),
              ],
              if (article.offeringGuide.isNotEmpty) ...[
                const SizedBox(height: 12),
                _SectionCard(
                  title: 'Hướng dẫn lễ vật',
                  body: article.offeringGuide,
                ),
              ],
              const SizedBox(height: 14),
            ],
            SurfaceCard(
              padding: EdgeInsets.all(_focusMode ? 24 : 18),
              child: SelectableText(
                article.prayerText,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: _fontSize,
                  height: 1.7,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                IconButton.outlined(
                  tooltip: 'Giảm cỡ chữ',
                  onPressed:
                      _fontSize > 14
                          ? () => setState(() => _fontSize -= 1)
                          : null,
                  icon: const Icon(Icons.text_decrease_rounded),
                ),
                IconButton.outlined(
                  tooltip: 'Tăng cỡ chữ',
                  onPressed:
                      _fontSize < 28
                          ? () => setState(() => _fontSize += 1)
                          : null,
                  icon: const Icon(Icons.text_increase_rounded),
                ),
                FilledButton.tonalIcon(
                  onPressed: _autoScroll ? _stopAutoScroll : _startAutoScroll,
                  icon: Icon(
                    _autoScroll
                        ? Icons.pause_rounded
                        : Icons.vertical_align_bottom_rounded,
                  ),
                  label: Text(_autoScroll ? 'Dừng cuộn' : 'Tự cuộn'),
                ),
                FilledButton.tonalIcon(
                  onPressed: _isSpeaking ? _stopSpeaking : _speak,
                  icon: Icon(
                    _isSpeaking
                        ? Icons.stop_circle_outlined
                        : Icons.record_voice_over_outlined,
                  ),
                  label: Text(_isSpeaking ? 'Dừng đọc' : 'Đọc to'),
                ),
                FilledButton.tonalIcon(
                  onPressed: _copyContent,
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Sao chép'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (!_focusMode) ...[
              if (article.explanation.isNotEmpty) ...[
                _SectionCard(
                  title: 'Giải thích và lưu ý khi hành lễ',
                  body: article.explanation,
                ),
                const SizedBox(height: 14),
              ],
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nguồn tham khảo', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    _StatusLine(
                      label: 'Trạng thái nguồn: ${article.sourceStatus.label}',
                      description: article.sourceStatus.description,
                    ),
                    const SizedBox(height: 10),
                    if (article.sourceReferences.isEmpty)
                      Text(
                        'Bài này chưa ghi nguồn tham khảo.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                    else
                      for (final reference in article.sourceReferences)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                reference.title,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                reference.note,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              if (_citationText(reference).isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  _citationText(reference),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              if (reference.url != null &&
                                  reference.url!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                SelectableText(
                                  reference.url!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.primary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    const SizedBox(height: 6),
                    Text(
                      'Nguồn và trạng thái quyền chỉ phản ánh những gì đã kiểm '
                      'tra được; chưa đối chiếu ấn phẩm in cụ thể.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Biên tập và quyền sử dụng',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    _StatusLine(
                      label:
                          'Trạng thái biên tập: ${article.editorialStatus.label}',
                      description: article.editorialStatus.description,
                    ),
                    const SizedBox(height: 8),
                    _StatusLine(
                      label: 'Quyền sử dụng: ${article.licenseStatus.label}',
                      description: article.licenseStatus.description,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Mọi bài văn khấn là nội dung truyền thống mang tính tham '
                      'khảo, không bắt buộc, có thể có dị bản theo vùng miền '
                      'và gia đình; hãy đọc trong tinh thần tôn trọng và '
                      'thành tâm.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _PersonalStatusCard(
                article: article,
                personalCopy: personalCopy,
                onEdit: () => _openEditor(article, personalCopy),
                onDelete: isPersonal ? () => _confirmDelete(article) : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _editTooltip(bool isPersonal, PrayerArticle? personalCopy) {
    if (isPersonal) return 'Sửa bài riêng';
    if (personalCopy != null) return 'Sửa bài riêng';
    return 'Lưu bản chỉnh sửa riêng';
  }

  Future<void> _openEditor(
    PrayerArticle article,
    PrayerArticle? personalCopy,
  ) async {
    final base = personalCopy ?? article;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => PrayerEditorScreen(base: base)),
    );
    if (!mounted) return;
    ref.invalidate(personalPrayerArticlesProvider);
  }

  Future<void> _confirmDelete(PrayerArticle article) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Xóa bài riêng?'),
            content: Text(
              'Bài riêng “${article.title}” sẽ được xóa khỏi thiết bị này. '
              'Bài gốc trong thư viện không bị ảnh hưởng.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Xóa'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    await ref.read(prayerRepositoryProvider).deletePersonalArticle(article.id);
    ref.invalidate(personalPrayerArticlesProvider);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _toggleFavorite() async {
    await ref
        .read(prayerRepositoryProvider)
        .toggleFavorite((_resolvedArticle ?? widget.article).id);
    ref.invalidate(prayerFavoritesProvider);
  }

  void _startAutoScroll() {
    if (_autoScroll) return;
    setState(() => _autoScroll = true);
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!_scrollController.hasClients) return;
      final position = _scrollController.position;
      final next = _scrollController.offset + 1.1;
      if (next >= position.maxScrollExtent) {
        _scrollController.jumpTo(position.maxScrollExtent);
        _stopAutoScroll();
      } else {
        _scrollController.jumpTo(next);
      }
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    if (mounted) setState(() => _autoScroll = false);
  }

  Future<void> _speak() async {
    await _tts.stop();
    await _tts.setLanguage('vi-VN');
    await _tts.setSpeechRate(0.45);
    setState(() => _isSpeaking = true);
    await _tts.speak((_resolvedArticle ?? widget.article).prayerText);
  }

  Future<void> _stopSpeaking() async {
    await _tts.stop();
    if (mounted) setState(() => _isSpeaking = false);
  }

  Future<void> _copyContent() async {
    await Clipboard.setData(
      ClipboardData(text: (_resolvedArticle ?? widget.article).prayerText),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép nội dung văn khấn.')),
    );
  }
}

String _citationText(PrayerSourceReference reference) {
  final parts = <String>[
    if (reference.author != null && reference.author!.trim().isNotEmpty)
      'Tác giả: ${reference.author!.trim()}',
    if (reference.year != null && reference.year!.trim().isNotEmpty)
      'Năm: ${reference.year!.trim()}',
    if (reference.page != null && reference.page!.trim().isNotEmpty)
      'Trang: ${reference.page!.trim()}',
  ];
  return parts.join(' • ');
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.label, required this.description});

  final String label;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _PersonalStatusCard extends StatelessWidget {
  const _PersonalStatusCard({
    required this.article,
    required this.personalCopy,
    required this.onEdit,
    required this.onDelete,
  });

  final PrayerArticle article;
  final PrayerArticle? personalCopy;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPersonal = article.isPersonal;
    final title =
        isPersonal
            ? 'Bài riêng của bạn'
            : personalCopy != null
            ? 'Bản riêng của bạn'
            : 'Lưu bản riêng';
    final message =
        isPersonal
            ? article.basedOnId != null
                ? 'Bản chỉnh sửa riêng lưu trên thiết bị này; nguồn và trạng thái '
                    'quyền giữ theo bài gốc.'
                : 'Bài do bạn tự soạn, lưu trên thiết bị này.'
            : personalCopy != null
            ? 'Bạn đã lưu một bản chỉnh sửa riêng cho bài này; bài gốc không '
                'bị thay đổi.'
            : 'Bạn có thể chỉnh sửa bài này và lưu thành bài riêng trên thiết '
                'bị; bài gốc không bị thay đổi.';

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.tonalIcon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_note_rounded),
                label: Text(
                  isPersonal || personalCopy != null
                      ? 'Sửa bài riêng'
                      : 'Lưu bài riêng',
                ),
              ),
              if (onDelete != null)
                OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Xóa bài riêng'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label, this.emphasized = false});

  final String label;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: emphasized ? scheme.primaryContainer : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color:
              emphasized
                  ? scheme.onPrimaryContainer
                  : scheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
