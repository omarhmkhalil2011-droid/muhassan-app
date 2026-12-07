#!/usr/bin/env python3
"""يرسم أيقونة مُحَسَّن (assets/icon.png) وقت البناء: خلفية سودا + دايرة CMYK + حرف «م»."""
import os, pathlib
from PIL import Image, ImageDraw, ImageFont

S = 1024
INK, CYAN, MAG, YEL = (17, 17, 20), (0, 163, 224), (230, 0, 126), (255, 212, 0)
img = Image.new("RGB", (S, S), INK)
d = ImageDraw.Draw(img)

pad = int(S * 0.11)
box = [pad, pad, S - pad, S - pad]
# الدايرة الملونة: أربع أرباع (PIL بتبدأ من ٣ الساعة وبتلف مع عقارب الساعة)
for start, color in ((270, CYAN), (0, MAG), (90, YEL), (180, (255, 255, 255))):
    d.pieslice(box, start, start + 90, fill=color)
inner = int(S * 0.18)
d.ellipse([inner, inner, S - inner, S - inner], fill=INK)

fonts = [
    "/System/Library/Fonts/GeezaPro.ttc",
    "/System/Library/Fonts/Supplemental/GeezaPro.ttc",
    "/System/Library/Fonts/Supplemental/Baghdad.ttc",
    "/System/Library/Fonts/Supplemental/Damascus.ttc",
    "/Library/Fonts/Arial Unicode.ttf",
    "/System/Library/Fonts/Supplemental/Arial Unicode.ttf",
]
font = None
for f in fonts:
    if os.path.exists(f):
        try:
            font = ImageFont.truetype(f, int(S * 0.42), index=0)
            break
        except Exception:
            pass

if font:
    text = "م"
    l, t, r, b = d.textbbox((0, 0), text, font=font)
    d.text(((S - (r - l)) / 2 - l, (S - (b - t)) / 2 - t), text, font=font, fill="white")
else:
    # لو مفيش خط عربي: نقطة ماجنتا في النص
    c = S // 2
    d.ellipse([c - 90, c - 90, c + 90, c + 90], fill=MAG)

out = pathlib.Path(__file__).resolve().parent.parent / "assets" / "icon.png"
out.parent.mkdir(exist_ok=True)
img.save(out)
print("icon ->", out, "font:", font.path if font else None)
