import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/design/tokens.dart';
import '../../core/location.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../navi/navi_actions.dart';
import '../detail/station_sheet.dart';
import 'candidate_card.dart';
import 'result_logic.dart';

/// 결과 화면(SPEC 8.1, DESIGN 7.1): 제목 자리에 현위치 → 목적지, 경로 요약, 경로 옵션 밑줄 탭 2개,
/// 정렬 글자 줄, 후보 목록. 정렬은 받은 목록을 앱에서만 다시 배열한다(서버 재호출 없음).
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

  static const _priorities = {'recommend': '추천 경로', 'distance': '최단 거리'};
  static const _listPadding = EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.s8, AppSpace.gutter, AppSpace.s16);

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
      appBar: AppBar(
        titleSpacing: 0,
        // 바로 아래 경로 요약과 한 덩어리로 보이게 기본(56)보다 낮춘다. 뒤로 버튼의 터치 영역 48은 그대로.
        toolbarHeight: AppSize.touch,
        // 목적지 이름은 여기 한 번만 쓴다(DESIGN 7.1). 화살표는 "현위치 → 목적지" 표시(5.5).
        title: Row(children: [
          const Text('현위치'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.s4),
            child: Icon(Icons.arrow_forward, size: 20),
          ),
          Flexible(child: Text(widget.destination.name, overflow: TextOverflow.ellipsis)),
        ]),
      ),
      body: loc.when(
        loading: () => _frame(null, loading: true),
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
    return result.when(
      loading: () => _frame(null, loading: true),
      error: (e, _) => _frame(
        null,
        child: ErrorRetry(
          message: e is Exception ? e.toString() : '결과를 불러오지 못했어요',
          onRetry: () => ref.invalidate(routeSearchProvider(key)),
        ),
      ),
      data: (d) => _frame(d, child: _list(d, settings)),
    );
  }

  /// 상단(경로 요약·탭·정렬)은 로딩·오류 중에도 같은 자리에 둔다. 결과가 올 때 화면이 밀리지 않는다(8.1).
  Widget _frame(SearchResult? d, {bool loading = false, Widget? child}) {
    final route = d?.route;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        // 제목 글자(뒤로 버튼 다음)와 왼쪽을 맞춘다.
        padding: const EdgeInsets.fromLTRB(kToolbarHeight, 0, AppSpace.gutter, 0),
        child: Text(route == null ? '' : routeSummary(route), style: AppText.caption.copyWith(color: AppColors.inkSub)),
      ),
      const SizedBox(height: AppSpace.s8),
      UnderlineTabs<String>(
        values: _priorities.keys.toList(),
        selected: _priority,
        label: (v) => _priorities[v]!,
        onChanged: (v) => setState(() => _priority = v),
        divider: true,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
      ),
      UnderlineTabs<SortMode>(
        values: SortMode.values,
        selected: _sort,
        label: (m) => m.label,
        onChanged: (m) => setState(() => _sort = m),
        small: true,
        enabled: d != null && d.candidates.isNotEmpty,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
      ),
      Expanded(
        child: loading
            ? const SingleChildScrollView(padding: _listPadding, child: CardSkeleton())
            : child ?? const SizedBox.shrink(),
      ),
    ]);
  }

  Widget _list(SearchResult d, UserSettings settings) {
    final now = DateTime.now();
    final best = bestStationId(d.candidates);
    final shown = sortCandidates(d.candidates, _sort);
    final notice = d.sourceNotice.isEmpty ? defaultSourceNotice : d.sourceNotice;
    final banner = d.degraded == null
        ? null
        : Padding(padding: const EdgeInsets.only(bottom: AppSpace.s16), child: InfoBanner(degradedBanner(d.degraded)));

    if (d.candidates.isEmpty) {
      // 빈 결과(8.2): 아이콘 없이 왼쪽 정렬 제목. 출처 문구는 그대로 둔다.
      return ListView(padding: _listPadding, children: [
        ?banner,
        const SizedBox(height: AppSpace.s48),
        Text('경로상에 추천할 주유소가 없어요', style: AppText.title),
        const SizedBox(height: AppSpace.s48),
        SourceNotice(notice),
      ]);
    }

    // 1위 상자는 추천순일 때만. 다른 정렬에서는 같은 후보도 행 모양이고 딱지만 따라간다(7.1).
    final boxedId = _sort == SortMode.netSaving ? best : null;
    // 등장 순번: 배너와 맨 위 후보가 0번, 나머지 후보가 차례로, 출처는 마지막 후보와 같이(8.3 "1위가 먼저").
    final items = <(int, Widget)>[
      if (banner != null) (0, banner),
      for (var i = 0; i < shown.length; i++)
        (i, CandidateCard(
          key: ValueKey(shown[i].stationId),
          candidate: shown[i],
          now: now,
          navi: settings.navi,
          isBest: shown[i].stationId == best,
          boxed: shown[i].stationId == boxedId,
          // 채워진 먹색 버튼은 화면 맨 위 후보 하나만(7.1).
          primaryFilled: i == 0,
          topLine: i > 0 && shown[i - 1].stationId != boxedId,
          onTap: () => showStationSheet(context, candidate: shown[i], destination: widget.destination),
          onLaunch: () => runNavi(context, ref, settings.navi,
              station: shown[i], destination: widget.destination, viaStation: true),
          onOtherNavi: () => showOtherNaviSheet(context, ref,
              current: settings.navi, station: shown[i], destination: widget.destination),
        )),
      (shown.length - 1, SourceNotice(notice)),
    ];
    return _Reveal(
      result: d,
      builder: (reveal) => ListView(
        padding: _listPadding,
        children: [for (final (order, item) in items) reveal(order, item)],
      ),
    );
  }
}

