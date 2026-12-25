#!/usr/bin/env python3
"""Draws the Munaxa Work mobile app icon: a staff badge on a gold lanyard, the Munaxa M printed on it.

    python3 draw.py <out-dir>              # writes icon.svg, icon-dark.svg, adaptive-*.svg
    node ../school-app-icons/render.mjs <out-dir>   # renders each .svg to a .png beside it (Chromium)
    python3 draw.py --optimize <out-dir>   # re-saves those PNGs smaller (Pillow), same pixels

The owner picked this on 25 Dec 2026: a white employee badge, tilted a little, hanging from a gold
clip and lanyard that tilt with it, with the maroon M on the card and a maroon name strip below.

Colours: Work maroon (#6E1E43, themes/work) with one gold accent. The M is the platform's Work
symbol (assets/work/logos/symbol.png) redrawn as three round-capped strokes in a 512 box, the same
geometry as scripts/school-app-icons/draw.py. Change the artwork here, re-run all three steps, and
commit the SVG and PNG files together: the PNGs in assets/work/app-icon/ are what the Work app copies.
"""
import sys
from pathlib import Path

LAYER = 'full'
SAFE = 0.72   # Android adaptive icons show the middle 72 of 108 dp; launchers may mask further

MAROON = '#6E1E43'

W = 98; GAP = 26
LEG = ((183, 153), (76, 358)); MID = ((183, 153), (277, 358)); SHORT = ((108, 292), (76, 358)); RIGHT = ((334, 153), (432, 358))


def ln(a, b, col, w=W):
    return f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" stroke="{col}" stroke-width="{w}" stroke-linecap="round"/>'


DARK = False


def defs():
    b = ('#2D1D24', '#140C10', '#070405') if DARK else ('#9A3666', '#6E1E43', '#3A0B22')
    return f'''<defs>
<radialGradient id="bg" cx="28%" cy="18%" r="95%"><stop offset="0" stop-color="{b[0]}"/><stop offset=".55" stop-color="{b[1]}"/><stop offset="1" stop-color="{b[2]}"/></radialGradient>
<linearGradient id="wh" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#F1DFE7"/></linearGradient>
<linearGradient id="au" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFD978"/><stop offset=".55" stop-color="#F7B733"/><stop offset="1" stop-color="#E0931A"/></linearGradient>
<filter id="sd" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="18" stdDeviation="20" flood-color="#1A0410" flood-opacity=".5"/></filter>
<filter id="cs" filterUnits="userSpaceOnUse" x="300" y="60" width="424" height="320"><feGaussianBlur stdDeviation="10"/></filter>
</defs>'''


def tile(body):
    """The whole icon. LAYER picks what is drawn: 'full' (iOS, store, legacy Android), 'background'
    (Android adaptive background: the maroon glow only) or 'foreground' (Android adaptive
    foreground: the badge only, shrunk into the adaptive safe zone so no launcher mask cuts it)."""
    bg = '<rect width="1024" height="1024" fill="url(#bg)"/>'
    if LAYER == 'background':
        body = ''
    elif LAYER == 'foreground':
        bg = ''
        body = f'<g transform="translate(512 512) scale({SAFE}) translate(-512 -512)">{body}</g>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">{defs()}{bg}{body}</svg>'


def m_mark(tx, ty, s, fill):
    strokes = ln(*LEG, '#fff') + ln(*MID, '#fff')
    gaps = ln(*SHORT, '#000', W + GAP) + ln(*SHORT, '#fff') + ln(*RIGHT, '#fff')
    return (f'<mask id="m" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">'
            f'<g transform="translate({tx:.1f} {ty:.1f}) scale({s})">{strokes}{gaps}</g></mask>'
            f'<rect width="1024" height="1024" fill="{fill}" mask="url(#m)"/>')


def badge():
    strap = ('<path d="M392 -260 L452 170 M632 -260 L572 170" stroke="#3A0B22" stroke-width="60" stroke-linecap="round" opacity=".55"/>'
             '<path d="M400 -260 L456 170 M624 -260 L568 170" stroke="url(#au)" stroke-width="44" stroke-linecap="round"/>')
    card = ('<g filter="url(#sd)"><rect x="230" y="200" width="564" height="740" rx="64" fill="url(#wh)"/></g>'
            '<rect x="452" y="232" width="120" height="26" rx="13" fill="#E2CBD5"/>'
            f'<path d="M230 720 H794 V876 A64 64 0 0 1 730 940 H294 A64 64 0 0 1 230 876 Z" fill="{MAROON}"/>'
            '<rect x="300" y="780" width="250" height="30" rx="15" fill="#fff" opacity=".9"/>'
            '<rect x="300" y="834" width="170" height="24" rx="12" fill="#fff" opacity=".45"/>'
            '<circle cx="704" cy="822" r="38" fill="url(#au)"/>')
    clip = ('<rect x="436" y="172" width="152" height="86" rx="30" fill="#3A0B22" opacity=".35" filter="url(#cs)"/>'
            '<rect x="432" y="150" width="160" height="96" rx="30" fill="url(#au)"/>'
            '<rect x="470" y="186" width="84" height="26" rx="13" fill="#B97412"/>')
    s = 0.66
    m = m_mark(512 - 255.5 * s, 470 - 255 * s, s, MAROON)
    return tile(f'<g transform="rotate(-5 512 560)">{strap}{card}{m}{clip}</g>')


def main(out: str) -> None:
    global DARK, LAYER
    folder = Path(out)
    folder.mkdir(parents=True, exist_ok=True)
    for name, dark, layer in [
        ('icon', False, 'full'),
        ('icon-dark', True, 'full'),
        ('adaptive-background', False, 'background'),
        ('adaptive-foreground', False, 'foreground'),
    ]:
        DARK, LAYER = dark, layer
        (folder / f'{name}.svg').write_text(badge() + '\n')
    DARK, LAYER = False, 'full'


def optimize(out: str) -> None:
    from PIL import Image  # only this step needs Pillow

    for png in sorted(Path(out).glob('*.png')):
        image = Image.open(png)
        image.load()
        if png.stem in ('icon', 'icon-dark', 'adaptive-background'):
            image = image.convert('RGB')  # opaque layers: no alpha (the App Store refuses one)
        image.save(png, optimize=True)


if __name__ == '__main__':
    args = sys.argv[1:]
    if args and args[0] == '--optimize':
        optimize(args[1] if len(args) > 1 else '.')
    else:
        main(args[0] if args else '.')
