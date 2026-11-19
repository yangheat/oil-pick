import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 100,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: (v) {
              _timer?.cancel();
              if (v.trim().isNotEmpty) _search(v.trim());
            },
            decoration: const InputDecoration(
              counterText: '',
              hintText: '장소·주소를 검색하세요',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(child: _body(fav)),
      ]),
    );
  }

  Widget _body(Favorites fav) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)));
    }
    final results = _results;
    if (results != null) {
      if (results.isEmpty) return const Center(child: Text('검색 결과가 없어요'));
      return ListView(children: [for (final p in results) _tile(p)]);
    }
    // 입력 전: 즐겨찾기와 최근
    final items = <Widget>[];
    if (widget.purpose == SearchPurpose.destination) {
      if (fav.home != null) items.add(_tile(fav.home!, icon: Icons.home_outlined, title: '집'));
      if (fav.work != null) items.add(_tile(fav.work!, icon: Icons.work_outline, title: '회사'));
    }
    if (fav.recents.isNotEmpty) {
      items.add(const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('최근 목적지')));
      items.addAll([for (final p in fav.recents) _tile(p, icon: Icons.history)]);
    }
    if (items.isEmpty) return const Center(child: Text('가고 싶은 곳을 검색해 보세요'));
    return ListView(children: items);
  }

  Widget _tile(Place p, {IconData icon = Icons.place_outlined, String? title}) => ListTile(
        minTileHeight: 56,
        leading: Icon(icon),
        title: Text(title ?? p.name),
        subtitle: Text(title != null ? p.name : p.address),
        onTap: () => _pick(p),
      );
}
