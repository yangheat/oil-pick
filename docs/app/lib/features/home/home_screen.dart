import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/design/tokens.dart';
import '../../core/location.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../detail/station_sheet.dart';
import '../result/candidate_card.dart';
import '../result/result_logic.dart';
import '../result/result_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';

/// 홈: 목적지 검색창, 즐겨찾기 칩, 주변 3km 추천 TOP 5(SPEC 8.1).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const nearbyLimit = 5;

  void _openSearch(BuildContext context, [SearchPurpose purpose = SearchPurpose.destination]) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SearchScreen(purpose: purpose)));
  }

  void _goTo(BuildContext context, WidgetRef ref, Place p) {
    ref.invalidate(locationProvider); // 이동했을 수 있으니 현위치를 새로 읽는다
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ResultScreen(destination: p)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fav = ref.watch(favoritesProvider);
    final nearby = ref.watch(nearbyProvider);
    final loc = ref.watch(locationProvider);
    final settings = ref.watch(settingsProvider);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('주유픽'),
        actions: [
          IconButton(
            tooltip: '설정',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(locationProvider);
          ref.invalidate(nearbyProvider);
          await ref.read(nearbyProvider.future).catchError((_) => null);
        },
        child: ListView(padding: const EdgeInsets.all(16), children: [
          InkWell(
            onTap: () => _openSearch(context),
            borderRadius: AppRadius.boxAll,
            child: Container(
              height: kButtonHeight,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: AppRadius.boxAll,
              ),
              child: const Row(children: [Icon(Icons.search), SizedBox(width: 12), Text('어디로 가세요?')]),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 4, children: [
            _favChip(context, ref, '집', Icons.home_outlined, fav.home, SearchPurpose.home),
            _favChip(context, ref, '회사', Icons.work_outline, fav.work, SearchPurpose.work),
            for (final p in fav.recents)
              ActionChip(
                avatar: const Icon(Icons.history, size: 18),
                label: Text(p.name, overflow: TextOverflow.ellipsis),
                onPressed: () => _goTo(context, ref, p),
              ),
          ]),
          const SizedBox(height: 24),
          Text('주변 3km 추천 TOP $nearbyLimit', style: t.titleMedium),
          const SizedBox(height: 12),
          if (loc.hasValue && !loc.requireValue.ok)
            _locationGuide(context, ref, loc.requireValue.status)
          else
            nearby.when(
              loading: () => const CardSkeleton(count: 2, boxFirst: false, actions: false),
              error: (e, _) => ErrorRetry(
                message: e is Exception ? e.toString() : '주변 주유소를 불러오지 못했어요',
                onRetry: () {
                  ref.invalidate(locationProvider);
                  ref.invalidate(nearbyProvider);
                },
              ),
              data: (d) => d == null ? const SizedBox.shrink() : _nearbyList(context, d, settings),
            ),
        ]),
      ),
    );
  }

  Widget _favChip(BuildContext context, WidgetRef ref, String label, IconData icon, Place? place, SearchPurpose purpose) {
    return GestureDetector(
      onLongPress: place == null ? null : () => _openSearch(context, purpose),
      child: ActionChip(
        avatar: Icon(icon, size: 18),
        label: Text(place == null ? '$label 설정' : label),
        onPressed: () => place == null ? _openSearch(context, purpose) : _goTo(context, ref, place),
      ),
    );
  }

  Widget _locationGuide(BuildContext context, WidgetRef ref, LocationStatus status) {
    final svc = ref.read(locationServiceProvider);
    return LocationHelp(
      status: status,
      onRequest: () async {
        await svc.request();
        ref.invalidate(locationProvider);
      },
      onOpenSettings: svc.openSettings,
      onRetry: () => ref.invalidate(locationProvider),
    );
  }

  Widget _nearbyList(BuildContext context, SearchResult d, UserSettings settings) {
    final now = DateTime.now();
    final best = bestStationId(d.candidates);
    final top = d.candidates.take(nearbyLimit).toList();
    final notice = d.sourceNotice.isEmpty ? defaultSourceNotice : d.sourceNotice;
    if (top.isEmpty) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 32), child: Center(child: Text('주변 3km에 주유소가 없어요')));
    }
    return Column(children: [
      for (final (i, c) in top.indexed)
        CandidateCard(
          candidate: c,
          topLine: i > 0,
          now: now,
          navi: settings.navi,
          isBest: c.stationId == best,
          showActions: false,
          onTap: () => showStationSheet(context, candidate: c, destination: null),
        ),
      SourceNotice(notice),
    ]);
  }
}
