import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design/tokens.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../result/result_screen.dart';

enum SearchPurpose { destination, home, work }

/// 목적지 검색: 300ms 디바운스 자동완성. 최근·즐겨찾기는 기기에만 저장(SPEC 8.1).
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.purpose = SearchPurpose.destination});
  final SearchPurpose purpose;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  static const debounce = Duration(milliseconds: 300);
  final _controller = TextEditingController();
  Timer? _timer;
  int _seq = 0;
  bool _loading = false;
  String? _error;
  String _query = '';
  List<Place>? _results;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _timer?.cancel();
    _seq++; // 대기 중에 도착하는 이전 검색어 응답은 무시한다
    final q = text.trim();
    if (q.isEmpty) {
      _seq++;
      setState(() {
        _results = null;
        _loading = false;
        _error = null;
      });
      return;
    }
    _timer = Timer(debounce, () => _search(q));
  }

  Future<void> _search(String q) async {
    final seq = ++_seq;
    _query = q;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final near = ref.read(locationProvider).asData?.value.position;
      final res = await ref.read(apiProvider).places(q, near: near);
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e is Exception ? e.toString() : '검색에 실패했어요';
        _results = null;
        _loading = false;
      });
    }
  }

  bool _picking = false;

  Future<void> _pick(Place p) async {
    if (_picking) return;
    _picking = true;
    try {
      await _doPick(p);
    } finally {
      _picking = false;
    }
  }

  Future<void> _doPick(Place p) async {
    final fav = ref.read(favoritesProvider.notifier);
    switch (widget.purpose) {
      case SearchPurpose.home:
        await fav.setHome(p);
        if (mounted) Navigator.of(context).pop();
      case SearchPurpose.work:
        await fav.setWork(p);
        if (mounted) Navigator.of(context).pop();
      case SearchPurpose.destination:
        await fav.addRecent(p);
        if (!mounted) return;
        ref.invalidate(locationProvider);
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ResultScreen(destination: p)));
    }
  }

  String get _title => switch (widget.purpose) {
        SearchPurpose.destination => '목적지 검색',
        SearchPurpose.home => '집 주소 설정',
        SearchPurpose.work => '회사 주소 설정',
      };

  @override
  Widget build(BuildContext context) {
    final fav = ref.watch(favoritesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: Column(children: [
        // 홈 검색창과 같은 모양(DESIGN 7.5): paperSunk 바탕, 반경 8, 높이 56. 테두리 없음.
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.s8, AppSpace.gutter, AppSpace.s8),
          child: SizedBox(
            height: AppSize.button,
            child: TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 100,
              style: AppText.body,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (v) {
                _timer?.cancel();
                if (v.trim().isNotEmpty) _search(v.trim());
              },
              // 홈 검색창과 같은 모양: 포커스 때도 테두리를 두지 않는다(커서와 키보드가 포커스를 알려 준다).
              decoration: const InputDecoration(
                focusedBorder: OutlineInputBorder(borderRadius: AppRadius.boxAll, borderSide: BorderSide.none),
                counterText: '',
                hintText: '장소·주소를 검색하세요',
                prefixIcon: Icon(Icons.search, size: 20, color: AppColors.inkSub),
              ),
            ),
          ),
        ),
        Expanded(child: _body(fav)),
      ]),
    );
  }

  Widget _body(Favorites fav) {
    final results = _results;
    // 이미 결과가 보이는 상태에서 더 입력하면 이전 결과를 둔 채 바꾼다(글자마다 깜빡이지 않게).
    if (_loading && results == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        child: CardSkeleton.placeRows(),
      );
    }
    if (_error != null) {
      return ErrorRetry(message: _error!, onRetry: () => _search(_query));
    }
    if (results != null) {
      if (results.isEmpty) return const ErrorRetry(message: '검색 결과가 없어요');
      return ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.s24),
        children: [for (var i = 0; i < results.length; i++) _tile(results[i], first: i == 0)],
      );
    }
    // 입력 전: 즐겨찾기와 최근. 종류를 구분하는 집·회사·최근만 아이콘을 둔다.
    final items = <Widget>[];
    if (widget.purpose == SearchPurpose.destination) {
      if (fav.home != null) items.add(_tile(fav.home!, icon: Icons.home_outlined, title: '집', first: items.isEmpty));
      if (fav.work != null) items.add(_tile(fav.work!, icon: Icons.work_outline, title: '회사', first: items.isEmpty));
    }
    if (fav.recents.isNotEmpty) {
      items.add(Padding(
        padding: EdgeInsets.only(top: items.isEmpty ? AppSpace.s12 : AppSpace.s24, bottom: AppSpace.s4),
        child: Text('최근 목적지', style: AppText.label.copyWith(color: AppColors.inkSub)),
      ));
      items.addAll([for (var i = 0; i < fav.recents.length; i++) _tile(fav.recents[i], icon: Icons.history, first: i == 0)]);
    }
    if (items.isEmpty) return const ErrorRetry(message: '가고 싶은 곳을 검색해 보세요');
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.s24),
      children: items,
    );
  }

  /// 한 행: 이름 800, 주소 `inkSub`, 행 사이 `line` 선(DESIGN 7.5). 최소 높이 56.
  Widget _tile(Place p, {IconData? icon, String? title, bool first = false}) => InkWell(
        onTap: () => _pick(p),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSize.button),
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
          decoration: BoxDecoration(border: first ? null : const Border(top: BorderSide(color: AppColors.line))),
          child: Row(children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: AppColors.inkSub),
              const SizedBox(width: AppSpace.s16),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title ?? p.name, style: AppText.bodyStrong),
                if ((title != null ? p.name : p.address).isNotEmpty)
                  Text(title != null ? p.name : p.address, style: AppText.label.copyWith(color: AppColors.inkSub)),
              ]),
            ),
          ]),
        ),
      );
}
