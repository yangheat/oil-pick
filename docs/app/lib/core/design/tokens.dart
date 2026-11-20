import 'package:material_ui/material_ui.dart';

/// 디자인 토큰. 색·글자·간격·반경 값은 이 파일에만 둔다(DESIGN.md 5장).
/// 화면 코드(`lib/features/`)에서 `Color(0x…)`·`fontSize:`·`BorderRadius.circular(`를 직접 쓰면
/// `test/design_test.dart`가 실패한다.

/// 5.1 색. 값은 실기기에서 본 뒤 조정할 수 있지만 대비 기준(10장)은 지킨다.
abstract final class AppColors {
  /// 본문, 숫자, 주 버튼 바탕.
  static const ink = Color(0xFF14171A);

  /// 보조 설명, 갱신 시각.
  static const inkSub = Color(0xFF5B6168);

  /// 화면 바탕.
  static const paper = Color(0xFFFFFFFF);

  /// 검색창, 스켈레톤, 입력칸 바탕.
  static const paperSunk = Color(0xFFF2F3F0);

  /// 행 구분선, 테두리.
  static const line = Color(0xFFDFE1DC);

  /// 절약 금액(양수일 때만). 결과 화면에는 절약 금액이 없어 현재 쓰는 곳이 없다(DECISIONS 2026-11-21 D2).
  static const gain = Color(0xFF0B7A43);

  /// "최적 가성비" 표시 한 곳. 바탕·굵은 선으로만 쓰고 글자색으로 쓰지 않는다.
  static const mark = Color(0xFFFFC400);

  /// `degraded` 안내, 오류 문장.
  static const warn = Color(0xFF8A5A00);
}

/// 5.3 간격. 4의 배수만 쓴다.
abstract final class AppSpace {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s48 = 48;

  /// 화면 좌우 여백.
  static const double gutter = 20;
}

/// 5.4 반경·선·높이.
abstract final class AppRadius {
  /// 버튼, 입력칸, 칩, 1위 후보 상자.
  static const double box = 8;

  /// 바텀시트 위쪽 모서리.
  static const double sheet = 20;

  static const boxAll = BorderRadius.all(Radius.circular(box));
  static const sheetTop = BorderRadius.vertical(top: Radius.circular(sheet));
}

abstract final class AppStroke {
  static const double thin = 1;

  /// 1위 후보 상자, 선택된 행, 선택된 탭 밑줄.
  static const double strong = 2;
}

/// 주요 버튼 최소 높이 56dp(SPEC 8.1 공통), 터치 영역 최소 48dp(DESIGN 10장).
abstract final class AppSize {
  static const double button = 56;
  static const double touch = 48;
}

/// 5.2 글꼴. 앱에 번들한 Wanted Sans(Regular 400, ExtraBold 800)만 쓴다.
abstract final class AppFont {
  static const family = 'WantedSans';
  static const regular = FontWeight.w400;
  static const heavy = FontWeight.w800;

  /// 숫자는 모두 고정폭 숫자로 쓴다. 목록에서 가격 자릿수가 세로로 맞아야 한다.
  static const tabular = [FontFeature.tabularFigures()];
}

/// 5.2 글자 크기 여섯 단계 + 온보딩 질문(28/800, 온보딩에서만).
abstract final class AppText {
  static const _base = TextStyle(
    fontFamily: AppFont.family,
    color: AppColors.ink,
    fontFeatures: AppFont.tabular,
    height: 1.3,
    letterSpacing: 0,
  );

  /// 1위 후보의 가격(DESIGN 6.1. 절약 금액은 SPEC 8.1에 따라 화면에 쓰지 않는다).
  static final figureXL = _base.copyWith(fontSize: 40, fontWeight: AppFont.heavy, height: 1.1);

  /// 목록 행의 가격, 상세 시트의 가격.
  static final figureL = _base.copyWith(fontSize: 24, fontWeight: AppFont.heavy, height: 1.15);

  /// 온보딩 질문(7.4).
  static final question = _base.copyWith(fontSize: 28, fontWeight: AppFont.heavy, height: 1.25);

  /// 화면 제목, 온보딩 이외의 질문.
  static final title = _base.copyWith(fontSize: 20, fontWeight: AppFont.heavy, height: 1.25);

  /// 본문.
  static final body = _base.copyWith(fontSize: 16, fontWeight: AppFont.regular);

  /// 본문 크기의 굵은 글자(주유소명, 버튼 글자).
  static final bodyStrong = body.copyWith(fontWeight: AppFont.heavy);

  /// 버튼 외 보조 문장, 칩.
  static final label = _base.copyWith(fontSize: 14, fontWeight: AppFont.regular);

  static final labelStrong = label.copyWith(fontWeight: AppFont.heavy);

  /// 갱신 시각, 출처 문구.
  static final caption = _base.copyWith(fontSize: 12, fontWeight: AppFont.regular);
}
