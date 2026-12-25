#!/usr/bin/env python3
"""Draws the Munaxa School mobile app icons: one per app, from the Munaxa M.

    python3 draw.py <out-dir>              # writes <app>/icon.svg, icon-dark.svg, adaptive-*.svg
    node render.mjs <out-dir>              # renders each .svg to a .png beside it (Chromium)
    python3 draw.py --optimize <out-dir>   # re-saves those PNGs smaller (Pillow), same pixels

The owner picked these on 25 Dec 2026:
    student  the M's last stroke is a pencil that has just written a gold line
    parent   a gold roof over the M: the family home
    teacher  the M in chalk on a board on an easel, with a gold star
    driver   the M drives down a road towards a live gold location pin

Colours: School abyssal teal (#063F47, themes/school) with one gold accent. The M is the platform's
School symbol (assets/school/logos/symbol.png) redrawn as three round-capped strokes in a 512 box.
Change the artwork here, re-run both steps, and commit the SVG and PNG files together: the PNGs in
assets/school/app-icons/ are what the School apps copy.
"""
import math
import sys
from pathlib import Path

LAYER = 'full'
SAFE = 0.72   # Android adaptive icons show the middle 72 of 108 dp; launchers may mask further

TEAL='#063F47'; GOLD='#F7B733'

W=98; GAP=26

LEG=((183,153),(76,358)); MID=((183,153),(277,358)); SHORT=((108,292),(76,358)); RIGHT=((334,153),(432,358))

def ln(a,b,col,w=W,cap='round'):
    return f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" stroke="{col}" stroke-width="{w}" stroke-linecap="{cap}"/>'

DARK=False

def defs(U):
    b=("#1A2A2D","#0B1214","#050809") if DARK else ("#0E6470","#063F47","#022A31")
    return f'''<defs>
<radialGradient id="bg{U}" cx="28%" cy="18%" r="95%"><stop offset="0" stop-color="{b[0]}"/><stop offset=".55" stop-color="{b[1]}"/><stop offset="1" stop-color="{b[2]}"/></radialGradient>
<linearGradient id="wh{U}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#DCEBEE"/></linearGradient>
<linearGradient id="au{U}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFD978"/><stop offset=".55" stop-color="#F7B733"/><stop offset="1" stop-color="#E0931A"/></linearGradient>
<filter id="sd{U}" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="18" stdDeviation="20" flood-color="#00161A" flood-opacity=".45"/></filter>
<filter id="gl{U}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="18"/></filter>
</defs>'''

def tile(U, body):
    """The whole icon. LAYER picks what is drawn: 'full' (iOS, store, legacy Android), 'background'
    (Android adaptive background: the glow only) or 'foreground' (Android adaptive foreground: the
    artwork only, shrunk into the adaptive safe zone so no launcher mask cuts it)."""
    bg = f'<rect width="1024" height="1024" fill="url(#bg{U})"/>'
    if LAYER == 'background':
        body = ''
    elif LAYER == 'foreground':
        bg = ''
        body = f'<g transform="translate(512 512) scale({SAFE}) translate(-512 -512)">{body}</g>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">{defs(U)}{bg}{body}</svg>'

def mark(U, key, tx, ty, s, strokes, gaps, fill=None):
    """strokes/gaps: svg in 512 space. White part gets mask; returns masked shape with shadow."""
    fill = fill or f'url(#wh{U})'
    return (f'<mask id="m{key}{U}" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">'
            f'<g transform="translate({tx:.1f} {ty:.1f}) scale({s})">{strokes}{gaps}</g></mask>'
            f'<g filter="url(#sd{U})"><rect width="1024" height="1024" fill="{fill}" mask="url(#m{key}{U})"/></g>')

def M_parts(right=True):
    s=ln(*LEG,'#fff')+ln(*MID,'#fff')
    g=ln(*SHORT,'#000',W+GAP)+ln(*SHORT,'#fff')
    if right: g+=ln(*RIGHT,'#fff')
    return s,g

def place(cx,cy,s): return cx-255.5*s, cy-255*s, s

