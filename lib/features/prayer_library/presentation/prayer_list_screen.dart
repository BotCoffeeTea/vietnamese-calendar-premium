import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/prayer_article.dart';
import 'prayer_detail_screen.dart';

enum _PrayerFilter { all, favorites, recent }

class PrayerListScreen extends ConsumerStatefulWidget {
  const PrayerListScreen({super.key});

  @override
  ConsumerState<PrayerListScreen> createState() => _PrayerListScreenState();
}

class _PrayerListScreenState extends ConsumerState<PrayerListScreen> {
  String _query = '';
  String? _category;
  _PrayerFilter _filter = _PrayerFilter.all;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final library = ref.watch(prayerLibraryProvider);
    final favoritesAsync = ref.watch(prayerFavoritesProvider);
    final recentAsync = ref.watch(prayerRecentProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Văn khấn')),
      body: SafeArea(
        child: library.when(
          loading: () => const LoadingView(label: 'Đang mở thư viện văn khấn…'),
          error: (error, _) => ErrorView(
            message: 'Không tải được thư viện văn khấn: $error',
            onRetry: () => ref.invalidate(prayerLibraryProvider),
          ),
          data: (articles) {
            final favorites = favoritesAsync.valueOrNull ?? const <String>{};
            final recentIds = recentAsync.valueOrNull ?? const <String>[];
            final categories = articles
                .map((article) => article.category)
                .where((value) => value.trim().isNotEmpty)
                .toSet()
                .toList()
              ..sort();
            final filtered = _filteredArticles(
              articles: articles,
              favorites: favorites,
              recentIds: recentIds,
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${articles.length} bài đã biên tập • nguồn và quyền sử dụng ghi trong từng bài',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Tìm theo tên bài, dịp, nội dung…',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<_PrayerFilter>(
                        showSelectedIcon: false,
                        segments: const <ButtonSegment<_PrayerFilter>>[
                          ButtonSegment<_PrayerFilter>(
                            value: _PrayerFilter.all,
                            label: Text('Tất cả'),
                            icon: Icon(Icons.menu_book_outlined),
                          ),
                          ButtonSegment<_PrayerFilter>(
                            value: _PrayerFilter.favorites,
                            label: Text('Yêu thích'),
                            icon: Icon(Icons.favorite_border_rounded),
                          ),
                          ButtonSegment<_PrayerFilter>(
                            value: _PrayerFilter.recent,
                            label: Text('Đã đọc'),
                            icon: Icon(Icons.history_rounded),
                          ),
                        ],
                        selected: <_PrayerFilter>{_filter},
                        onSelectionChanged: (values) {
                          setState(() => _filter = values.first);
                        },
                      ),
                      if (_filter == _PrayerFilter.all && categories.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: const Text('Tất cả danh mục'),
                                  selected: _category == null,
                                  onSelected: (_) =>
                                      setState(() => _category = null),
                                ),
                              ),
                              for (final category in categories)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: FilterChip(
                                    label: Text(category),
                                    selected: _category == category,
                                    onSelected: (selected) {
                                      setState(
                                        () => _category = selected
                                            ? category
                                            : null,
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? EmptyState(
                          icon: _filter == _PrayerFilter.favorites
                              ? Icons.favorite_border_rounded
                              : _filter == _PrayerFilter.recent
                                  ? Icons.history_rounded
                                  : Icons.menu_book_outlined,
                          title: _emptyTitle(),
                          message: _emptyMessage(),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final article = filtered[index];
                            final isFavorite = favorites.contains(article.id);
                            return SurfaceCard(
                              onTap: () => _openArticle(article),
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: scheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      Icons.spa_outlined,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          article.title,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          article.category,
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: scheme.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (article.occasion.isNotEmpty ||
                                            article.region.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            <String>[
                                              if (article.occasion.isNotEmpty)
                                                article.occasion,
                                              if (article.region.isNotEmpty)
                                                article.region,
                                            ].join(' • '),
                                            style: theme.textTheme.bodySmall?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: isFavorite
                                        ? 'Bỏ yêu thích'
                                        : 'Yêu thích',
                                    onPressed: () => _toggleFavorite(article.id),
                                    icon: Icon(
                                      isFavorite
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<PrayerArticle> _filteredArticles({
    required List<PrayerArticle> articles,
    required Set<String> favorites,
    required List<String> recentIds,
  }) {
    final normalized = _query.trim().toLowerCase();
    Iterable<PrayerArticle> source;

    switch (_filter) {
      case _PrayerFilter.all:
        source = articles;
        break;
      case _PrayerFilter.favorites:
        source = articles.where((article) => favorites.contains(article.id));
        break;
      case _PrayerFilter.recent:
        final byId = <String, PrayerArticle>{
          for (final article in articles) article.id: article,
        };
        source = recentIds
            .map((id) => byId[id])
            .whereType<PrayerArticle>();
        break;
    }

    if (_filter == _PrayerFilter.all && _category != null) {
      source = source.where((article) => article.category == _category);
    }
    if (normalized.isNotEmpty) {
      source = source.where(
        (article) => article.searchText.contains(normalized),
      );
    }
    return source.toList(growable: false);
  }

  String _emptyTitle() {
    if (_query.trim().isNotEmpty) return 'Không tìm thấy bài phù hợp';
    switch (_filter) {
      case _PrayerFilter.all:
        return 'Thư viện đang trống';
      case _PrayerFilter.favorites:
        return 'Chưa có bài yêu thích';
      case _PrayerFilter.recent:
        return 'Chưa có bài đã đọc';
    }
  }

  String _emptyMessage() {
    if (_query.trim().isNotEmpty) return 'Thử từ khóa khác hoặc đổi danh mục.';
    switch (_filter) {
      case _PrayerFilter.all:
        return 'Thêm bài văn khấn vào assets/data/prayers.json để hiển thị tại đây.';
      case _PrayerFilter.favorites:
        return 'Nhấn biểu tượng trái tim để lưu bài văn khấn yêu thích.';
      case _PrayerFilter.recent:
        return 'Các bài bạn đã đọc sẽ được ghi lại trên thiết bị.';
    }
  }

  Future<void> _openArticle(PrayerArticle article) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PrayerDetailScreen(article: article),
      ),
    );
    ref.invalidate(prayerRecentProvider);
    ref.invalidate(prayerFavoritesProvider);
  }

  Future<void> _toggleFavorite(String articleId) async {
    await ref.read(prayerRepositoryProvider).toggleFavorite(articleId);
    ref.invalidate(prayerFavoritesProvider);
  }
}
