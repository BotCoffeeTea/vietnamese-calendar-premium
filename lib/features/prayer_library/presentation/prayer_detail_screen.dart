import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/prayer_article.dart';

class PrayerDetailScreen extends ConsumerStatefulWidget {
  const PrayerDetailScreen({super.key, required this.article});

  final PrayerArticle article;

  @override
  ConsumerState<PrayerDetailScreen> createState() =>
      _PrayerDetailScreenState();
}

class _PrayerDetailScreenState extends ConsumerState<PrayerDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final FlutterTts _tts = FlutterTts();
  Timer? _autoScrollTimer;
  double _fontSize = 18;
  bool _autoScroll = false;
  bool _isSpeaking = false;
  bool _focusMode = false;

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
    final article = widget.article;
    final favorites = ref.watch(prayerFavoritesProvider);
    final isFavorite = favorites.valueOrNull?.contains(article.id) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(article.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: isFavorite ? 'Bỏ yêu thích' : 'Yêu thích',
            onPressed: _toggleFavorite,
            icon: Icon(
              isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            ),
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
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            _focusMode ? 48 : 32,
          ),
          children: [
            if (!_focusMode) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetaChip(label: article.category),
                  if (article.occasion.isNotEmpty)
                    _MetaChip(label: article.occasion),
                  if (article.region.isNotEmpty)
                    _MetaChip(label: article.region),
                  _MetaChip(label: 'Phiên bản ${article.version}'),
                ],
              ),
              const SizedBox(height: 14),
            ],
            SurfaceCard(
              padding: EdgeInsets.all(_focusMode ? 24 : 18),
              child: SelectableText(
                article.content,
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
                  onPressed: _fontSize > 14
                      ? () => setState(() => _fontSize -= 1)
                      : null,
                  icon: const Icon(Icons.text_decrease_rounded),
                ),
                IconButton.outlined(
                  tooltip: 'Tăng cỡ chữ',
                  onPressed: _fontSize < 28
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
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nguồn và quyền sử dụng', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Nguồn: ${article.source}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Quyền sử dụng: ${article.license}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Văn khấn là nội dung truyền thống mang tính tham khảo. '
                    'Có thể có dị bản theo vùng miền và gia đình; hãy đọc trong '
                    'tinh thần tôn trọng và thành tâm.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleFavorite() async {
    await ref
        .read(prayerRepositoryProvider)
        .toggleFavorite(widget.article.id);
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
    await _tts.speak(widget.article.content);
  }

  Future<void> _stopSpeaking() async {
    await _tts.stop();
    if (mounted) setState(() => _isSpeaking = false);
  }

  Future<void> _copyContent() async {
    await Clipboard.setData(ClipboardData(text: widget.article.content));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép nội dung văn khấn.')),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