def pencil_m(U):
    tx,ty,s=place(500,470,0.96)
    st,gp=M_parts(right=False)
    m=mark(U,'t',tx,ty,s,st,gp)
    (x0,y0),(x1,y1)=RIGHT
    ang=math.atan2(y1-y0,x1-x0); ux,uy=math.cos(ang),math.sin(ang); nx,ny=-uy,ux
    def P(x,y): return (tx+x*s, ty+y*s)
    top=(x0-ux*8,y0-uy*8); L=math.hypot(x1-x0,y1-y0)+W/2+40
    tip=(top[0]+ux*L,top[1]+uy*L); cone=118; bend=(tip[0]-ux*cone,tip[1]-uy*cone)
    h=W/2
    def off(p,k,a=0): return (p[0]+nx*k+ux*a, p[1]+ny*k+uy*a)
    def pts(*ps): return ' '.join(f'{P(*p)[0]:.1f},{P(*p)[1]:.1f}' for p in ps)
    band=46; fer=24
    g=f'<g filter="url(#sd{U})">'
    # eraser
    g+=f'<path d="M {pts(off(top,h,band))} L {pts(off(top,h))} A {h*s:.1f} {h*s:.1f} 0 0 1 {pts(off(top,-h))} L {pts(off(top,-h,band))} Z" fill="#F28B82"/>'
    # ferrule
    g+=f'<polygon points="{pts(off(top,h,band),off(top,-h,band),off(top,-h,band+fer),off(top,h,band+fer))}" fill="#BFD3D8"/>'
    for k in (7,15):
        g+=f'<line x1="{P(*off(top,h,band+k))[0]:.1f}" y1="{P(*off(top,h,band+k))[1]:.1f}" x2="{P(*off(top,-h,band+k))[0]:.1f}" y2="{P(*off(top,-h,band+k))[1]:.1f}" stroke="#8FAEB5" stroke-width="3"/>'
    # body three facets
    a=band+fer
    g+=f'<polygon points="{pts(off(top,h,a),off(top,h/3,a),off(bend,h/3),off(bend,h))}" fill="#FFFFFF"/>'
    g+=f'<polygon points="{pts(off(top,h/3,a),off(top,-h/3,a),off(bend,-h/3),off(bend,h/3))}" fill="#EEF5F6"/>'
    g+=f'<polygon points="{pts(off(top,-h/3,a),off(top,-h,a),off(bend,-h),off(bend,-h/3))}" fill="#D3E3E6"/>'
    # wood cone with scallops
    sc=' '.join(f'{P(*off(bend,k,6*(1 if i%2 else -1)))[0]:.1f},{P(*off(bend,k,6*(1 if i%2 else -1)))[1]:.1f}' for i,k in enumerate([h,h/2,0,-h/2,-h]))
    g+=f'<polygon points="{sc} {pts(tip)}" fill="#F2D3A0"/>'
    g+=f'<polygon points="{pts(off(bend,0,6),off(bend,-h,6),tip)}" fill="#E2BB7E"/>'
    lead=0.34; lb=(tip[0]-ux*cone*lead,tip[1]-uy*cone*lead)
    g+=f'<polygon points="{pts(off(lb,h*lead),off(lb,-h*lead),tip)}" fill="#3A4549"/>'
    g+='</g>'
    T=P(*tip)
    # gold line the pencil just wrote, sweeping left under the M
    line=(f'<path d="M{T[0]-470:.0f} {T[1]+58:.0f} C{T[0]-330:.0f} {T[1]+10:.0f} {T[0]-150:.0f} {T[1]+70:.0f} {T[0]+2:.0f} {T[1]+6:.0f}" '
          f'fill="none" stroke="url(#au{U})" stroke-width="26" stroke-linecap="round"/>')
    spark=f'<path d="M{T[0]+70:.0f} {T[1]-40:.0f} l10 26 26 10 -26 10 -10 26 -10 -26 -26 -10 26 -10 Z" fill="#FFE29A"/>'
    return tile(U, line+m+g+spark)

def road_m(U):
    road=(f'<defs><linearGradient id="fd{U}" x1="0" y1="600" x2="0" y2="1024" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#000"/><stop offset=".35" stop-color="#fff"/></linearGradient>'
          f'<mask id="rm{U}" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024"><rect x="0" y="560" width="1024" height="464" fill="url(#fd{U})"/></mask></defs>'
          f'<g mask="url(#rm{U})"><path d="M250 1024 L462 600 L562 600 L774 1024 Z" fill="#0B5560" opacity=".6"/>'
          f'<path d="M512 1024 L512 640" stroke="#F7B733" stroke-width="22" stroke-dasharray="80 56"/></g>')
    tx,ty,s=place(512,500,0.92)
    st,gp=M_parts()
    m=mark(U,'d',tx,ty,s,st,gp)
    cx,cy=770,230
    rings=(f'<circle cx="{cx}" cy="{cy+92}" r="70" fill="none" stroke="#F7B733" stroke-opacity=".35" stroke-width="10"/>'
           f'<circle cx="{cx}" cy="{cy+92}" r="118" fill="none" stroke="#F7B733" stroke-opacity=".16" stroke-width="10"/>')
    pin=(f'<g filter="url(#sd{U})"><path d="M{cx} {cy+100} C{cx} {cy+100} {cx-58} {cy+40} {cx-58} {cy} A58 58 0 0 1 {cx+58} {cy} C{cx+58} {cy+40} {cx} {cy+100} {cx} {cy+100} Z" fill="url(#au{U})"/>'
         f'<circle cx="{cx}" cy="{cy}" r="22" fill="#063F47"/></g>')
    return tile(U, road+rings+m+pin)

