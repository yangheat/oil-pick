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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.s8, AppSpace.gutter, AppSpace.s24),
          children: [
            // 홈에서 가장 넓은 요소(DESIGN 7.2): paperSunk 바탕, 반경 8, 높이 56.
            Semantics(
              button: true,
              label: '목적지 검색',
              excludeSemantics: true,
              child: Material(
                color: AppColors.paperSunk,
                borderRadius: AppRadius.boxAll,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openSearch(context),
                  child: Container(
                    height: AppSize.button,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
                    child: Row(children: [
                      const Icon(Icons.search, size: 20, color: AppColors.inkSub),
                      const SizedBox(width: AppSpace.s12),
                      Text('어디로 가세요?', style: AppText.body.copyWith(color: AppColors.inkSub)),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.s12),
            // 한 줄 가로 스크롤(칩이 최대 7개). 집·회사는 아이콘, 최근 목적지는 글자만.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _favChip(context, ref, '집', Icons.home_outlined, fav.home, SearchPurpose.home),
                const SizedBox(width: AppSpace.s8),
                _favChip(context, ref, '회사', Icons.work_outline, fav.work, SearchPurpose.work),
                for (final p in fav.recents) ...[
                  const SizedBox(width: AppSpace.s8),
                  ActionChip(label: Text(p.name), onPressed: () => _goTo(context, ref, p)),
                ],
              ]),
            ),
            const SizedBox(height: AppSpace.s32),
            Text('주변 3km 추천 TOP $nearbyLimit', style: AppText.title),
            const SizedBox(height: AppSpace.s4),
            if (loc.hasValue && !loc.requireValue.ok)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s8),
                child: _locationGuide(context, ref, loc.requireValue.status),
              )
            else
              nearby.when(
                loading: () => const CardSkeleton(count: 2, boxFirst: false, actions: false, ranked: true),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s8),
                  child: ErrorRetry(
                    inList: true,
                    message: e is Exception ? e.toString() : '주변 주유소를 불러오지 못했어요',
                    onRetry: () {
                      ref.invalidate(locationProvider);
                      ref.invalidate(nearbyProvider);
                    },
                  ),
                ),
                data: (d) => d == null ? const SizedBox.shrink() : _nearbyList(context, d, settings, loc.value?.position),
              ),
          ],
        ),
      ),
    );
  }

  Widget _favChip(BuildContext context, WidgetRef ref, String label, IconData icon, Place? place, SearchPurpose purpose) {
    return GestureDetector(
      onLongPress: place == null ? null : () => _openSearch(context, purpose),
      child: ActionChip(
        avatar: Icon(icon, size: 20),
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

  Widget _nearbyList(BuildContext context, SearchResult d, UserSettings settings, LatLng? from) {
    final now = DateTime.now();
    final best = bestStationId(d.candidates);
    final top = d.candidates.take(nearbyLimit).toList();
    final notice = d.sourceNotice.isEmpty ? defaultSourceNotice : d.sourceNotice;
    if (top.isEmpty) {
      // 8.2 형식: 왼쪽 정렬 문장.
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s24),
        child: Text('주변 3km에 주유소가 없어요', style: AppText.title),
      );
    }
    return Column(children: [
      for (final (i, c) in top.indexed)
        CandidateCard(
          candidate: c,
          topLine: i > 0,
          rank: i + 1,
          from: from,
          now: now,
          navi: settings.navi,
          isBest: c.stationId == best,
          showActions: false,
          onTap: () => showStationSheet(context, candidate: c, destination: null, from: from),
        ),
      SourceNotice(notice),
    ]);
  }
}
