#!/usr/bin/env python3
"""Original deterministic pixel artwork for Mail Road: four seamless district tiles.
Run from any directory after copying overlay: python tools/generate_district_art.py.
The supplied menu art (if present) is preserved, not regenerated.
All scene textures are native 480×270 game units and intentionally nearest-filtered.
"""
from PIL import Image, ImageDraw
from pathlib import Path
import random, math

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
DIST = ASSETS / "districts"
W = 480
H = 270
# Intentional palettes: warm green town, soft pink park, slate rain, amber/violet dusk.
P = {
1: dict(sky0="#80bad2",sky1="#c8e5db",sky2="#ffe3b0",sun="#fff4c4",
       cloud="#eef4e6",cloud_light="#fff6df",cloud_shadow="#b2d3d2",
       far="#99c2bb",ridge="#78a9a5",trees="#6d9690",haze="#91b7ad",
       wall="#e4d3b2",shadow="#b9aaa2",outline="#536b6b",roof="#3e6575",roofmid="#598492",rooflight="#86a7ac",
       grass0="#5e7e6e",grass1="#7ea285",grass2="#a2bc83",path="#b3b39e",
       curb="#d8cbaa",road0="#c8b590",road1="#a79478",soil="#858268",
       leaf="#729d76",leafd="#557a6b",leafl="#aac28d",accent="#bb7868"),
2: dict(sky0="#9ec6df",sky1="#d3e7db",sky2="#fbe1d3",sun="#fff8d4",
       cloud="#f2e9e9",cloud_light="#fff7e9",cloud_shadow="#c0ccd9",
       far="#adc8bc",ridge="#91adad",trees="#7b9695",haze="#adc1b1",
       wall="#ddc7b1",shadow="#b4a2a4",outline="#625f74",roof="#526f7a",roofmid="#6f9497",rooflight="#a1b7b3",
       grass0="#648b75",grass1="#88ad83",grass2="#b1c997",path="#b4b4a0",
       curb="#e3d7b9",road0="#d4c3ad",road1="#b9a193",soil="#99867d",
       leaf="#8cae89",leafd="#6e9484",leafl="#b6cfa0",accent="#c07b92"),
3: dict(sky0="#718ba5",sky1="#abbac6",sky2="#c9c8c2",sun="#efe2bd",
       cloud="#c3ccd2",cloud_light="#dee2de",cloud_shadow="#9caab7",
       far="#9eafb7",ridge="#819da8",trees="#728e97",haze="#a4b7bb",
       wall="#bbbcb0",shadow="#929e9e",outline="#4c6878",roof="#496c80",roofmid="#648b9b",rooflight="#91a9b3",
       grass0="#607e82",grass1="#79988c",grass2="#9bab95",path="#a0ada9",
       curb="#c5c6b9",road0="#a4a9a1",road1="#798c92",soil="#526f7b",
       leaf="#77998b",leafd="#557981",leafl="#a4b8a0",accent="#b9806a"),
4: dict(sky0="#4c577d",sky1="#a181a1",sky2="#f1b29b",sun="#ffdc9f",
       cloud="#e5bdba",cloud_light="#f7d1b6",cloud_shadow="#ad91a8",
       far="#a69bad",ridge="#898ba6",trees="#737b94",haze="#afa1aa",
       wall="#c2aba4",shadow="#8f8599",outline="#535b7d",roof="#4a5878",roofmid="#657394",rooflight="#a4a0b0",
       grass0="#656978",grass1="#7c8588",grass2="#a2a69b",path="#a3999d",
       curb="#c6b2aa",road0="#ad9d99",road1="#827785",soil="#6f6477",
       leaf="#879091",leafd="#666f87",leafl="#aeb3aa",accent="#c08a7a"),
}

def rgba(s):
    return tuple(int(s[i:i+2],16) for i in (1,3,5))+(255,) if isinstance(s,str) else s

def mix(a,b,t):
    a=rgba(a);b=rgba(b)
    return tuple(round(x+(y-x)*t) for x,y in zip(a,b))
def shade(a,t):
    return mix(a,"#24394f" if t<0 else "#fff4dc",abs(t))
def blank(w,h): return Image.new("RGBA",(w,h),(0,0,0,0))
def save(im,p):
    p.parent.mkdir(parents=True,exist_ok=True)
    im.save(p,optimize=True)
def rect(d,x,y,w,h,c):
    if w>0 and h>0:d.rectangle((int(x),int(y),int(x+w-1),int(y+h-1)),fill=c)
def poly(d,points,c):
    d.polygon([(int(x),int(y)) for x,y in points],fill=c)
def line(d,pts,c,w=1):
    d.line([(int(x),int(y)) for x,y in pts],fill=c,width=w)
def ellipse(d,x,y,w,h,c):
    if w>0 and h>0:d.ellipse((int(x),int(y),int(x+w-1),int(y+h-1)),fill=c)
def cluster(d,x,y,c,s=1):
    rect(d,x-s,y,s*3,s,c);rect(d,x,y-s,s,s*3,c)
def spatter(d,rng,box,n,colors,wide=(1,2)):
    x,y,w,h=box
    if min(w,h)<=0:return
    for _ in range(n):
        xx=x+rng.randrange(max(1,w)); yy=y+rng.randrange(max(1,h))
        rect(d,xx,yy,min(rng.randint(*wide),x+w-xx),1,rng.choice(colors))
def draw_full(draw_func,h=160):
    """Composite three translated copies and crop center. Ensures wrapping edges."""
    tile=blank(W*3,h)
    for off in (0,W,2*W):
        draw_func(tile,off)
    return tile.crop((W,0,2*W,h))

def make_sky(p,ch):
    out=blank(W,H);d=ImageDraw.Draw(out);rng=random.Random(1411+ch)
    for y in range(H):
        t=y/240
        c=mix(p["sky0"],p["sky1"],min(t*1.55,1)) if t<.65 else mix(p["sky1"],p["sky2"],min((t-.65)*2.8,1))
        # Deliberate gentle quantized gradients, no true blur.
        c=tuple((round(v/3)*3 if j<3 else 255) for j,v in enumerate(c))
        rect(d,0,y,W,1,c)
    # Low wisps over the horizon; fine dither in the lower sky.
    for y in range(105,190,4):
        c=mix(p["sky1"],p["sky2"],.22 if ch<3 else .08)
        for _ in range(10):
            x=rng.randrange(W);rect(d,x,y+rng.randint(-1,1),rng.randint(2,9),1,c)
    return out

def make_sun(p,ch):
    out=blank(W,H);d=ImageDraw.Draw(out)
    x,y,r=(354,47,24) if ch==1 else (390,41,20) if ch==2 else (358,66,16) if ch==3 else (352,118,33)
    for rr,a in ((r+18,10),(r+12,14),(r+7,24),(r+3,35)):
        ellipse(d,x-rr,y-rr,rr*2,rr*2,rgba(p["sun"])[:3]+(a,))
    ellipse(d,x-r,y-r,2*r,2*r,p["sun"])
    # block glow and small rim; sunset sun set low
    ellipse(d,x-r+2,y-r+2,2*r-4,2*r-4,shade(p["sun"],.20))
    rect(d,x-r+4,y+r-8,2*r-8,2,shade(p["sun"],-.07))
    return out

