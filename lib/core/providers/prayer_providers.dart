import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/prayer_library/data/prayer_library.dart';
import '../../features/prayer_library/data/prayer_repository.dart';
import '../../features/prayer_library/domain/prayer_article.dart';
import 'core_providers.dart';

final prayerRepositoryProvider = Provider<PrayerRepository>((ref) {
  return PrayerRepository(ref.watch(appDatabaseProvider));
});

final prayerLibraryProvider = FutureProvider<List<PrayerArticle>>((ref) async {
  return PrayerLibrary.load();
});

final prayerFavoritesProvider = FutureProvider<Set<String>>((ref) async {
  return ref.watch(prayerRepositoryProvider).favoriteIds();
});

final prayerRecentProvider = FutureProvider<List<String>>((ref) async {
  return ref.watch(prayerRepositoryProvider).recentArticleIds(limit: 12);
});

final personalPrayerArticlesProvider = FutureProvider<List<PrayerArticle>>((
  ref,
) async {
  return ref.watch(prayerRepositoryProvider).personalArticles();
});
