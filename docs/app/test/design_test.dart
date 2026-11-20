import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oilpick/core/design/theme.dart';
import 'package:oilpick/core/design/tokens.dart';

/// WCAG 상대 휘도 기반 명도 대비(DESIGN 10장).
double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('색 대비(DESIGN 5.1·10장)', () {
    // 글자는 4.5:1 이상. 큰 숫자(gain)는 3:1이면 되지만 같은 기준으로 확인한다.
    final textPairs = <String, (Color, Color)>{
      'ink / paper (본문)': (AppColors.ink, AppColors.paper),
      'ink / paperSunk (검색창·입력칸)': (AppColors.ink, AppColors.paperSunk),
      'inkSub / paper (보조 설명)': (AppColors.inkSub, AppColors.paper),
      'inkSub / paperSunk (입력칸 안내)': (AppColors.inkSub, AppColors.paperSunk),
      'gain / paper (절약 금액)': (AppColors.gain, AppColors.paper),
      'warn / paper (안내·오류 문장)': (AppColors.warn, AppColors.paper),
      'paper / ink (주 버튼 글자)': (AppColors.paper, AppColors.ink),
      'ink / mark ("최적 가성비" 딱지 글자)': (AppColors.ink, AppColors.mark),
    };
    textPairs.forEach((name, p) {
      test(name, () {
        final r = contrast(p.$1, p.$2);
        expect(r, greaterThanOrEqualTo(4.5), reason: '$name = ${r.toStringAsFixed(2)}:1');
      });
    });

    test('비텍스트: ink 테두리/밑줄은 paper에서 3:1 이상, mark 바탕은 paper에서 구분된다', () {
      expect(contrast(AppColors.ink, AppColors.paper), greaterThanOrEqualTo(3));
      expect(contrast(AppColors.mark, AppColors.paper), greaterThan(1.3));
    });

    test('mark는 글자색으로 쓰이지 않는다(흰 바탕에서 4.5:1 미만이어야 하는 값임을 확인)', () {
      expect(contrast(AppColors.mark, AppColors.paper), lessThan(4.5));
    });
  });

  group('테마(DESIGN 5·10장)', () {
    final theme = buildAppTheme();

    test('라이트 테마, 번들 글꼴, fromSeed 아님', () {
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme.primary, AppColors.ink);
      expect(theme.colorScheme.surface, AppColors.paper);
      expect(theme.textTheme.bodyMedium?.fontFamily, AppFont.family);
    });

    test('글꼴은 400과 800 두 굵기만 쓴다', () {
      final weights = {
        for (final s in [
          AppText.figureXL, AppText.figureL, AppText.question, AppText.title,
          AppText.body, AppText.bodyStrong, AppText.label, AppText.labelStrong, AppText.caption,
        ])
          s.fontWeight,
      };
      expect(weights, {AppFont.regular, AppFont.heavy});
    });

    test('모든 글자 스타일이 고정폭 숫자를 켠다', () {
      for (final s in [AppText.figureXL, AppText.figureL, AppText.body, AppText.label, AppText.caption]) {
        expect(s.fontFeatures, contains(const FontFeature.tabularFigures()));
      }
    });

    test('주 버튼 56, 글자 버튼 48, 카드·시트에 그림자 없음', () {
      expect(theme.filledButtonTheme.style!.minimumSize!.resolve({})!.height, AppSize.button);
      expect(theme.outlinedButtonTheme.style!.minimumSize!.resolve({})!.height, AppSize.button);
      expect(theme.textButtonTheme.style!.minimumSize!.resolve({})!.height, AppSize.touch);
      expect(theme.cardTheme.elevation, 0);
      expect(theme.bottomSheetTheme.elevation, 0);
    });

    test('글자 크기는 5.2의 단계만 쓴다', () {
      final sizes = {
        AppText.figureXL.fontSize, AppText.figureL.fontSize, AppText.question.fontSize, AppText.title.fontSize,
        AppText.body.fontSize, AppText.label.fontSize, AppText.caption.fontSize,
      };
      expect(sizes, {40.0, 24.0, 28.0, 20.0, 16.0, 14.0, 12.0});
    });
  });

  test('앱은 다크 모드를 지원하지 않고 라이트로 고정한다', () {
    final src = File('lib/app.dart').readAsStringSync();
    expect(src, contains('themeMode: ThemeMode.light'));
    expect(src, isNot(contains('darkTheme')));
  });

  test('글꼴 파일과 OFL 라이선스가 번들에 들어 있다', () {
    for (final f in ['WantedSans-Regular.ttf', 'WantedSans-ExtraBold.ttf', 'OFL.txt']) {
      expect(File('assets/fonts/$f').existsSync(), isTrue, reason: f);
    }
    final pub = File('pubspec.yaml').readAsStringSync();
    expect(pub, contains('assets/fonts/WantedSans-Regular.ttf'));
    expect(pub, contains('assets/fonts/WantedSans-ExtraBold.ttf'));
    expect(pub, contains('assets/fonts/OFL.txt'));
  });

  // 테스트 환경은 기본으로 번들 글꼴을 읽지 않고 모든 글자를 같은 폭의 대체 글꼴로 그린다.
  // 실제 글꼴 파일을 직접 읽어 고정폭 숫자를 확인한다.
  test('Flutter에서 고정폭 숫자가 동작한다(1111과 0000의 폭이 같다)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader(AppFont.family);
    for (final f in ['WantedSans-Regular.ttf', 'WantedSans-ExtraBold.ttf']) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(bytes.buffer.asByteData()));
    }
    await loader.load();

    double width(String text, TextStyle style) {
      final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
      return tp.width;
    }

    for (final style in [AppText.body, AppText.bodyStrong, AppText.figureXL]) {
      expect(width('1111', style), closeTo(width('0000', style), 0.01));
      expect(width('1,111원', style), closeTo(width('8,888원', style), 0.01));
    }
    // 고정폭을 끄면 폭이 달라져야 한다(번들 글꼴이 실제로 쓰였다는 증거).
    final off = AppText.body.copyWith(fontFeatures: const []);
    expect(width('1111', off), isNot(closeTo(width('0000', off), 0.01)));
  });

  // 화면 코드가 토큰을 건너뛰지 못하게 한다(DESIGN 11.3).
  test('lib/features/ 아래에 색·글자 크기·반경 직접 값이 없다', () {
    final banned = {
      'Color(0x': RegExp(r'Color\(\s*0x'),
      'fontSize:': RegExp(r'fontSize\s*:'),
      'BorderRadius.circular(': RegExp(r'BorderRadius\.circular\('),
    };
    final hits = <String>[];
    for (final e in Directory('lib/features').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final lines = e.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final code = lines[i].split('//').first;
        banned.forEach((name, re) {
          if (re.hasMatch(code)) hits.add('${e.path}:${i + 1} $name');
        });
      }
    }
    expect(hits, isEmpty, reason: '직접 값은 lib/core/design/tokens.dart를 거쳐야 한다:\n${hits.join('\n')}');
  });
}
