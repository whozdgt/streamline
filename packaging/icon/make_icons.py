"""Renders every icon file the app uses from icon.py: Android, Windows, iPhone/iPad/Mac, Linux, the website and the
Play Store listing.

Needs Python 3 with cairosvg and Pillow (pip install cairosvg pillow).
Run from anywhere:  python3 packaging/icon/make_icons.py
"""
import io
import os
import sys

import cairosvg
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import icon  # noqa: E402

# Android's layered icon shows the middle two thirds of each layer: at 0.70 the S is a little larger than in the logo,
# and well inside the part every launcher's mask leaves visible.
ADAPTIVE_SCALE = 0.70
LEGACY = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ADAPTIVE = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
DESKTOP = (48, 64, 128, 256, 512)
ICO = (16, 24, 32, 48, 64, 128, 256)


def png(svg_text, size, transparent=False):
    img = Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg_text.encode(), output_width=size, output_height=size)))
    return img.convert("RGBA" if transparent else "RGB")


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


def circle(img):
    img = img.convert("RGBA")
    big = Image.new("L", (img.width * 4, img.height * 4), 0)
    ImageDraw.Draw(big).ellipse((0, 0, big.width - 1, big.height - 1), fill=255)
    img.putalpha(big.resize(img.size, Image.LANCZOS))
    return img


def main():
    res = os.path.join(ROOT, "android", "res")
    full = icon.svg("full")
    for d, size in LEGACY.items():
        save(png(full, size), f"{res}/mipmap-{d}/ic_launcher.png")
        save(circle(png(full, size)), f"{res}/mipmap-{d}/ic_launcher_round.png")
    for d, size in ADAPTIVE.items():
        save(png(icon.svg("background", 2 / 3), size), f"{res}/mipmap-{d}/ic_launcher_background.png")
        save(png(icon.svg("foreground", ADAPTIVE_SCALE), size, True), f"{res}/mipmap-{d}/ic_launcher_foreground.png")
        save(png(icon.svg("mono", ADAPTIVE_SCALE), size, True), f"{res}/mipmap-{d}/ic_launcher_monochrome.png")
    for size in DESKTOP:
        save(png(full, size), os.path.join(ROOT, "packaging", "icons", f"musicplayer-{size}.png"))
    big = png(full, 1024)
    big.save(os.path.join(ROOT, "packaging", "windows", "musicplayer.ico"), sizes=[(s, s) for s in ICO])
    save(big, os.path.join(ROOT, "packaging", "ios", "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png"))
    save(png(full, 512), os.path.join(ROOT, "packaging", "icon-512.png"))
    save(png(full, 512), os.path.join(ROOT, "packaging", "store", "play-icon-512.png"))
    save(png(full, 128), os.path.join(ROOT, "docs", "icon.png"))
    # the S alone, white on clear, for the app to tint (LogoMark.qml): twice the size it has in the logo
    mark = png(icon.svg("mono"), 2048, True).crop((698, 792, 1352, 1256))     # with 4 px to spare round it
    save(mark, os.path.join(ROOT, "packaging", "icons", "logo-mark.png"))
    # rounded, for Settings › About in the Midnight theme
    tile = png(full, 128).convert("RGBA")
    mask = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 511, 511), radius=116, fill=255)
    tile.putalpha(mask.resize((128, 128), Image.LANCZOS))
    save(tile, os.path.join(ROOT, "packaging", "icons", "musicplayer-rounded-128.png"))
    with open(os.path.join(ROOT, "packaging", "musicplayer.svg"), "w") as f:
        f.write(full)
    print("icons written")


if __name__ == "__main__":
    main()
