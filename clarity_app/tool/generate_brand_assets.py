"""Generate Ank Talks brand assets (launcher icons, splash marks, SVG master).

Mark: two overlapping speech bubbles with three dots (conversation indicator).
Geometry is defined on a 1024 canvas and scaled.
Usage: python -I generate_brand_assets.py <app dir>
"""
import os
import sys
from PIL import Image, ImageDraw

APP = sys.argv[1]
RES = os.path.join(APP, "android", "app", "src", "main", "res")

TEAL = (15, 118, 110, 255)
WHITE = (255, 255, 255, 255)
MINT = (94, 234, 212, 255)
SS = 4


def draw_mark(d, cx, cy, s, fg=WHITE, accent=MINT, dots_color=None):
    """Draw two speech bubbles centred on (cx, cy) at scale s."""
    if dots_color is None:
        dots_color = TEAL

    # Back bubble (mint, offset left-up)
    bx, by = cx - 80 * s, cy - 30 * s
    bw, bh = 340 * s, 260 * s
    br = 80 * s
    d.rounded_rectangle([bx - bw / 2, by - bh / 2, bx + bw / 2, by + bh / 2], radius=br, fill=accent)
    d.polygon([(bx - 80 * s, by + bh / 2 - 20 * s),
               (bx - 140 * s, by + bh / 2 + 50 * s),
               (bx - 20 * s, by + bh / 2 - 5 * s)], fill=accent)

    # Front bubble (white, offset right-down)
    fx, fy = cx + 60 * s, cy + 30 * s
    fw, fh = 380 * s, 290 * s
    fr = 90 * s
    d.rounded_rectangle([fx - fw / 2, fy - fh / 2, fx + fw / 2, fy + fh / 2], radius=fr, fill=fg)
    d.polygon([(fx + 80 * s, fy + fh / 2 - 20 * s),
               (fx + 150 * s, fy + fh / 2 + 60 * s),
               (fx + 20 * s, fy + fh / 2 - 5 * s)], fill=fg)

    # Three dots
    dot_r = 28 * s
    for i in (-1, 0, 1):
        dx = fx + i * 70 * s
        d.ellipse([dx - dot_r, fy - dot_r, dx + dot_r, fy + dot_r], fill=dots_color)


def render(size, painter):
    big = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    painter(ImageDraw.Draw(big), size * SS)
    return big.resize((size, size), Image.LANCZOS)


def save(img, *parts):
    path = os.path.join(*parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)


def full_icon(d, n):
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=n * 0.225, fill=TEAL)
    draw_mark(d, n / 2, n / 2, n / 1024 * 0.92)


def foreground(d, n, fg=WHITE, accent=MINT, dots=None):
    draw_mark(d, n / 2, n / 2, (n / 1024) * (66 / 108) * 1.02, fg, accent, dots)


def splash_mark(d, n):
    draw_mark(d, n / 2, n / 2, n / 1024)


def splash_icon(d, n):
    draw_mark(d, n / 2, n / 2, (n * 112 / 240) / 1024)


DENS = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

for name, f in DENS.items():
    save(render(round(48 * f), full_icon), RES, f"mipmap-{name}", "ic_launcher.png")
    save(render(round(108 * f), foreground), RES, f"mipmap-{name}", "ic_launcher_foreground.png")
    save(render(round(108 * f), lambda d, n: foreground(d, n, WHITE, WHITE, WHITE)),
         RES, f"mipmap-{name}", "ic_launcher_monochrome.png")
    save(render(round(112 * f), splash_mark), RES, f"drawable-{name}", "splash_mark.png")
    save(render(round(240 * f), splash_icon), RES, f"drawable-{name}", "splash_icon.png")

save(render(1024, full_icon), APP, "assets", "images", "logo.png")
save(render(512, full_icon), APP, "assets", "brand", "ank_talks_icon_512.png")

brand = os.path.join(APP, "assets", "brand")
os.makedirs(brand, exist_ok=True)

svg_icon = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
<rect width="1024" height="1024" rx="230" fill="#0F766E"/>
<g transform="translate(512 512) scale(0.92) translate(-512 -512)">
<rect x="250" y="300" width="340" height="260" rx="80" fill="#5EEAD4"/>
<path d="M330 560 L290 610 L410 555Z" fill="#5EEAD4"/>
<rect x="380" y="380" width="380" height="290" rx="90" fill="#fff"/>
<path d="M660 670 L730 730 L600 665Z" fill="#fff"/>
<circle cx="500" cy="525" r="28" fill="#0F766E"/>
<circle cx="570" cy="525" r="28" fill="#0F766E"/>
<circle cx="640" cy="525" r="28" fill="#0F766E"/>
</g></svg>
'''

with open(os.path.join(brand, "ank_talks_icon.svg"), "w") as fh:
    fh.write(svg_icon)
print("done")