def roof_m(U):
    tx,ty,s=place(512,616,0.80)
    st,gp=M_parts()
    m=mark(U,'h',tx,ty,s,st,gp)
    glow=f'<circle cx="512" cy="330" r="190" fill="#F7B733" opacity=".16" filter="url(#gl{U})"/>'
    roof=(f'<g filter="url(#sd{U})"><path d="M236 452 L512 224 L788 452" fill="none" stroke="url(#au{U})" stroke-width="74" stroke-linecap="round" stroke-linejoin="round"/>'
          f'<rect x="660" y="236" width="58" height="120" rx="14" fill="url(#au{U})"/></g>'
          f'<path d="M236 452 L512 224 L788 452" fill="none" stroke="#FFE6A6" stroke-opacity=".55" stroke-width="10" stroke-linecap="round" stroke-linejoin="round" transform="translate(0 -22)"/>')
    return tile(U, glow+roof+m)

CHALK_F=lambda U: (f'<filter id="ch{U}" x="-10%" y="-10%" width="120%" height="120%">'
    f'<feTurbulence type="fractalNoise" baseFrequency="0.035" numOctaves="2" seed="3" result="n1"/>'
    f'<feDisplacementMap in="SourceGraphic" in2="n1" scale="12" xChannelSelector="R" yChannelSelector="G" result="d"/>'
    f'<feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="7" result="n2"/>'
    f'<feColorMatrix in="n2" type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 -1.1 1.45" result="g"/>'
    f'<feComposite in="d" in2="g" operator="in"/></filter>')

def chalk_M(U, key, tx, ty, s):
    st,gp=M_parts()
    return (f'<defs>{CHALK_F(U)}</defs><mask id="m{key}{U}" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">'
            f'<g transform="translate({tx:.1f} {ty:.1f}) scale({s})">{st}{gp}</g></mask>'
            f'<g filter="url(#ch{U})"><rect width="1024" height="1024" fill="#F4FAF9" mask="url(#m{key}{U})"/></g>')

def slate(U, x, y, w, h, r):
    return (f'<defs><radialGradient id="sl{U}" cx="40%" cy="30%" r="80%"><stop offset="0" stop-color="#14525A"/><stop offset="1" stop-color="#062E34"/></radialGradient></defs>'
            f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="url(#sl{U})"/>'
            f'<path d="M{x+w*0.18} {y+h*0.78} C{x+w*0.4} {y+h*0.70} {x+w*0.6} {y+h*0.86} {x+w*0.84} {y+h*0.74}" stroke="#FFFFFF" stroke-opacity=".06" stroke-width="60" fill="none" stroke-linecap="round"/>')

def easel_m(U):
    legs=(f'<g filter="url(#sd{U})"><path d="M300 880 L420 240 M724 880 L604 240 M512 210 L512 930" stroke="url(#au{U})" stroke-width="34" stroke-linecap="round"/></g>')
    b=(f'<g transform="translate(512 470) rotate(-4) translate(-512 -470)">'
       f'<g filter="url(#sd{U})"><rect x="170" y="190" width="684" height="520" rx="40" fill="url(#au{U})"/></g>'
       + slate(U,200,220,624,460,20) + '</g>')
    tx,ty,s=place(512,452,0.70)
    m=f'<g transform="translate(512 470) rotate(-4) translate(-512 -470)">'+chalk_M(U,'e',tx,ty,s)+'</g>'
    star=(f'<g transform="translate(760 270) rotate(14)" filter="url(#sd{U})"><circle r="58" fill="url(#au{U})"/>'
          f'<polygon points="'+' '.join(f'{(34 if i%2==0 else 15)*math.sin(i*math.pi/5):.1f},{-(34 if i%2==0 else 15)*math.cos(i*math.pi/5):.1f}' for i in range(10))+'" fill="#FFF6DA"/></g>')
    return tile(U, legs+b+m+star)


APPS = {'student': pencil_m, 'parent': roof_m, 'teacher': easel_m, 'driver': road_m}


def main(out: str) -> None:
    global DARK, LAYER
    root = Path(out)
    for app, draw in APPS.items():
        folder = root / app
        folder.mkdir(parents=True, exist_ok=True)
        for name, dark, layer in [
            ('icon', False, 'full'),
            ('icon-dark', True, 'full'),
            ('adaptive-background', False, 'background'),
            ('adaptive-foreground', False, 'foreground'),
        ]:
            DARK, LAYER = dark, layer
            (folder / f'{name}.svg').write_text(draw(app[0]) + '\n')
    DARK, LAYER = False, 'full'


def optimize(out: str) -> None:
    from PIL import Image  # only this step needs Pillow

    for png in sorted(Path(out).glob('*/*.png')):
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
