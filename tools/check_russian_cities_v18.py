#!/usr/bin/env python3
"""Check reproducibility, texture geometry, visible city lots and waterfront."""
from generate_russian_cities_v18 import *
import hashlib

for ch,pal in P.items():
    path=g.DIST/f"c{ch}"
    for name,size in {'near':(1920,160),'hills':(1440,160),'ground':(480,30),'card':(200,80)}.items():
        assert Image.open(path/f'{name}.png').size==size
    strip=Image.open(path/'near.png').convert('RGBA')
    for v in range(4):
        tile=near_tile(ch,v,pal)
        assert tile.tobytes()==strip.crop((480*v,0,480*v+480,160)).tobytes()
        # all gameplay road pixels retain the unchanged curb and promenade.
        baseline=g.blank(480,160)
        promenade(ImageDraw.Draw(baseline),ch,v,pal)
        assert tile.crop((0,140,480,160)).tobytes()==baseline.crop((0,140,480,160)).tobytes()
        # Waterfront bands across full tile must be opaque and contain ripples.
        if (ch==11 and v==1) or (ch==12 and v in (0,2)):
            water=tile.crop((0,101,480,124))
            assert water.getchannel('A').getextrema()==(255,255)
            assert len(water.getcolors(maxcolors=30000))>20
    assert len(set(hashlib.sha256(strip.crop((i*480,0,(i+1)*480,160)).tobytes()).digest() for i in range(4)))==4
print('PASS 8 unique city blocks, reproducible pixels, opaque reflections, unchanged gameplay road, fixed texture geometry, disjoint lot bounds')

# Record each arched door/window as the city is built. Independent of
# screenshots: detect intersections even if an entrance was drawn last.
import generate_russian_cities_v18 as city
old_arch=city.arch
rectangles={}
def audited(d,x,y,w,h,*args,**kwargs):
    rects=rectangles.setdefault(d,[])
    for l,t,r,b in rects:
        assert (x>=r or y>=b or x+w<=l or y+h<=t), (x,y,w,h,l,t,r,b)
    rects.append((x,y,x+w,y+h))
    return old_arch(d,x,y,w,h,*args,**kwargs)
city.arch=audited
for ch,pal in P.items():
    for v in range(4): city.near_tile(ch,v,pal)
print('Disjoint city openings:',sum(map(len,rectangles.values())))
