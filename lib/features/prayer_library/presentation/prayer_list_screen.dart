import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../data/prayer_library.dart';
import '../domain/prayer_article.dart';
import 'prayer_detail_screen.dart';
import 'prayer_editor_screen.dart';

enum _PrayerFilter { all, favorites, recent, personal }

class PrayerListScreen extends ConsumerStatefulWidget {
  const PrayerListScreen({super.key});

  @override
  ConsumerState<PrayerListScreen> createState() => _PrayerListScreenState();
}

class _PrayerListScreenState extends ConsumerState<PrayerListScreen> {
  String _query = '';
  String? _category;
  String? _groupId;
  _PrayerFilter _filter = _PrayerFilter.all;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final library = ref.watch(prayerLibraryProvider);
    final personalAsync = ref.watch(personalPrayerArticlesProvider);
    final favoritesAsync = ref.watch(prayerFavoritesProvider);
    final recentAsync = ref.watch(prayerRecentProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Văn khấn',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'prayer_add_fab',
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.edit_note_rounded),
        label: const Text('Viết bài riêng'),
      ),
      body: SafeArea(
        child: library.when(
          loading: () => const LoadingView(label: 'Đang mở thư viện văn khấn…'),
          error:
              (error, _) => ErrorView(
                message: 'Không tải được thư viện văn khấn: $error',
                onRetry: () => ref.invalidate(prayerLibraryProvider),
              ),
          data: (articles) {
            final personal =
                personalAsync.valueOrNull ?? const <PrayerArticle>[];
            final favorites = favoritesAsync.valueOrNull ?? const <String>{};
            final recentIds = recentAsync.valueOrNull ?? const <String>[];
            final categories =
                <String>{
                    ...articles.map((article) => article.category),
                    ...personal.map((article) => article.category),
                  }.where((value) => value.trim().isNotEmpty).toList()
                  ..sort();
            final filtered = _filteredArticles(
              articles: articles,
              personal: personal,
              favorites: favorites,
              recentIds: recentIds,
            );
            final showScopeFilters =
                _filter == _PrayerFilter.all ||
                _filter == _PrayerFilter.personal;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${articles.length} bài đã biên tập'
                        '${personal.isEmpty ? '' : ' • ${personal.length} bài riêng'}'
                        ' • nguồn và quyền sử dụng ghi trong từng bài',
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
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<_PrayerFilter>(
                          showSelectedIcon: false,
                          segments: const <ButtonSegment<_PrayerFilter>>[
                            ButtonSegment<_PrayerFilter>(
                              value: _PrayerFilter.all,
                              label: Text('Tất cả'),
                            ),
                            ButtonSegment<_PrayerFilter>(
                              value: _PrayerFilter.favorites,
                              label: Text('Yêu thích'),
                            ),
                            ButtonSegment<_PrayerFilter>(
                              value: _PrayerFilter.recent,
                              label: Text('Đã đọc'),
                            ),
                            ButtonSegment<_PrayerFilter>(
                              value: _PrayerFilter.personal,
                              label: Text('Của tôi'),
                            ),
                          ],
                          selected: <_PrayerFilter>{_filter},
                          onSelectionChanged: (values) {
                            setState(() {
                              _filter = values.first;
                              if (_filter != _PrayerFilter.all &&
                                  _filter != _PrayerFilter.personal) {
                                _category = null;
                                _groupId = null;
                              }
                            });
                          },
                        ),
                      ),
                      if (showScopeFilters) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Nhóm tra cứu',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: const Text('Tất cả nhóm'),
                                  selected: _groupId == null,
                                  onSelected:
                                      (_) => setState(() => _groupId = null),
                                ),
                              ),
                              for (final group in PrayerLibrary.groups())
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: FilterChip(
                                    label: Text(group.label),
                                    selected: _groupId == group.id,
                                    onSelected: (selected) {
                                      setState(
                                        () =>
                                            _groupId =
                                                selected ? group.id : null,
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (categories.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Danh mục',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: FilterChip(
                                    label: const Text('Tất cả danh mục'),
                                    selected: _category == null,
                                    onSelected:
                                        (_) => setState(() => _category = null),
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
                                          () =>
                                              _category =
                                                  selected ? category : null,
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                Expanded(
                  child:
                      filtered.isEmpty
                          ? EmptyState(
                            icon: _emptyIcon(),
                            title: _emptyTitle(),
                            message: _emptyMessage(),
                          )
                          : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                            itemCount: filtered.length,
                            separatorBuilder:
                                (_, __) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final article = filtered[index];
                              final isFavorite = favorites.contains(article.id);
                              return SurfaceCard(
                                semanticLabel:
                                    '${article.title}, ${article.category}'
                                    '${article.isPersonal ? ', bài riêng' : ''}; '
                                    'mở chi tiết bài văn khấn',
                                onTap: () => _openArticle(article),
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color:
                                            article.isPersonal
                                                ? scheme.primaryContainer
                                                : scheme.secondaryContainer,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        article.isPersonal
                                            ? Icons.edit_note_rounded
                                            : Icons.spa_outlined,
                                        color:
                                            article.isPersonal
                                                ? scheme.onPrimaryContainer
                                                : scheme.onSecondaryContainer,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            article.title,
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${article.category}'
                                            '${article.isPersonal ? ' • Bài riêng' : ''}',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: scheme.primary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                          if (article.occasion.isNotEmpty ||
                                              article.tradition.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              <String>[
                                                if (article.occasion.isNotEmpty)
                                                  article.occasion,
                                                if (article
                                                    .tradition
                                                    .isNotEmpty)
                                                  article.tradition,
                                              ].join(' • '),
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                          const SizedBox(height: 4),
                                          Text(
                                            '${article.editorialStatus.label} • '
                                            '${article.licenseStatus.label}',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip:
                                          isFavorite
                                              ? 'Bỏ yêu thích'
                                              : 'Yêu thích',
                                      onPressed:
                                          () => _toggleFavorite(article.id),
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

  PrayerSearchGroup? _groupById(String? id) {
    if (id == null) return null;
    for (final group in PrayerLibrary.groups()) {
      if (group.id == id) return group;
    }
    return null;
  }

  List<PrayerArticle> _filteredArticles({
    required List<PrayerArticle> articles,
    required List<PrayerArticle> personal,
    required Set<String> favorites,
    required List<String> recentIds,
  }) {
    final normalized = _query.trim().toLowerCase();
    final group = _groupById(_groupId);
    final combined = <PrayerArticle>[...articles, ...personal];
    Iterable<PrayerArticle> source;

    switch (_filter) {
      case _PrayerFilter.all:
        source = articles;
        break;
      case _PrayerFilter.personal:
        source = personal;
        break;
      case _PrayerFilter.favorites:
        source = combined.where((article) => favorites.contains(article.id));
        break;
      case _PrayerFilter.recent:
        final byId = <String, PrayerArticle>{
          for (final article in combined) article.id: article,
        };
        source = recentIds.map((id) => byId[id]).whereType<PrayerArticle>();
        break;
    }

    if ((_filter == _PrayerFilter.all || _filter == _PrayerFilter.personal) &&
        _category != null) {
      source = source.where((article) => article.category == _category);
    }
    if (group != null) {
      source = source.where(group.matches);
    }
    if (normalized.isNotEmpty) {
      source = source.where(
        (article) => article.searchText.contains(normalized),
      );
    }
    return source.toList(growable: false);
  }

  IconData _emptyIcon() {
    switch (_filter) {
      case _PrayerFilter.all:
        return Icons.menu_book_outlined;
      case _PrayerFilter.favorites:
        return Icons.favorite_border_rounded;
      case _PrayerFilter.recent:
        return Icons.history_rounded;
      case _PrayerFilter.personal:
        return Icons.edit_note_rounded;
    }
  }

  String _emptyTitle() {
    if (_query.trim().isNotEmpty) return 'Không tìm thấy bài phù hợp';
    if (_groupId != null) return 'Không có bài trong nhóm này';
    switch (_filter) {
      case _PrayerFilter.all:
        return 'Thư viện đang trống';
      case _PrayerFilter.favorites:
        return 'Chưa có bài yêu thích';
      case _PrayerFilter.recent:
        return 'Chưa có bài đã đọc';
      case _PrayerFilter.personal:
        return 'Chưa có bài riêng';
    }
  }

  String _emptyMessage() {
    if (_query.trim().isNotEmpty) {
      return 'Thử từ khóa khác hoặc đổi nhóm, danh mục.';
    }
    final group = _groupById(_groupId);
    if (group != null) {
      return 'Nhóm “${group.label}” chưa có bài trong thư viện hiện tại. '
          'Bạn có thể viết bài riêng cho nhóm này.';
    }
    switch (_filter) {
      case _PrayerFilter.all:
        return 'Thêm bài văn khấn vào assets/data/prayers.json để hiển thị tại đây.';
      case _PrayerFilter.favorites:
        return 'Nhấn biểu tượng trái tim để lưu bài văn khấn yêu thích.';
      case _PrayerFilter.recent:
        return 'Các bài bạn đã đọc sẽ được ghi lại trên thiết bị.';
      case _PrayerFilter.personal:
        return 'Nhấn “Viết bài riêng” hoặc mở một bài và chọn sửa để lưu bản '
            'riêng trên thiết bị.';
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
    ref.invalidate(personalPrayerArticlesProvider);
  }

  Future<void> _openEditor({PrayerArticle? base}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => PrayerEditorScreen(base: base)),
    );
    ref.invalidate(personalPrayerArticlesProvider);
  }

  Future<void> _toggleFavorite(String articleId) async {
    await ref.read(prayerRepositoryProvider).toggleFavorite(articleId);
    ref.invalidate(prayerFavoritesProvider);
  }
}
