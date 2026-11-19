import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/location.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../navi/navi_actions.dart';
import '../detail/station_sheet.dart';
import 'candidate_card.dart';
import 'result_logic.dart';

/// 결과 화면: 현위치 → 목적지, 경로 옵션 탭 2개, 정렬·필터 칩, 후보 카드(SPEC 8.1).
/// 정렬·필터는 받은 목록을 앱에서만 다시 배열한다(서버 재호출 없음).
class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({super.key, required this.destination});
  final Place destination;

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  final int _nonce = DateTime.now().microsecondsSinceEpoch;
  String _priority = 'recommend';
  SortMode _sort = SortMode.netSaving;
  final Set<CandidateFilter> _filters = {};

  SearchKey _key(LatLng origin, UserSettings s) => (
        oLat: origin.lat,
        oLng: origin.lng,
        dLat: widget.destination.lat,
        dLng: widget.destination.lng,
        priority: _priority,
        fuel: s.fuel.api,
        liters: s.litersParam,
        amountKrw: s.amountParam,
        kmpl: s.kmpl,
        nonce: _nonce,
      );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final loc = ref.watch(locationProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.destination.name, overflow: TextOverflow.ellipsis)),
      body: loc.when(
        loading: () => const Padding(padding: EdgeInsets.all(16), child: CardSkeleton()),
        error: (_, _) => _NoLocation(onRetry: () => ref.invalidate(locationProvider)),
        data: (state) {
          if (!state.ok) return _NoLocation(status: state.status, onRetry: () => ref.invalidate(locationProvider));
          return _buildResult(state.position!, settings);
        },
      ),
    );
  }

  Widget _buildResult(LatLng origin, UserSettings settings) {
    final key = _key(origin, settings);
    final result = ref.watch(routeSearchProvider(key));
    final data = result.asData?.value;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.my_location, size: 18),
            const SizedBox(width: 6),
            const Text('현위치'),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward, size: 16)),
            Expanded(child: Text(widget.destination.name, overflow: TextOverflow.ellipsis)),
          ]),
          if (data?.route != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(routeSummary(data!.route!), style: Theme.of(context).textTheme.bodySmall),
            ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'recommend', label: Text('추천 경로')),
              ButtonSegment(value: 'distance', label: Text('최단 거리')),
            ],
            selected: {_priority},
            onSelectionChanged: (s) => setState(() => _priority = s.first),
          ),
        ]),
      ),
      if (data != null) _chips(),
      Expanded(
        child: result.when(
          loading: () => const SingleChildScrollView(padding: EdgeInsets.all(16), child: CardSkeleton()),
          error: (e, _) => ErrorRetry(
            message: e is Exception ? e.toString() : '결과를 불러오지 못했어요',
            onRetry: () => ref.invalidate(routeSearchProvider(key)),
          ),
          data: (d) => _list(d, settings),
        ),
      ),
    ]);
  }

  Widget _chips() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Wrap(spacing: 8, children: [
            for (final m in SortMode.values)
              ChoiceChip(label: Text(m.label), selected: _sort == m, onSelected: (_) => setState(() => _sort = m)),
            for (final f in CandidateFilter.values)
              FilterChip(
                label: Text(f.label),
                selected: _filters.contains(f),
                onSelected: (on) => setState(() => on ? _filters.add(f) : _filters.remove(f)),
              ),
          ]),
        ),
      );

  Widget _list(SearchResult d, UserSettings settings) {
    final now = DateTime.now();
    final best = bestStationId(d.candidates);
    final shown = sortCandidates(filterCandidates(d.candidates, _filters), _sort);
    final notice = d.sourceNotice.isEmpty ? defaultSourceNotice : d.sourceNotice;

    final children = <Widget>[];
    if (d.degraded != null) {
      children..add(InfoBanner(degradedBanner(d.degraded), icon: Icons.warning_amber_rounded))..add(const SizedBox(height: 12));
    }
    if (d.candidates.isEmpty) {
      children.add(const _Empty('경로상에 추천할 주유소가 없어요'));
    } else if (shown.isEmpty) {
      children.add(const _Empty('조건에 맞는 주유소가 없어요. 필터를 해제해 보세요'));
    } else {
      if (noMeaningfulGain(d.candidates)) {
        children..add(const InfoBanner('경로상 주유소 가격 차이가 크지 않아요'))..add(const SizedBox(height: 12));
      }
      for (final c in shown) {
        children.add(CandidateCard(
          key: ValueKey(c.stationId),
          candidate: c,
          now: now,
          navi: settings.navi,
          isBest: c.stationId == best,
          onTap: () => showStationSheet(context, candidate: c, destination: widget.destination),
          onLaunch: () => runNavi(context, ref, settings.navi,
              station: c, destination: widget.destination, viaStation: true),
          onOtherNavi: () => showOtherNaviSheet(context, ref,
              current: settings.navi, station: c, destination: widget.destination),
        ));
      }
    }
    children.add(SourceNotice(notice));
    return ListView(padding: const EdgeInsets.all(16), children: children);
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(vertical: 48), child: Center(child: Text(text, textAlign: TextAlign.center)));
}

/// 위치를 못 얻었을 때 안내(권한 거부, 위치 서비스 꺼짐, 오류).
class _NoLocation extends ConsumerWidget {
  const _NoLocation({this.status, required this.onRetry});
  final LocationStatus? status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.read(locationServiceProvider);
    return LocationHelp(
      status: status,
      onRequest: () async {
        await svc.request();
        onRetry();
      },
      onOpenSettings: svc.openSettings,
      onRetry: onRetry,
    );
  }
}

class LocationHelp extends StatelessWidget {
  const LocationHelp({super.key, this.status, required this.onRequest, required this.onOpenSettings, required this.onRetry});
  final LocationStatus? status;
  final VoidCallback onRequest;
  final VoidCallback onOpenSettings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final (message, label, action) = switch (status) {
      LocationStatus.denied => ('현재 위치를 알아야 경로상 주유소를 찾을 수 있어요', '위치 권한 허용', onRequest),
      LocationStatus.deniedForever => ('위치 권한이 꺼져 있어요. 설정에서 허용해 주세요', '설정 열기', onOpenSettings),
      LocationStatus.serviceOff => ('기기의 위치 서비스가 꺼져 있어요. 켠 뒤 다시 시도해 주세요', '다시 시도', onRetry),
      _ => ('현재 위치를 가져오지 못했어요', '다시 시도', onRetry),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.location_off_outlined, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          BigButton(label: label, onPressed: action),
        ]),
      ),
    );
  }
}
