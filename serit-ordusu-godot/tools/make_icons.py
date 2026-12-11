"""Shrinks the ChatGPT icon sources (assets/icons/chatgpt, not shipped) into small game icons and the app icon.
Run from serit-ordusu-godot/: python3 tools/make_icons.py   (needs Pillow)"""
import os, glob
from PIL import Image

SRC = 'assets/icons/chatgpt'
OUT = 'assets/icons/game'
WIDE = {'pistol', 'smg', 'shotgun', 'rifle', 'sniper', 'minigun', 'rocket', 'plasma'}
os.makedirs(OUT, exist_ok=True)


def trim(im):
    a = im.getchannel('A').point(lambda v: 255 if v > 12 else 0)
    return im.crop(a.getbbox())


for f in sorted(glob.glob(SRC + '/mobile-game-icons/*.png')):
    name = os.path.basename(f)[:-4]
    im = trim(Image.open(f).convert('RGBA'))
    W, H = (256, 128) if name in WIDE else (160, 160)
    pad = 4
    k = min((W - 2 * pad) / im.width, (H - 2 * pad) / im.height)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    can = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    can.alpha_composite(im, ((W - im.width) // 2, (H - im.height) // 2))
    can.save(f'{OUT}/{name}.png', optimize=True)

app = Image.open(SRC + '/app-icon.png').convert('RGBA')
app.resize((192, 192), Image.LANCZOS).save('icon.png', optimize=True)
app.resize((432, 432), Image.LANCZOS).save('icon_fg.png', optimize=True)
app.convert('RGB').resize((432, 432), Image.LANCZOS).save('icon_bg.png', optimize=True)
for f in sorted(glob.glob(OUT + '/*.png')) + ['icon.png', 'icon_fg.png', 'icon_bg.png']:
    print(f, os.path.getsize(f) // 1024, 'KB')
