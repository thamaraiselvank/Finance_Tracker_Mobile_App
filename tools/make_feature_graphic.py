"""Draws store/feature-graphic-1024x500.png, the banner on the Play Store page.

Run from the repository root: python tools/make_feature_graphic.py
"""
from PIL import Image, ImageDraw, ImageFont

W, H, S = 1024, 500, 2  # drawn at twice the size, then made smaller
FONTS = 'mobile/assets/ui_fonts/'


def font(name, size):
    return ImageFont.truetype(f'{FONTS}{name}.ttf', size * S)


# Background in the logo's own navy to teal.
bg = Image.new('RGB', (2, 2))
bg.putdata([(6, 22, 58), (4, 40, 84), (4, 30, 70), (3, 92, 100)])
img = bg.resize((W * S, H * S), Image.BICUBIC)

size = 340 * S
logo = Image.open('store/play-icon-512.png').convert('RGB')
logo = logo.resize((size, size), Image.LANCZOS)
mask = Image.new('L', (size, size), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), 64 * S, fill=255)
img.paste(logo, (64 * S, 80 * S), mask)

d = ImageDraw.Draw(img)
x = 456 * S
d.text((x, 112 * S), 'Know what is', font=font('BricolageGrotesque-800', 70), fill='white')
d.text((x, 190 * S), 'safe to spend', font=font('BricolageGrotesque-800', 70), fill=(110, 240, 160))
d.text((x, 300 * S), 'Spending, bills and goals in one place.', font=font('Figtree-500', 27), fill='white')
d.text((x, 340 * S), 'Your data stays on your phone.', font=font('Figtree-500', 27), fill='white')

img.resize((W, H), Image.LANCZOS).save('store/feature-graphic-1024x500.png')
