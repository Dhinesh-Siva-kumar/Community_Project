import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../core/network/dio_client.dart';
import '../../core/network/json_utils.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/app_avatar.dart';
import '../../core/widgets/async_section.dart';
import '../../core/widgets/network_image_box.dart';
import '../listings/domain/listing.dart';

/// One search hit, in a shape every result type fits.
class SearchHit {
  const SearchHit({required this.id, required this.title, this.subtitle, this.image, this.route, this.avatar = false});

  final String id, title;
  final String? subtitle, image;

  /// Where tapping goes (null = no detail page).
  final String? route;

  /// Show a round avatar (members) instead of a square image.
  final bool avatar;
}

typedef SearchResults = Map<String, List<SearchHit>>;

/// `GET /discovery/search?q&limit` — jobs, businesses, events, communities,
/// posts and (signed in) members, like the web search page.
class SearchRepository {
  SearchRepository(this._dio);

  final Dio _dio;

  static const types = ['posts', 'communities', 'jobs', 'businesses', 'events', 'members'];

  Future<SearchResults> search(String q) => guardApi(() async {
        final j = jsonObject((await _dio.get<Object?>('/discovery/search', queryParameters: {'q': q.trim(), 'limit': 20})).data);
        String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
        List<Map<String, dynamic>> list(String k) =>
            j[k] is List<dynamic> ? [for (final e in j[k] as List<dynamic>) if (e is Map<String, dynamic>) e] : const [];
        String place(Map<String, dynamic> m) => [s(m['city']), s(m['country'])].whereType<String>().join(', ');
        return {
          'posts': [
            for (final p in list('posts'))
              SearchHit(
                id: '${p['id']}',
                title: s(p['content']) ?? '',
                subtitle: [
                  if (p['community'] is Map<String, dynamic>) s((p['community'] as Map<String, dynamic>)['name']),
                  if (p['user'] is Map<String, dynamic>) s((p['user'] as Map<String, dynamic>)['displayName']),
                ].whereType<String>().join(' · '),
                image: s(p['image']),
                route: AppRoutes.postDetail('${p['id']}'),
              ),
          ],
          'communities': [
            for (final c in list('communities'))
              SearchHit(
                id: '${c['id']}',
                title: s(c['name']) ?? '',
                subtitle: [
                  '${c['memberCount'] ?? 0} ${tr('members')}',
                  s(c['categoryName']),
                  s(c['country']),
                ].whereType<String>().join(' · '),
                image: s(c['image']),
                route: AppRoutes.communityDetail('${c['id']}'),
              ),
          ],
          'jobs': [
            for (final x in list('jobs'))
              SearchHit(
                id: '${x['id']}',
                title: s(x['title']) ?? '',
                subtitle: [s(x['companyName']), s(x['jobType']), place(x)].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
                image: s(x['companyLogo']),
                route: AppRoutes.listingDetail(ListingKind.jobs, '${x['id']}'),
              ),
          ],
          'businesses': [
            for (final b in list('businesses'))
              SearchHit(
                id: '${b['id']}',
                title: s(b['name']) ?? '',
                subtitle: [
                  if (b['category'] is Map<String, dynamic>) s((b['category'] as Map<String, dynamic>)['name']),
                  place(b),
                ].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
                image: s(b['logo']),
                route: AppRoutes.listingDetail(ListingKind.business, '${b['id']}'),
              ),
          ],
          'events': [
            for (final e in list('events'))
              SearchHit(
                id: '${e['id']}',
                title: s(e['title']) ?? '',
                subtitle: [
                  if (parseServerDate(s(e['eventDate'])) case final d?) dayGroupLabel(d),
                  s(e['eventCategory']),
                  s(e['eventMode']),
                ].whereType<String>().join(' · '),
                image: s(e['coverImage']),
                route: AppRoutes.listingDetail(ListingKind.events, '${e['id']}'),
              ),
          ],
          'members': [
            for (final m in list('members'))
              SearchHit(
                id: '${m['id']}',
                title: s(m['displayName']) ?? s(m['userName']) ?? '',
                subtitle: ['@${m['userName']}', s(m['occupation']), place(m)].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
                image: s(m['avatar']),
                route: AppRoutes.memberProfile('${m['id']}'),
                avatar: true,
              ),
          ],
        };
      });
}

final searchRepositoryProvider = Provider<SearchRepository>((ref) => SearchRepository(ref.watch(dioProvider)));

class _SearchQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String q) => state = q.trim();
}

final _searchQueryProvider = NotifierProvider.autoDispose<_SearchQuery, String>(_SearchQuery.new);

final _searchResultsProvider = FutureProvider.autoDispose<SearchResults?>((ref) {
  final q = ref.watch(_searchQueryProvider);
  if (q.length < 2) return null;
  return ref.watch(searchRepositoryProvider).search(q);
});

/// Search everything: posts, communities, jobs, businesses, events, members.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _c = TextEditingController();
  Timer? _debounce;

  static const _labels = {
    'posts': 'Posts',
    'communities': 'Communities',
    'jobs': 'Jobs',
    'businesses': 'Businesses',
    'events': 'Events',
    'members': 'Members',
  };

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  Widget _hit(SearchHit h) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          onTap: h.route == null ? null : () => context.push(h.route!),
          leading: h.avatar
              ? AppAvatar(name: h.title, imagePath: h.image)
              : NetworkImageBox(path: h.image, width: 44, height: 44, borderRadius: BorderRadius.circular(10)),
          title: Text(h.title, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: h.subtitle == null || h.subtitle!.isEmpty ? null : Text(h.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(_searchResultsProvider);
    final r = results.value;
    final count = {for (final t in SearchRepository.types) t: r?[t]?.length ?? 0};
    final total = count.values.fold<int>(0, (a, b) => a + b);

    return DefaultTabController(
      length: SearchRepository.types.length + 1,
      child: Scaffold(
        appBar: AppBar(
          title: TextField(
            controller: _c,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) => ref.read(_searchQueryProvider.notifier).set(v),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () => ref.read(_searchQueryProvider.notifier).set(v));
            },
            decoration: InputDecoration(
              hintText: tr('Search Tamilya'),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
            ),
          ),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: '${tr('All')}${r == null ? '' : ' ($total)'}'),
              for (final t in SearchRepository.types) Tab(text: '${tr(_labels[t]!)}${r == null ? '' : ' (${count[t]})'}'),
            ],
          ),
        ),
        body: SafeArea(
          child: r == null
              ? (results.hasError
                  ? InlineError(message: AsyncSection.errorMessage(results.error), onRetry: () => ref.invalidate(_searchResultsProvider))
                  : results.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : EmptyHint(message: tr('Type at least 2 letters to search.'), icon: Icons.search))
              : TabBarView(children: [
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (total == 0) EmptyHint(message: tr('No results.'), icon: Icons.search_off),
                      for (final t in SearchRepository.types)
                        if (r[t]!.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 6),
                            child: Text(tr(_labels[t]!), style: Theme.of(context).textTheme.titleMedium),
                          ),
                          for (final h in r[t]!.take(3)) _hit(h),
                        ],
                    ],
                  ),
                  for (final t in SearchRepository.types)
                    r[t]!.isEmpty
                        ? EmptyHint(message: tr('No results.'), icon: Icons.search_off)
                        : ListView(padding: const EdgeInsets.all(16), children: [for (final h in r[t]!) _hit(h)]),
                ]),
        ),
      ),
    );
  }
}
