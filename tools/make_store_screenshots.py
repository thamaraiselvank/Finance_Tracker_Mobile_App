"""Makes the Play Store phone screenshots (1080x1920) with captions.

The pictures are the app's real screens with invented sample data, drawn by
mobile/tool/store_screenshots.dart.

    python tools/make_store_screenshots.py            # draw the screens, then frame them
    python tools/make_store_screenshots.py <folder>   # frame screens already drawn
"""
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'store' / 'play-store-ready'
FONTS = ROOT / 'mobile' / 'assets' / 'ui_fonts'
W, H = 1080, 1920
MIDNIGHT, LIME, WHITE = '#1B2140', '#C6F432', '#FFFFFF'

SHOTS = [  # screen, caption, background, text
    ('home', 'Know what is\nsafe to spend', LIME, MIDNIGHT),
    ('inbox', 'Payments come in\nby themselves', MIDNIGHT, WHITE),
    ('calendar', 'See every day\nat a glance', LIME, MIDNIGHT),
    ('bills', 'Never forget\na bill', MIDNIGHT, WHITE),
    ('goals', 'Save for what\nmatters (Pro)', LIME, MIDNIGHT),
    ('wealth', 'Everything you own\nand owe (Pro)', MIDNIGHT, WHITE),
]


def rounded(size, radius):
    big = Image.new('L', (size[0] * 3, size[1] * 3))
    ImageDraw.Draw(big).rounded_rectangle((0, 0, size[0] * 3 - 1, size[1] * 3 - 1), radius * 3, fill=255)
    return big.resize(size, Image.LANCZOS)


def frame(shot, caption, background, ink):
    page = Image.new('RGB', (W, H), background)
    font = ImageFont.truetype(str(FONTS / 'BricolageGrotesque-800.ttf'), 92)
    ImageDraw.Draw(page).multiline_text((W / 2, 180), caption, font=font, fill=ink, anchor='mm', align='center', spacing=14)
    screen = Image.open(shot).convert('RGB')
    w = 790
    screen = screen.resize((w, round(screen.height * w / screen.width)), Image.LANCZOS)
    x, y, edge = (W - w) // 2, 352, 12
    case = (w + edge * 2, screen.height + edge * 2)
    page.paste('#05060A', (x - edge, y - edge), rounded(case, 62))
    page.paste(screen, (x, y), rounded(screen.size, 50))
    return page


def main():
    with tempfile.TemporaryDirectory() as temp:
        shots = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(temp)
        if len(sys.argv) < 2:
            subprocess.run(f'flutter test tool/store_screenshots.dart --dart-define=SHOTS={shots.as_posix()}', shell=True, check=True, cwd=ROOT / 'mobile')
        OUT.mkdir(parents=True, exist_ok=True)
        for i, (name, *look) in enumerate(SHOTS, 1):
            frame(shots / f'{name}.png', *look).save(OUT / f'{i}-{name}.png', optimize=True)


if __name__ == '__main__':
    main()
