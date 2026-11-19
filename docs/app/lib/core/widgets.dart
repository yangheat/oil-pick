import 'package:material_ui/material_ui.dart';

/// 주요 버튼 최소 높이 56dp(SPEC 8.1 공통).
const kButtonHeight = 56.0;

class BigButton extends StatelessWidget {
  const BigButton({super.key, required this.label, required this.onPressed, this.outlined = false});
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final size = const Size.fromHeight(kButtonHeight);
    final child = Text(label, textAlign: TextAlign.center);
    return outlined
        ? OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: size), onPressed: onPressed, child: child)
        : FilledButton(style: FilledButton.styleFrom(minimumSize: size), onPressed: onPressed, child: child);
  }
}

class InfoBanner extends StatelessWidget {
  const InfoBanner(this.text, {super.key, this.icon = Icons.info_outline});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(icon, color: cs.onSecondaryContainer),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(color: cs.onSecondaryContainer))),
      ]),
    );
  }
}

/// 오피넷 출처 문구(결과 화면 하단 등).
class SourceNotice extends StatelessWidget {
  const SourceNotice(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
      );
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            BigButton(label: '다시 시도', onPressed: onRetry),
          ]),
        ),
      );
}

/// 로딩 스켈레톤(카드 모양 자리표시).
class CardSkeleton extends StatelessWidget {
  const CardSkeleton({super.key, this.count = 3});
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget bar(double w, double h) =>
        Container(width: w, height: h, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)));
    return Column(
      key: const ValueKey('skeleton'),
      children: [
        for (var i = 0; i < count; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                bar(160, 18),
                const SizedBox(height: 10),
                bar(240, 14),
                const SizedBox(height: 8),
                bar(200, 14),
                const SizedBox(height: 16),
                bar(double.infinity, 40),
              ]),
            ),
          ),
      ],
    );
  }
}

/// 내비 실행은 M4에서 연결한다. 그 전까지 버튼만 두고 안내를 보여준다.
void showNaviPending(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('내비 실행은 아직 연결되지 않았어요')));
}

/// 라디오 선택 목록. 한 값만 고른다.
class ChoiceTiles<T> extends StatelessWidget {
  const ChoiceTiles({
    super.key,
    required this.values,
    required this.selected,
    required this.title,
    required this.onChanged,
    this.subtitle,
  });
  final List<T> values;
  final T selected;
  final String Function(T) title;
  final String? Function(T)? subtitle;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => RadioGroup<T>(
        groupValue: selected,
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
        child: Column(children: [
          for (final v in values)
            RadioListTile<T>(
              value: v,
              title: Text(title(v)),
              subtitle: subtitle?.call(v) == null ? null : Text(subtitle!(v)!),
            ),
        ]),
      );
}