/// 결과가 나타나는 순간 한 번만 쓰는 모션(DESIGN 8.3): 맨 위 후보가 먼저, 나머지가 40ms 간격으로
/// 아래에서 8만큼 올라오며 나타난다(각 200ms, 감속 곡선). 숫자 카운트업은 없다.
/// 정렬을 바꿀 때는 다시 재생하지 않는다(새 응답일 때만). 모션 줄이기 설정이면 끝난 상태로 그린다.
class _Reveal extends StatefulWidget {
  const _Reveal({required this.result, required this.builder});

  final SearchResult result;
  final Widget Function(Widget Function(int index, Widget child) reveal) builder;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  static const _each = 200;
  static const _gap = 40;

  /// 처음 몇 개만 차례로 띄우고, 그 뒤는 마지막 것과 같이 나타난다(화면 밖 항목을 기다리지 않는다).
  static const _maxSteps = 5;

  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _each + _gap * _maxSteps));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _play();
    }
  }

  @override
  void didUpdateWidget(_Reveal old) {
    super.didUpdateWidget(old);
    if (!identical(old.result, widget.result)) _play();
  }

  void _play() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _reveal(int index, Widget child) {
    final total = _c.duration!.inMilliseconds;
    final start = index.clamp(0, _maxSteps) * _gap / total;
    final t = CurvedAnimation(parent: _c, curve: Interval(start, start + _each / total, curve: Curves.decelerate));
    return AnimatedBuilder(
      animation: t,
      child: child,
      builder: (context, child) => Opacity(
        opacity: t.value,
        child: Transform.translate(offset: Offset(0, AppSpace.s8 * (1 - t.value)), child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(_reveal);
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
    // 8.2 형식: 아이콘 없이 왼쪽 정렬, 화면 위에서 1/3쯤. 목록 안(높이 제한 없음)에서는 위 여백 없이.
    return LayoutBuilder(
      builder: (context, box) => Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            box.maxHeight.isFinite ? AppSpace.gutter : 0,
            box.maxHeight.isFinite ? box.maxHeight / 4 : 0,
            box.maxHeight.isFinite ? AppSpace.gutter : 0,
            AppSpace.s24,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(message, style: AppText.title),
            const SizedBox(height: AppSpace.s24),
            BigButton(label: label, onPressed: action),
          ]),
        ),
      ),
    );
  }
}