def cloud_shape(d,x,y,w,h,p,style):
    """
    Horizontally layered silhouettes. Bands and compact clusters imply light
    direction without semitransparent gradient edges (proper pixel art).
    """
    rng=random.Random((x%W)*11+y*57+w*9+style*7)
    if style==2:
        shade0=mix(p["cloud_shadow"],"#688497",.29);mid=mix(p["cloud"],p["cloud_shadow"],.55);light=mix(p["cloud"],p["cloud_shadow"],.32)
    elif style==1:
        shade0=rgba(p["cloud_shadow"])[:3]+(155,);mid=rgba(p["cloud"])[:3]+(179,);light=rgba(p["cloud_light"])[:3]+(190,)
    else:
        shade0=p["cloud_shadow"];mid=p["cloud"];light=p["cloud_light"]
    bottom=y+h
    # offset side lobes
    ellipse(d,x,y+h*.48,w,h*.47,shade0)
    rect(d,x+w*.12,y+h*.70,w*.72,h*.24,shade0)
    for pos,ww,hh in ((.06,.33,.57),(.22,.46,.84),(.46,.40,.75),(.67,.27,.45)):
        ellipse(d,x+w*pos,bottom-hh*h,w*ww,h*hh,mid)
    rect(d,x+w*.10,y+h*.62,w*.75,h*.20,mid)
    for pos,ww,hh in ((.15,.27,.40),(.25,.31,.63),(.5,.23,.38)):
        ellipse(d,x+w*pos,y+h*.12,w*ww,h*hh,light)
    rect(d,x+w*.16,y+h*.53,w*.64,1,light)
    for _ in range(9):
        xx=x+rng.randint(w//5,max(w//5,w*4//5));yy=y+rng.randint(h//2,max(h//2,h*4//5))
        rect(d,xx,yy,rng.randint(2,6),1,mid)
    rect(d,x+w*.22,bottom-2,w*.44,1,shade0)

def illustrated_clouds(p,ch,style):
    sources=[ROOT/"tools"/"art_sources"/f"cloud{i}.png" for i in range(4)]
    if not all(q.exists() for q in sources):return None
    art=[Image.open(q).convert("RGBA") for q in sources]
    layouts={
        0:[(-28,11,106,0),(99,25,72,2),(203,5,91,1),(333,23,103,3)],
        1:[(20,-1,118,2),(168,5,76,0),(266,-4,93,3),(405,6,83,1)],
        2:[(-34,-2,152,1),(92,2,142,3),(211,-1,170,1),(355,3,148,0)]
    }[style]
    tile=blank(W,90)
    tone=rgba(p["cloud_shadow"] if style==2 else p["cloud"])
    tint=.28 if ch==4 else .16 if ch==3 else .08 if ch==2 else .03
    if style==2:tint=.57
    for x,y,width,i in layouts:
        src=art[i]
        img=src.resize((width,round(src.height*width/src.width)),Image.Resampling.NEAREST)
        px=img.load()
        for yy in range(img.height):
            for xx in range(img.width):
                r,g,b,a=px[xx,yy]
                a=round(a*(.54 if style==1 else 1.0))
                if a: px[xx,yy]=(round(r*(1-tint)+tone[0]*tint),round(g*(1-tint)+tone[1]*tint),round(b*(1-tint)+tone[2]*tint),a)
        # Seamless wrap between first and last columns without duplicating
        # partially visible sides at runtime.
        for delta in (-W,0,W):
            tile.alpha_composite(img,(x+delta,y))
    return tile

def make_clouds(p,ch,style):
    illustrated=illustrated_clouds(p,ch,style)
    if illustrated is not None:return illustrated
    layout={
      0:[(-22,7,93,27),(104,30,63,23),(205,8,84,27),(329,35,100,30)],
      1:[(20,9,113,20),(167,2,65,14),(262,18,104,23),(422,4,85,16)],
      2:[(-32,1,130,36),(75,1,135,37),(208,10,170,36),(351,-5,164,45)],
    }[style]
    def f(im,off):
        d=ImageDraw.Draw(im)
        for x,y,w,h in layout:
            for n in [-W,0,W]:
                cloud_shape(d,off+x+n,y,w,h,p,style)
    return draw_full(f,90)

def far_mountains(d,off,p,ch):
    # Wide clustered peaks; first and last contour heights agree.
    shapes=[
        ([(0,76),(30,52),(55,60),(90,30),(124,61),(150,48),(185,70),(220,56),(257,24),(295,60),(337,45),(365,63),(414,31),(450,62),(480,76)],p["far"]),
        ([(0,104),(28,88),(55,90),(82,70),(118,82),(155,68),(195,83),(240,59),(275,75),(302,64),(340,93),(378,77),(414,59),(460,95),(480,104)],p["ridge"])
    ]
    rng=random.Random(33210 + ch)
    for idx,(points,color) in enumerate(shapes):
        # Irregular 1–3 pixel contour steps; use subtle strata and forest
        # texture rather than giant flat triangular mountains.
        outline=[]
        for j in range(len(points)-1):
            x0,y0=points[j];x1,y1=points[j+1]
            for x in range(x0,x1,2):
                t=(x-x0)/(x1-x0)
                y=round(y0*(1-t)+y1*t+(rng.choice([-2,-1,0,0,1,2]) if x not in (0,480) else 0))
                outline.append((x,y))
        outline.append(points[-1])
        poly(d,[(off+x,y) for x,y in outline]+[(off+480,160),(off,160)],color)
        # The shadow face on each peak reads as angled terrain, and bands
        # suggest a forest. All details preserve the far, lower-contrast value.
        for j in range(1,len(points)-1):
            x,y=points[j];nx,ny=points[j+1];px,py=points[j-1]
            if y<ny and y<py:
                poly(d,[(off+x,y+2),(off+nx,ny+2),(off+x+12,min(139,max(y+15,(y+ny)//2+17))),(off+x+1,y+10)],shade(color,-.055))
        for _ in range(700 if idx==0 else 1100):
            x=rng.randrange(3,W-3)
            k=min(len(outline)-1,x//2)
            top=outline[k][1]
            if top+4>=138: continue
            y=rng.randrange(top+3,139)
            c=shade(color,rng.choice([-.06,-.036,-.025,.03,.055]))
            rect(d,off+x,y,rng.randint(1,4),rng.choice([1,1,2]),c)
    if ch in (1,2):
        # Muted patches of snow/reflection on the upper distant peaks.
        for cx,cy in ((90,30),(257,24),(414,31)):
            poly(d,[(off+cx-10,cy+10),(off+cx,cy),(off+cx+12,cy+11),(off+cx+4,cy+9),(off+cx+1,cy+5),(off+cx-4,cy+10)],mix(p["far"],"#e5f0df",.28))
    # Small staggered woods in front of ridges.
    rng=random.Random(1920+ch)
    for x in range(-10,490,9):
        yy=113+rng.randint(-12,9);hh=rng.randint(15,31);ww=rng.randint(8,18)
        ellipse(d,off+x,yy,ww,hh,p["trees"])
        rect(d,off+x+ww//2,yy+hh-5,2,25,p["trees"])
    rect(d,off,135,480,25,p["trees"])

def distant_openings(x,y,w,h):
    """Half-open façade rectangles; every opening has at least 2px masonry."""
    door=(x+w//2-2,y+h-8,5,8)
    windows=[]
    for yy in range(y+5,y+h-5,7):
        for xx in range(x+4,x+w-4,7):
            if yy+4>y+h-3 or xx+3>x+w-3:
                continue
            if xx+3+2>door[0] and xx<door[0]+door[2]+2 and yy+4+2>door[1]:
                continue
            windows.append((xx,yy,3,4))
    return door,windows

def distant_house(d,x,y,w,h,p,rng,style=0,lit=False):
    wall=mix(p["haze"],p["wall"],.42);roof=mix(p["trees"],p["roof"],.30)
    rect(d,x,y,w,h,wall)
    if style==1:
        rect(d,x-1,y-3,w+2,4,roof)
    else:
        poly(d,[(x-4,y),(x+w//2,y-10),(x+w+4,y)],roof)
    door,windows=distant_openings(x,y,w,h)
    for xx,yy,ww,hh in windows:
        color=mix(p["outline"],p["haze"],.56)
        if lit and rng.random()<.4:
            color=mix(p["far"],"#f4d69c",.45)
        rect(d,xx,yy,ww,hh,color)
    rect(d,*door,roof)

def make_hills(p,ch):
    def f(im,off):
        d=ImageDraw.Draw(im);far_mountains(d,off,p,ch)
        rng=random.Random(1477+ch)
        if ch==1:
            positions=[(5,27,24),(34,32,31),(68,17,20),(100,28,28),(133,25,21),(173,36,43),(213,28,22),(245,26,35),(290,30,27),(323,25,19),(360,32,35),(397,33,20),(434,34,29)]
            for x,w,h in positions:distant_house(d,off+x,144-h,w,h,p,rng,x%3==0)
        elif ch==2:
            # Far tree belts and stepped greenhouse roofs.
            for x in range(0,480,20):
                yy=123+rng.randint(-15,5)
                ellipse(d,off+x-8,yy,34,28,mix(p["ridge"],"#b8a2b0",.35))
            for x in (75,280,395):
                rect(d,off+x,122,44,19,mix(p["wall"],p["haze"],.7))
                poly(d,[(off+x-2,122),(off+x+20,105),(off+x+46,122)],mix(p["roof"],p["haze"],.65))
                for xx in range(x+6,x+44,8): rect(d,off+xx,125,1,14,p["ridge"])
        elif ch==3:
            # River fills the far horizontal band, rippled with aligned pixel marks.
            rect(d,off,127,W,33,mix(p["ridge"],"#719faf",.40))
            for _ in range(120):
                x=rng.randrange(W-9);y=rng.randrange(128,159);w=rng.randint(2,9)
                rect(d,off+x,y,w,1,mix(p["far"],p["cloud"],rng.random()*.4))
            for x in (6,110,205,290,389):
                distant_house(d,off+x,108-rng.randrange(0,16),rng.randrange(30,49),27,p,rng,1)
            # little anchored boats, rendered in subdued far palette
            for x,y in ((72,146),(244,139),(412,150)):
                poly(d,[(off+x,y),(off+x+21,y),(off+x+17,y+4),(off+x+5,y+4)],p["trees"])
                line(d,[(off+x+7,y-7),(off+x+7,y)],p["trees"])
                poly(d,[(off+x+7,y-8),(off+x+15,y-2),(off+x+7,y-2)],p["haze"])
        else:
            for x in range(4,480,36):
                hh=rng.randint(25,58);ww=rng.randint(24,30)
                distant_house(d,off+x,143-hh,ww,hh,p,rng,1,lit=True)
        # Far horizon lip, matched at tile boundary.
        rect(d,off,150,W,10,mix(p["trees"],p["grass0"],.35))
    return draw_full(f)

# --------- scenery building blocks, crisp 1 px cluster art ---------

def fence(d,x,y,w,p,kind=0):
    dark=shade(p["grass0"],-.18);wood=mix(p["roof"],p["wall"],.54) if kind==0 else shade(p["roof"],-.08)
    rect(d,x,y+4,w,2,dark);rect(d,x,y+8,w,2,wood)
    for q in range(x,x+w,8):
        rect(d,q,y,2,14,dark)
        rect(d,q,y,1,11,shade(wood,.22))

def window(d,x,y,w,h,p,light=False,curtain=False):
    border=shade(p["outline"],-.15)
    rect(d,x-2,y-2,w+4,h+4,p["shadow"])
    rect(d,x-1,y-1,w+2,h+2,border)
    rect(d,x,y,w,h,"#f1d29a" if light else mix(p["roofmid"],p["haze"],.28))
    if not light:
        poly(d,[(x,y),(x+w-2,y),(x,y+h-2)],mix(p["rooflight"],"#e7f1e7",.36))
    if curtain:
        rect(d,x+1,y+1,2,h-2,mix(p["wall"],"#ddadbd",.55))
        rect(d,x+w-3,y+1,2,h-2,mix(p["wall"],"#ddadbd",.55))
    rect(d,x+w//2,y,1,h,border)
    rect(d,x,y+h//2,w,1,border)
    rect(d,x-2,y+h,w+4,2,shade(p["wall"],.18))

def roof(d,x,y,w,h,p,style=0):
    dark=shade(p["roof"],-.28);mid=p["roof"];lt=p["roofmid"]
    if style==1: # shed / awning
        poly(d,[(x-4,y+h),(x+4,y),(x+w-1,y),(x+w+5,y+h)],dark)
        poly(d,[(x-3,y+h-2),(x+5,y+1),(x+w-2,y+1),(x+w+3,y+h-2)],mid)
        for xx in range(x+7,x+w,6):
            line(d,[(xx,y+2),(xx-3,y+h-3)],lt)
    else:
        poly(d,[(x-5,y+h),(x+w//2-1,y),(x+w//2+2,y),(x+w+5,y+h)],dark)
        poly(d,[(x-3,y+h-2),(x+w//2,y+2),(x+w+2,y+h-2)],mid)
        # Tiled rows, horizontal eaves and staggered grooves.
        for yy in range(y+6,y+h-1,4):
            t=(yy-y)/h
            L=int(x+w/2 - (w/2+2)*t);R=int(x+w/2+(w/2+2)*t)
            rect(d,L,yy,max(1,R-L),1,lt)
            for xx in range(L+2+(yy%3),R,6):
                rect(d,xx,yy-2,1,2,dark)
        line(d,[(x+1,y+h-3),(x+w//2,y+1),(x+w-1,y+h-3)],p["rooflight"])
    rect(d,x-6,y+h,w+12,3,dark)
    rect(d,x-3,y+h,w+6,1,lt)

def pot(d,x,y,p,small=0):
    scale=1 if not small else .7
    w=8 if not small else 5;h=7 if not small else 5
    ellipse(d,x-2,y+h-2,w+4,3,shade(p["grass0"],-.2))
    rect(d,x,y,w,h,mix(p["accent"],"#8f665c",.35))
    rect(d,x-1,y,w+2,2,shade(p["accent"],.15))
    rect(d,x+w-2,y+2,2,h-2,shade(p["accent"],-.22))
    stem=p["leafd"];line(d,[(x+w//2,y),(x+w//2,y-8 if not small else y-6)],stem)
    ellipse(d,x-3,y-7,7,5,p["leaf"]);ellipse(d,x+w-4,y-10,7,6,p["leafl"])
    if not small:
        cluster(d,x+1,y-10,p["accent"]);cluster(d,x+w-1,y-12,mix(p["accent"],"#fff0d4",.65))

def lamppost(d,x,y,h,p,warm=False):
    stem=shade(p["roof"],-.32);light=p["rooflight"]
    rect(d,x-2,y+h-2,6,3,stem)
    rect(d,x,y+8,3,h-8,stem);rect(d,x,y+8,1,h-8,light)
    rect(d,x-3,y+6,9,3,stem)
    if warm:
        # Restrained single-digit-alpha glaze behind the lantern.
        ellipse(d,x-10,y-9,23,24,(255,213,132,26))
        ellipse(d,x-6,y-5,15,16,(255,222,146,48))
    rect(d,x-3,y-3,9,10,stem)
    rect(d,x-1,y-2,5,8,"#fce4aa" if warm else p["cloud"])
    rect(d,x-1,y-2,1,7,"#fff4d5")
    line(d,[(x-5,y-3),(x+1,y-8),(x+7,y-3)],stem)
    rect(d,x-3,y+7,10,1,p["roofmid"])
    rect(d,x+1,y-9,1,2,stem)

def bench(d,x,y,w,p):
    leg=shade(p["roof"],-.27);wood=mix(p["accent"],"#a48872",.4);lt=shade(wood,.22)
    for xx in (x+2,x+w-5):
        rect(d,xx,y+2,2,14,leg)
        rect(d,xx,y+10,3,6,leg)
    rect(d,x,y,w,6,wood);rect(d,x,y,w,1,lt);rect(d,x,y+4,w,1,shade(wood,-.25))
    rect(d,x-2,y+9,w+4,3,shade(wood,-.16));rect(d,x-2,y+9,w+4,1,lt)

def bicycle(d,x,y,p):
    dark=shade(p["outline"],-.2);metal=p["rooflight"]
    for xx in (x,x+19):
        d.ellipse((xx,y,xx+12,y+12),outline=dark,width=1)
        line(d,[(xx+6,y+2),(xx+6,y+10)],metal)
        line(d,[(xx+2,y+6),(xx+10,y+6)],metal)
    frame=shade(p["accent"],.07)
    line(d,[(x+6,y+6),(x+13,y-2),(x+18,y+6),(x+6,y+6)],frame)
    line(d,[(x+18,y+6),(x+25,y+6),(x+21,y-4),(x+13,y-2),(x+18,y+6)],frame)
    rect(d,x+10,y-4,7,2,dark);rect(d,x+20,y-5,5,1,dark)

def tree(d,x,base,w,h,p,rng,bloom=False,dim=False):
    # Natural asymmetry: irregular four-to-six pixel blossoms/foliage cluster masses.
    trunk=mix(p["outline"],"#8d736d",.55)
    bark=shade(trunk,.22)
    line(d,[(x,base),(x+2,base-h//2),(x-3,base-h+13)],trunk,5)
    line(d,[(x-2,base-1),(x,base-h//2+9),(x-4,base-h+19)],bark,2)
    for dx,dy in ((-w//3,-h*2//3),(w//3,-h*3//4),(-w//5,-h*4//5)):
        line(d,[(x+1,base-h//2),(x+dx,base+dy)],trunk,3)
    dark=("#af7895" if not dim else "#9b8098") if bloom else p["leafd"]
    mid=("#d59ab1" if not dim else "#b5a1ad") if bloom else p["leaf"]
    light=("#f2bdcc" if not dim else "#d4b7c6") if bloom else p["leafl"]
    highlight="#fff1e5" if bloom else shade(light,.20)
    # Cluster silhouette; blocky contours from overlapping low-res ellipses.
    centers=[(-.31,.47,.43),(-.24,.29,.44),(-.07,.18,.45),(.15,.25,.40),(.35,.43,.40),(.13,.52,.43),(-.15,.57,.43)]
    for dx,dy,scale in centers:
        ww=int(w*scale);hh=int(h*.35)
        ellipse(d,x+int(w*dx)-ww//2,base-h+int(h*dy)-hh//2,ww,hh,dark)
    for dx,dy,scale in centers:
        ww=int(w*scale*.86);hh=int(h*.30)
        ellipse(d,x+int(w*dx)-ww//2-1,base-h+int(h*dy)-hh//2-2,ww,hh,mid)
    for dx,dy,scale in centers[:5]:
        xx=x+int(w*dx);yy=base-h+int(h*dy)-5
        ellipse(d,xx-8,yy-6,15,12,light)
        for _ in range(max(3,w//13)):
            px=xx+rng.randint(-7,7);py=yy+rng.randint(-5,4)
            if bloom:
                cluster(d,px,py,rng.choice([light,highlight,mid]))
            else:
                rect(d,px,py,2,1,rng.choice([light,highlight,mid]))
    # shading details in the lower masses, visible branch and small blossoms.
    for _ in range(w//3):
        px=x+rng.randint(-w//3,w//3);py=base-h+rng.randint(int(h*.38),int(h*.59))
        rect(d,px,py,rng.choice([1,2,3]),1,rng.choice([dark,mid,light]))
    if bloom:
        for dx,dy in ((-13,-3),(-6,-5),(7,-2),(12,-4),(17,-1)):
            rect(d,x+dx,base+dy,2,1,light)

def building(d,x,base,w,h,p,rng,kind="home",light=False):
    # Base at local y≈129; road/corridor below is simpler.
    y=base-h;wall=p["wall"];o=p["outline"];sh=p["shadow"];roof_h=17 if w<62 else 21
    ellipse(d,x-8,base-3,w+16,7,shade(p["grass0"],-.20))
    rect(d,x-1,y,w+2,h,o)
    rect(d,x,y,w,h,wall)
    # right-side deeper occlusion and bevel
    rect(d,x+w-7,y+2,7,h-2,sh)
    rect(d,x+1,y+3,3,h-3,shade(wall,.17))
    rect(d,x,y+5,w,3,sh)
    rect(d,x,base-5,w,5,mix(sh,p["grass0"],.22))
    # Horizontal siding or plaster cracks; restrained detail.
    for yy in range(y+12,base-5,10 if kind=="post" else 8):
        for _ in range(3):
            xx=x+rng.randint(3,max(3,w-10));rect(d,xx,yy,rng.randint(2,5),1,shade(wall,-.07))
    roof(d,x,y-roof_h,w,roof_h,p)
    if kind=="post":
        # Landmark post office: two windows, tall inviting door, envelope emblem.
        window(d,x+7,y+12,14,15,p,light)
        window(d,x+w-23,y+12,14,15,p,light)
        dy=base-29
        rect(d,x+w//2-11,dy,23,29,shade(o,-.17))
        rect(d,x+w//2-9,dy+2,19,25,p["roofmid"])
        rect(d,x+w//2,dy+3,1,23,o)
        rect(d,x+w//2-7,dy+4,6,12,mix(p["cloud"],p["rooflight"],.30))
        rect(d,x+w//2+2,dy+4,6,12,mix(p["cloud"],p["rooflight"],.30))
        # Mail emblem (no hardcoded typography) on indigo fascia.
        rect(d,x+w//2-11,y+4,23,13,shade(p["roof"],-.08))
        rect(d,x+w//2-7,y+7,15,8,"#f9e9be")
        line(d,[(x+w//2-7,y+7),(x+w//2,y+12),(x+w//2+7,y+7)],p["accent"])
        rect(d,x+w//2-17,base-2,35,3,shade(wall,.13))
        pot(d,x+3,base-8,p);pot(d,x+w-12,base-8,p)
    elif kind=="shop":
        if h>=55:
            window(d,x+5,y+11,14,13,p,light)
            window(d,x+w-19,y+11,11,13,p,light)
        # Striped canopy casts a little shade onto display window panes.
        ay=base-27
        rect(d,x-3,ay,w+6,5,p["accent"])
        for xx in range(x-2,x+w+3,8):rect(d,xx,ay,4,6,shade(p["wall"],.20))
        rect(d,x-2,ay+6,w+4,2,shade(o,-.2))
        window(d,x+5,ay+11,max(10,w//2-6),10,p,light,True)
        rect(d,x+w-15,ay+9,10,18,shade(p["roof"],-.19));rect(d,x+w-13,ay+11,6,9,p["rooflight"])
        pot(d,x+2,base-7,p,1)
    else:
        for xx in (x+6,x+w-18):
            window(d,xx,y+11,12,14,p,light,True)
        if h >= 64 and w >= 58:
            window(d,x+w//2-6,y+31,12,10,p,light)
        ax=x+w//2-6
        rect(d,ax,base-19,13,19,shade(p["roof"],-.1))
        rect(d,ax+2,base-17,9,17,mix(p["wall"],p["accent"],.45))
        rect(d,ax+3,base-15,7,5,p["roofmid"])
        rect(d,ax+9,base-9,1,1,"#eacb9b")
        rect(d,ax-3,base-1,19,2,shade(wall,.12))
        pot(d,x+3,base-6,p,1)
    # thin gutter and drainpipe unify buildings
    rect(d,x+w-2,y+2,2,h-4,p["roof"])

def greenhouse(d,x,base,w,h,p):
    y=base-h
    frame=shade(p["roof"],-.10);glass=mix(p["haze"],"#d7ecda",.42)
    poly(d,[(x,y+8),(x+w//2,y-11),(x+w,y+8),(x+w,base),(x,base)],glass)
    # Glass panels alternate cool luminance to show internal plant silhouettes.
    for xx in range(x+5,x+w-3,12):
        rect(d,xx,y+8,10,h-11,mix(glass,p["rooflight"],.17 if xx%4 else .35))
        ellipse(d,xx+2,base-13,7,9,mix(p["leaf"],glass,.46))
    rect(d,x,y+8,w,3,frame);rect(d,x,base-3,w,3,frame)
    for xx in range(x,x+w+1,12):rect(d,xx,y+8,2,h-8,frame)
    line(d,[(x-3,y+8),(x+w//2,y-12),(x+w+3,y+8)],frame,2)
    line(d,[(x+w//2,y-12),(x+w//2,y+7)],frame)
    for xx in range(x+13,x+w-7,13):
        line(d,[(x+w//2,y-10),(xx,y+8)],p["roofmid"])
    rect(d,x+w//2-6,base-21,13,21,frame)
    rect(d,x+w//2-4,base-19,9,17,glass);rect(d,x+w//2,base-19,1,17,frame)

def station(d,x,base,w,h,p,rng):
    y=base-h;frame=shade(p["roof"],-.11);wall=p["wall"];sh=p["shadow"]
    rect(d,x,y,w,h,sh);rect(d,x+2,y+2,w-4,h-4,wall)
    rect(d,x,y+7,w,3,p["rooflight"])
    roof(d,x,y-23,w,23,p,style=1)
    # Platform station with glass ticket windows and lit entry.
    # Clear space for central clock/entry and the canopy lip.
    for xx in range(x+8,x+w-19,24):
        if xx+18 <= x+w//2-16 or xx-2 >= x+w//2+16:
            if y+34 <= base-32:
                window(d,xx,y+14,16,18,p,True)
    rect(d,x+w//2-14,base-25,28,25,frame);rect(d,x+w//2-11,base-22,22,20,"#f7d99c")
    for xx in [x+w//2-3,x+w//2+2]:rect(d,xx,base-21,1,20,frame)
    rect(d,x-2,base-1,w+4,4,p["roofmid"])
    # Station clock
    ellipse(d,x+w//2-9,y-5,18,18,frame)
    ellipse(d,x+w//2-7,y-3,14,14,"#f8e5bf")
    line(d,[(x+w//2,y+4),(x+w//2+4,y+2)],frame)
    line(d,[(x+w//2,y+4),(x+w//2,y)],frame)
    rect(d,x+w//2,y+4,1,1,frame)
    # Platform striped canopy and supports.
    ay=base-31
    poly(d,[(x-9,ay),(x+w+10,ay),(x+w+16,ay+9),(x-15,ay+9)],frame)
    rect(d,x-12,ay+8,w+24,2,p["rooflight"])
    for xx in (x-7,x+8,x+w-8,x+w+8):
        rect(d,xx,ay+10,2,base-ay-10,frame)
        rect(d,xx-2,base-3,5,3,frame)

def illustrated_near(p,ch,art):
    # Foreground cutout strips generated specifically for this game and imported
    # at native-pixel resolution. They sit behind the actors and their collision.
    # Texture edge gutters and the authored garden/path base make repeat seamless.
    im=blank(W,160)
    d=ImageDraw.Draw(im);rng=random.Random(14660+ch)
    rect(d,0,120,W,40,p["grass0"])
    rect(d,0,131,W,4,p["grass1"])
    spatter(d,rng,(0,121,W,13),230,[p["grass0"],p["grass1"],p["grass2"]])
    if ch in (2,3):
        # Highly subdued fence/stone lip behind the cutouts.
        rect(d,0,115,W,3,p["rooflight"])
        for x in range(0,W,14):
            rect(d,x,115,1,17,p["outline"])
        rect(d,0,124,W,2,p["roofmid"])
    im.alpha_composite(art,((W-art.width)//2,134-art.height))
    rect(d,0,135,W,25,p["path"])
    rect(d,0,135,W,1,p["grass2"])
    rect(d,0,138,W,1,shade(p["path"],-.08))
    for y in (144,154):
        rect(d,0,y,W,1,shade(p["path"],-.08))
        for x in range(-10+(y%3)*5,481,24):rect(d,x,y,1,10,shade(p["path"],-.07))
    for _ in range(60):
        xx=rng.randrange(W-2);yy=rng.randrange(139,160)
        rect(d,xx,yy,rng.randint(1,2),1,shade(p["path"],.065))
    rect(d,0,158,W,2,shade(p["path"],-.16))
    if ch==2:
        for xx in range(0,W,7):
            if rng.random()>.45:rect(d,xx+rng.randrange(0,4),rng.randrange(132,135),2,1,"#e4b2c5")
    if ch==3:
        for x,y,w in ((30,140,8),(96,150,14),(161,142,11),(305,153,17),(411,139,12)):
            rect(d,x,y,w,1,mix(p["path"],"#d4dbd6",.27))
    return im

def make_near(p,ch):
    source=ROOT/"tools"/"art_sources"/f"c{ch}.png"
    if source.exists():
        art=Image.open(source).convert("RGBA")
        if art.width<=W and art.height<=134:
            return illustrated_near(p,ch,art)
    def f(im,off):
        d=ImageDraw.Draw(im);rng=random.Random(14610+ch)
        base=132
        # The street beyond the actors: quiet colors, flat horizontal lane.
        rect(d,off,121,W,39,p["grass0"])
        rect(d,off,134,W,26,p["path"])
        rect(d,off,134,W,2,p["grass2"])
        rect(d,off,138,W,2,shade(p["path"],-.09))
        # Distant grass and bits of lawn behind foreground walkway.
        spatter(d,rng,(off,122,W,12),180,[p["grass0"],p["grass1"],p["grass2"]])
        if ch==1:
            # Cozy varied blocks; actual landmarks are intentionally unique.
            for xx in (25,141,228,374):
                tree(d,off+xx,base-1,48,68,p,rng,bloom=xx==141,dim=True)
            building(d,off+38,base,64,55,p,rng,"home")
            building(d,off+164,base,78,68,p,rng,"post")
            building(d,off+270,base,59,49,p,rng,"shop")
            building(d,off+402,base,65,58,p,rng,"home")
            for xx in (113,255,355,471):
                fence(d,off+xx,base-15,23 if xx<470 else 11,p)
            # phone wires, poles, garden fixtures produce a believable town
            for xx in (12,345):lamppost(d,off+xx,72,62,p)
            for xx in (118,368):bench(d,off+xx,114,26,p)
            bicycle(d,off+287,121,p);bicycle(d,off+425,120,p)
            # flower bed under some windows
            for xx in (70,197,304):
                rect(d,off+xx,129,20,4,shade(p["grass0"],-.14))
                for j in range(6):
                    cluster(d,off+xx+2+j*3,127+rng.randrange(0,2),mix(p["accent"],"#f3d19f",.22))
        elif ch==2:
            # Park greenhouse: framed by a mature avenue of cherry trees.
            for xx,ww,hh in ((15,56,78),(100,60,85),(202,47,65),(320,59,78),(452,65,90)):
                tree(d,off+xx,base-1,ww,hh,p,rng,bloom=True)
            greenhouse(d,off+228,base,81,49,p)
            # Small park pond below trees; planted grasses and reflected pink blooms.
            for xx in (47,135,352):
                ellipse(d,off+xx,base-8,35,9,mix(p["roofmid"],"#9fc3bf",.45))
                rect(d,off+xx+6,base-4,18,1,p["rooflight"])
            for xx in (61,168,369):
                bench(d,off+xx,113,29,p)
            for xx in (33,184,334):lamppost(d,off+xx,78,56,p)
            # old red wooden park gate, restrained original design.
            frame=shade(p["accent"],-.15)
            for xx in (388,425):
                rect(d,off+xx,84,5,48,frame);rect(d,off+xx,84,2,48,shade(frame,.22))
            poly(d,[(off+378,80),(off+439,80),(off+435,85),(off+382,85)],shade(frame,-.2))
            rect(d,off+381,91,56,4,frame);rect(d,off+403,85,17,5,mix(p["accent"],p["wall"],.5))
            for j in range(60):
                xx=rng.randrange(5,W-3);yy=rng.randrange(126,133)
                rect(d,off+xx,yy,2,1,rng.choice(["#e7aac0","#f6d4d5",p["grass2"]]))
        elif ch==3:
            # Waterfront wall and canal: arches, stone textures, wet metal fences.
            rect(d,off,105,W,27,mix(p["wall"],p["shadow"],.28))
            rect(d,off,105,W,3,shade(p["rooflight"],.11))
            for yy in range(109,131,6):
                rect(d,off,yy,W,1,p["shadow"])
                for xx in range((yy//6%2)*9,W,18):
                    rect(d,off+xx,yy,1,6,p["shadow"])
            # Low railing runs along the river, interrupting at pier.
            for xx,w in ((0,110),(173,125),(345,135)):
                fence(d,off+xx,92,w,p,1)
            # River stair access and dock bollards.
            for xx in (118,312):
                for step in range(4):
                    rect(d,off+xx+step*4,102+step*6,40-step*8,5,p["shadow"])
                    rect(d,off+xx+step*4,102+step*6,40-step*8,1,p["rooflight"])
                for dx in (-4,46):
                    rect(d,off+xx+dx,119,4,13,shade(p["roof"],-.18))
                    rect(d,off+xx+dx-1,118,6,2,p["rooflight"])
            # Station keeper's small blue-gray hut.
            building(d,off+205,base,55,48,p,rng,"home")
            # River lookout tower / lighthouse silhouette.
            xx=off+431
            poly(d,[(xx,base),(xx+17,base),(xx+13,58),(xx+4,58)],p["wall"])
            rect(d,xx+9,65,3,59,p["shadow"])
            rect(d,xx+3,83,11,5,p["accent"]);rect(d,xx+1,104,15,5,p["accent"])
            rect(d,xx+3,55,12,10,shade(p["roof"],-.2));rect(d,xx+5,57,8,6,"#dfd5a7")
            poly(d,[(xx+1,55),(xx+9,47),(xx+17,55)],p["roof"])
            for xx in (75,182,296,402):
                lamppost(d,off+xx,79,54,p,True)
            for xx in (40,270,380):bench(d,off+xx,116,25,p)
        else:
            # Evening railway: platforms, station clock, distant train windows.
            rect(d,off,104,W,24,mix(p["roof"],p["shadow"],.55))
            rect(d,off,105,W,2,p["rooflight"]);rect(d,off,127,W,2,p["roofmid"])
            # stationary glimpses of the train through platform openings.
            train=mix(p["wall"],"#bba9a5",.28);train_dark=shade(p["outline"],-.12)
            rect(d,off+5,93,470,27,train)
            rect(d,off+5,95,470,3,p["roof"])
            rect(d,off+5,116,470,3,train_dark)
            for xx in range(14,470,20):
                rect(d,off+xx,101,14,11,train_dark)
                rect(d,off+xx+1,102,12,8,"#e5c5a3")
                rect(d,off+xx+7,102,1,7,p["shadow"])
            for xx in (28,72,359,445):
                ellipse(d,off+xx,119,8,6,train_dark)
            station(d,off+150,base,120,66,p,rng)
            building(d,off+10,base,67,52,p,rng,"shop",True)
            building(d,off+390,base,63,48,p,rng,"home",True)
            for xx in (98,298,365):lamppost(d,off+xx,71,63,p,True)
            for xx in (111,321):bench(d,off+xx,116,26,p)
            # Track crosshatch in the distance and stationary fence.
            for xx,w in ((0,90),(287,70),(459,21)):
                fence(d,off+xx,base-12,w,p,1)
            for xx in (83,277,371):
                pot(d,off+xx,base-7,p)
        # Intentional low-detail play corridor behind collision sprites: few stones
        # and grass tufts, relief near edge. Fine art never resembles a hazard here.
        rect(d,off,140,W,20,p["path"])
        # block joints fade near far edge (horizontally repeatable)
        for y in (144,154):
            rect(d,off,y,W,1,shade(p["path"],-.08))
            for x in range(-10+(y%3)*5,481,24):rect(d,off+x,y,1,10,shade(p["path"],-.07))
        for _ in range(55):
            xx=rng.randrange(W-2);yy=rng.randrange(140,160)
            rect(d,off+xx,yy,rng.randint(1,2),1,shade(p["path"],.05))
        rect(d,off,158,W,2,shade(p["path"],-.16))
    return draw_full(f)

def make_ground(p,ch):
    im=blank(W,30);d=ImageDraw.Draw(im);rng=random.Random(1431+ch)
    rect(d,0,0,W,3,p["curb"]);rect(d,0,3,W,2,shade(p["road0"],.16));rect(d,0,5,W,16,p["road0"])
    rect(d,0,21,W,2,shade(p["road1"],-.10));rect(d,0,23,W,7,p["soil"])
    # Pavers, lightly dithered, exactly periodic. Contrast stays below lane UI.
    for row in range(2):
        y=5+row*8
        for x in range(-12 if row else 0,W,24):
            rect(d,x+1,y+1,22,6,shade(p["road0"],rng.uniform(-.06,.08)))
            rect(d,x+1,y+1,22,1,shade(p["road0"],.14))
            rect(d,x,y,1,7,p["road1"]);rect(d,x,y+7,24,1,p["road1"])
    spatter(d,rng,(0,24,W,6),225,[shade(p["soil"],-.1),shade(p["soil"],.08),shade(p["soil"],.19)])
    if ch==3:
        # reflected glimmers, no half-transparent effects in actor silhouette band.
        for x,y,w in ((30,11,8),(96,17,14),(161,8,11),(212,13,5),(305,18,17),(411,8,12)):
            rect(d,x,y,w,1,mix(p["road0"],"#dae9df",.35))
    if ch==2:
        for x,y,c in ((22,0,"#edbdd1"),(172,2,"#f3d3da"),(291,1,"#e1abc6"),(447,2,"#f5cbd5")):
            rect(d,x,y,2,1,c)
    return im

# ----- Original high-contrast interactive art, same footprints as v13. -----
def props():
    o="#342c40";brown="#765044";light="#b78763";shadow="#4f3a40"
    for i,suffix in enumerate("abc"):
        im=blank(30,36);d=ImageDraw.Draw(im)
        ellipse(d,1,31,28,4,(36,36,44,92))
        # Thick timber stand, cross beam and bolts
        rect(d,3,5,24,4,o);rect(d,4,5,22,2,light)
        for x in (5,23):
            rect(d,x-1,8,5,23,o);rect(d,x,9,3,20,brown);rect(d,x,9,1,20,light)
            rect(d,x-3,29,9,4,o);rect(d,x-2,29,7,2,brown)
        rect(d,7,8,16,1,shadow)
        # Three animation frames; left uniform cloth and smaller towel moving in breeze.
        shift=[0,1,-1][i]
        poly(d,[(9,10),(16,10),(18+shift,23),(12+shift,25),(8+shift,21)],o)
        poly(d,[(10,11),(15,11),(17+shift,22),(12+shift,24),(9+shift,21)],"#d16c68")
        rect(d,10,11,5,2,"#f3aa96")
        line(d,[(11,13),(12+shift,21),(15+shift,22)],"#9c4e5c")
        poly(d,[(18,9),(22,9),(23-shift,20),(18-shift,21)],o)
        poly(d,[(19,10),(21,10),(22-shift,19),(19-shift,20)],"#f5d480")
        rect(d,19,10,2,2,"#ffedb0")
        for x in (9,16,19,22):rect(d,x,9,1,3,"#7b5546")
        save(im,ASSETS/f"hanger_{suffix}.png")
    for i,suffix in enumerate("ab"):
        im=blank(26,20);d=ImageDraw.Draw(im)
        ellipse(d,2,16,22,3,(36,36,44,85))
        # dog, readable silhouette; wag variation retains collision bounds.
        poly(d,[(5,6),(7,4),(12,5),(16,6),(20,5),(23,7),(22,13),(19,14),(19,17),(16,17),(15,13),
                (10,13),(9,17),(6,17),(6,12),(4,11),(3,9)],o)
        poly(d,[(6,6),(8,5),(12,6),(16,7),(20,6),(22,8),(21,12),(18,13),(18,16),(17,16),(16,12),
                (10,12),(8,16),(7,16),(7,11),(5,10),(4,9)],"#c1845f")
        poly(d,[(4,6),(4,3),(7,2),(9,4),(10,7),(8,11),(4,11),(2,9),(2,7)],o)
        poly(d,[(5,6),(5,4),(7,3),(8,5),(9,7),(7,10),(4,10),(3,8)],"#dcad82")
        rect(d,5,6,1,1,"#332739");rect(d,2,8,2,2,"#382a36")
        rect(d,8,10,2,3,"#b15358");rect(d,8,13,1,1,"#f3ce88")
        rect(d,11,7,7,2,"#e4b58a");rect(d,12,10,5,2,"#e6c69c")
        tail_y=3 if i==0 else 6
        line(d,[(20,7),(24,tail_y),(24,tail_y-1)],o,3)
        line(d,[(20,7),(24,tail_y)],"#c1845f",1)
        save(im,ASSETS/f"dog_{suffix}.png")
    for i,suffix in enumerate("ab"):
        im=blank(16,28);d=ImageDraw.Draw(im)
        ellipse(d,0,24,16,4,(36,36,44,92))
        rect(d,6,16,5,10,o);rect(d,7,17,3,8,brown);rect(d,7,17,1,8,light)
        rect(d,4,24,9,3,o);rect(d,5,24,7,1,brown)
        poly(d,[(2,5),(4,2),(12,2),(14,5),(14,16),(2,16)],o)
        poly(d,[(3,5),(5,3),(11,3),(13,5),(13,15),(3,15)],"#54788b")
        rect(d,4,5,8,3,"#8cacb3");rect(d,4,9,8,5,"#d9e6d8")
        rect(d,5,10,6,1,"#3c5064")
        rect(d,12,7,1,8,"#39566c")
        rect(d,13,5 if i==0 else 3,2,6,"#ce7470")
        rect(d,14,6 if i==0 else 4,1,2,"#edb3a0")
        save(im,ASSETS/f"mailbox_{suffix}.png")
    # Letter: red wax detail, tiny light rim survives pixel scaling.
    im=blank(12,9);d=ImageDraw.Draw(im)
    rect(d,0,1,12,7,"#7b5c52");rect(d,1,1,10,6,"#fff0bf");rect(d,1,2,10,1,"#fff9e6")
    line(d,[(1,2),(6,5),(10,2)],"#c9a77c");line(d,[(1,6),(4,4)],"#ddbd89");line(d,[(10,6),(8,4)],"#ddbd89")
    rect(d,5,4,3,2,"#cc6c70");rect(d,5,4,1,1,"#ffc4ad")
    save(im,ASSETS/"mail.png")
    # Stamp: serration, shaded border, original flower emblem.
    im=blank(16,14);d=ImageDraw.Draw(im)
    rect(d,2,1,12,12,"#806e66")
    for y in (2,5,8,11):rect(d,0,y,16,2,"#f7deb4")
    for x in (2,5,8,11):rect(d,x,0,2,14,"#f7deb4")
    rect(d,2,1,12,12,"#fff1d7");rect(d,3,2,10,10,"#7eb2ac")
    cluster(d,8,7,"#f3becb",2);rect(d,8,7,2,2,"#f5da82");rect(d,9,9,1,2,"#68948b")
    rect(d,4,3,1,3,"#b8d7bd")
    save(im,ASSETS/"stamp.png")
    # Red postal delivery box, distinct shape/color and envelope sign above.
    im=blank(30,36);d=ImageDraw.Draw(im)
    ellipse(d,4,29,23,6,(32,31,44,94))
    rect(d,10,16,10,14,o);rect(d,11,17,8,12,"#b75761")
    rect(d,11,19,2,10,"#dc8076");rect(d,17,17,2,12,"#864654")
    rect(d,7,28,16,4,o);rect(d,8,28,14,2,"#a75a5c")
    poly(d,[(5,8),(8,3),(22,3),(25,8),(25,19),(5,19)],o)
    poly(d,[(6,8),(9,4),(21,4),(24,8),(24,18),(6,18)],"#c45e64")
    rect(d,7,8,16,2,"#f4a58a");rect(d,8,11,14,3,"#6d3c46")
    rect(d,10,12,10,1,"#fff0c5");rect(d,9,15,12,2,"#f4bc8b")
    # white-mail icon / highlight near upper-right corner
    rect(d,22,2,6,5,"#f9d38b");line(d,[(22,2),(25,5),(27,2)],"#9d665e")
    cluster(d,4,4,"#f4dd95");cluster(d,26,22,"#f4dd95")
    save(im,ASSETS/"delivery_box.png")

    for name,sz in (("crate",(24,26)),("puddle",(32,10)),("barrier",(32,24))):
        im=blank(*sz);d=ImageDraw.Draw(im);w,h=sz
        if name=="crate":
            ellipse(d,1,h-5,w-2,4,(36,36,44,90));rect(d,2,3,w-4,h-7,o)
            rect(d,3,4,w-6,h-9,"#b18a64");rect(d,3,4,w-6,2,"#e0b882")
            for yy in range(8,h-5,5):rect(d,3,yy,w-6,1,"#89644e")
            line(d,[(4,5),(w-5,h-6)],o,3);line(d,[(4,5),(w-5,h-6)],"#d4ae78")
            rect(d,5,7,2,2,"#e5c58d");rect(d,w-7,h-9,2,2,"#e5c58d")
        elif name=="puddle":
            ellipse(d,0,2,w,8,"#466b84");ellipse(d,2,3,w-4,5,"#759eb0")
            rect(d,5,4,20,1,"#bfe0df");rect(d,10,6,9,1,"#9dc4c9")
            rect(d,4,3,4,1,"#e6e6db");rect(d,25,4,3,1,"#e6e6db")
        else:
            ellipse(d,1,h-4,w-2,3,(36,36,44,90))
            for xx in (5,w-8):rect(d,xx,4,3,h-7,o);rect(d,xx-2,h-4,7,3,o)
            rect(d,1,4,w-2,12,o);rect(d,2,5,w-4,9,"#d88d65")
            for xx in range(2,w-3,8):
                poly(d,[(xx,5),(min(xx+3,w-3),5),(max(2,xx-2),14),(max(2,xx-5),14)],"#f6dbc2")
            rect(d,2,5,w-4,1,"#f5d7a4")
        save(im,ASSETS/f"obstacle_{name}.png")

def compose(ch):
    files=DIST/f"c{ch}"; out=Image.open(files/"sky.png").convert("RGBA")
    for name,y in (("sun",0),("high_clouds",4),("clouds",14),("hills",80),("near",80),("ground",240)):
        out.alpha_composite(Image.open(files/f"{name}.png").convert("RGBA"),(0,y))
    return out

def main():
    for ch,p in P.items():
        folder=DIST / f"c{ch}"
        for name,im in [
          ("sky",make_sky(p,ch)),("sun",make_sun(p,ch)),("clouds",make_clouds(p,ch,0)),
          ("high_clouds",make_clouds(p,ch,1)),("storm_clouds",make_clouds(p,ch,2)),
          ("hills",make_hills(p,ch)),("near",make_near(p,ch)),("ground",make_ground(p,ch))
        ]:save(im,folder/f"{name}.png")
    props()
    docs=ROOT/"docs"/"visuals";docs.mkdir(parents=True,exist_ok=True)
    sheets=Image.new("RGB",(960,540),"#252b43")
    for ch in P:
        im=compose(ch)
        sheets.paste(im.convert("RGB"),(((ch-1)%2)*480,((ch-1)//2)*270))
        im.save(docs/f"district{ch}-composite.png",optimize=True)
    sheets.save(docs/"districts-contact.png",optimize=True)
    print("Generated 32 authored district layers and 13 interactive prop textures.")
if __name__ == "__main__":main()
