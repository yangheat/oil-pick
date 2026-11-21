"""앱 아이콘·스플래시 이미지를 `docs/design-refs/icon-a.svg`에서 만들어 플랫폼 폴더에 넣는다.

앱 의존성이 아니다. 다시 만들 때만 임시로 설치해 쓴다:
    pip install --target <임시폴더> pillow resvg-py
    PYTHONPATH=<임시폴더> python app/tool/make_brand_assets.py
(저장소 루트 = `docs/`를 포함한 폴더, 즉 이 파일 기준으로 ../../)
"""
import io
import pathlib
import re

import resvg_py
from PIL import Image, ImageDraw

APP = pathlib.Path(__file__).resolve().parents[1]
SRC = APP.parent / "docs" / "design-refs" / "icon-a.svg"
RES = APP / "android/app/src/main/res"
IOS = APP / "ios/Runner/Assets.xcassets"
PAPER = "#FFFFFF"

svg = SRC.read_text(encoding="utf-8")
bg_re = re.compile(r'\s*<rect width="1024" height="1024" fill="#[0-9A-Fa-f]{6}"/>')
assert bg_re.search(svg), "배경 rect를 찾지 못했다"
SHAPE_ONLY = bg_re.sub("", svg)  # 투명 바탕, mark 도형만


def render(s: str, px: int) -> Image.Image:
    data = resvg_py.svg_to_bytes(svg_string=s, width=px, height=px)
    return Image.open(io.BytesIO(bytes(data))).convert("RGBA")


def rounded(img: Image.Image, r: float = 0.22) -> Image.Image:
    n = img.size[0]
    m = Image.new("L", (n * 4, n * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, n * 4 - 1, n * 4 - 1], radius=int(n * 4 * r), fill=255)
    m = m.resize((n, n), Image.LANCZOS)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, mask=m)
    return out


def save(img: Image.Image, path: pathlib.Path, rgb: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    (img.convert("RGB") if rgb else img).save(path)


DENS = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

for d, k in DENS.items():
    # 적응형 전경(108dp), 투명 바탕
    save(render(SHAPE_ONLY, int(108 * k)), RES / f"mipmap-{d}/ic_launcher_foreground.png")
    # API 24~25용 기본 아이콘(48dp), 둥근 사각형
    save(rounded(render(svg, int(48 * k))), RES / f"mipmap-{d}/ic_launcher.png")
    # Android 12 이전 스플래시: paper 바탕 위 가운데에 놓는 도형(216dp 캔버스)
    save(render(SHAPE_ONLY, int(216 * k)), RES / f"drawable-{d}/launch_image.png")

# Android 12+ 스플래시 아이콘: 288dp 캔버스(지름 192dp 원 안에 들어가야 함), 밀도 무관
save(render(SHAPE_ONLY, 1152), RES / "drawable-nodpi/splash_icon.png")

# iOS 앱 아이콘: 알파·모서리 없는 정사각형(시스템이 모서리를 깎는다)
icon_dir = IOS / "AppIcon.appiconset"
for f in icon_dir.glob("Icon-App-*.png"):
    m = re.match(r"Icon-App-([\d.]+)x[\d.]+@(\d)x\.png", f.name)
    px = round(float(m.group(1)) * int(m.group(2)))
    save(render(svg, px), f, rgb=True)

# iOS 시작 화면 이미지(144pt 캔버스, 투명 바탕). 바탕색은 LaunchScreen.storyboard의 흰색(paper)
for name, k in (("LaunchImage.png", 1), ("LaunchImage@2x.png", 2), ("LaunchImage@3x.png", 3)):
    save(render(SHAPE_ONLY, 144 * k), IOS / "LaunchImage.imageset" / name)

print("brand assets written")
