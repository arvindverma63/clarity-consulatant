"""Generate Clarity brand assets (launcher icons, splash marks, SVG master).

Mark: a bold open "C" ring with a mint dot in its mouth ("C." / a lens with a focal point).
Geometry is defined on a 1024 canvas and scaled.
Usage: python -I make_logo.py <clarity_app dir>
"""
import math
import os
import sys
from PIL import Image, ImageDraw

APP = sys.argv[1]
RES = os.path.join(APP, "android", "app", "src", "main", "res")

TEAL = (15, 118, 110, 255)      # #0F766E  brand primary
WHITE = (255, 255, 255, 255)
MINT = (94, 234, 212, 255)      # #5EEAD4  accent dot

# Base geometry (1024 canvas)
RING_R = 245      # centre-line radius of the C
STROKE = 110      # ring thickness
GAP = 40          # half-angle of the opening, degrees
DOT_R = 55        # accent dot radius
SS = 4            # supersampling factor


def draw_mark(d, cx, cy, s, ring=WHITE, dot=MINT):
    """Draw the C + dot centred on (cx, cy) at scale s (1.0 == 1024 canvas)."""
    r, w = RING_R * s, STROKE * s
    outer = r + w / 2
    d.arc([cx - outer, cy - outer, cx + outer, cy + outer], GAP, 360 - GAP, fill=ring, width=round(w))
    for ang in (GAP, -GAP):  # round caps
        x = cx + r * math.cos(math.radians(ang))
        y = cy + r * math.sin(math.radians(ang))
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=ring)
    dr = DOT_R * s
    dx = cx + r
    d.ellipse([dx - dr, cy - dr, dx + dr, cy + dr], fill=dot)


def render(size, painter):
    big = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    painter(ImageDraw.Draw(big), size * SS)
    return big.resize((size, size), Image.LANCZOS)


def save(img, *parts):
    path = os.path.join(*parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)


def full_icon(d, n):
    """Legacy launcher icon: teal rounded square + mark."""
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=n * 0.225, fill=TEAL)
    draw_mark(d, n / 2, n / 2, n / 1024 * 0.92)


def foreground(d, n, ring=WHITE, dot=MINT):
    """Adaptive-icon foreground: 108dp canvas, mark inside the 66dp safe zone."""
    draw_mark(d, n / 2, n / 2, (n / 1024) * (66 / 108) * 1.02, ring, dot)


def splash_mark(d, n):
    # 112dp box, scale 1.0 -> identical to the Flutter splash mark (ClarityLogo size 112, onBrand).
    draw_mark(d, n / 2, n / 2, n / 1024)


def splash_icon(d, n):
    # Android 12+ splash icon canvas is 240dp; keep the mark the same physical size as the 112dp box.
    draw_mark(d, n / 2, n / 2, (n * 112 / 240) / 1024)


DENS = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

for name, f in DENS.items():
    save(render(round(48 * f), full_icon), RES, f"mipmap-{name}", "ic_launcher.png")
    save(render(round(108 * f), foreground), RES, f"mipmap-{name}", "ic_launcher_foreground.png")
    save(render(round(108 * f), lambda d, n: foreground(d, n, WHITE, WHITE)), RES, f"mipmap-{name}", "ic_launcher_monochrome.png")
    save(render(round(112 * f), splash_mark), RES, f"drawable-{name}", "splash_mark.png")
    save(render(round(240 * f), splash_icon), RES, f"drawable-{name}", "splash_icon.png")

# In-app / store assets
save(render(1024, full_icon), APP, "assets", "images", "logo.png")
save(render(512, full_icon), APP, "assets", "brand", "clarity_icon_512.png")

# SVG master (same geometry)
def svg(with_bg):
    r, w = RING_R, STROKE
    a = math.radians(GAP)
    x1, y1 = 512 + r * math.cos(a), 512 + r * math.sin(a)
    x2, y2 = 512 + r * math.cos(-a), 512 + r * math.sin(-a)
    bg = '<rect width="1024" height="1024" rx="230" fill="#0F766E"/>' if with_bg else ""
    ring = "#FFFFFF" if with_bg else "#0F766E"
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
        f'{bg}<g transform="translate(512 512) scale({0.92 if with_bg else 1}) translate(-512 -512)">'
        f'<path d="M{x1:.1f} {y1:.1f} A{r} {r} 0 1 1 {x2:.1f} {y2:.1f}" fill="none" stroke="{ring}" '
        f'stroke-width="{w}" stroke-linecap="round"/>'
        f'<circle cx="{512 + r}" cy="512" r="{DOT_R}" fill="#5EEAD4"/></g></svg>\n'
    )

brand = os.path.join(APP, "assets", "brand")
os.makedirs(brand, exist_ok=True)
with open(os.path.join(brand, "clarity_icon.svg"), "w") as fh:
    fh.write(svg(True))
with open(os.path.join(brand, "clarity_mark.svg"), "w") as fh:
    fh.write(svg(False))
print("done")
