#!/usr/bin/env python3
"""Original city sprites drawn by code; no reference photograph pixels used.
Generation starts with disjoint building lots. The river is a separate
horizontal band, with compressed reflections of the far bank only.
"""
from generate_russian_cities_v17 import *


def lot(im, x, width, draw, *args):
    assert x>=0 and x+width<=W
    local=g.blank(width,160)
    draw(ImageDraw.Draw(local), *args)
    assert local.getbbox() is not None
    a,b,c,e=local.getbbox()
    assert a>=2 and c<=width-2, (draw.__name__,x,width,local.getbbox())
    im.alpha_composite(local,(x,0))

def gable(d,x,y,w,bottom,col,roof,kind=0):
    shade=g.shade(col,-.28); light=g.shade(col,.34)
    brick(d,x,y+24,w,bottom-y-24,col,light,shade,6)
    # Stair-step Flemish gable or narrow triangular Dutch roof.
    if kind%2==0:
        third=w//5
        for i in range(5):
            xx=x+i*third//2; yy=y+22-i*5; ww=w-i*third
            if ww>2:
                rc(d,xx,yy,ww,8,O);rc(d,xx+1,yy+1,ww-2,6,col);rc(d,xx-1,yy,ww+2,2,CREAM)
        rc(d,x+w//2-2,y-3,5,9,roof)
    else:
        p(d,[(x-3,y+28),(x+w//2,y),(x+w+3,y+28)],O)
        p(d,[(x+2,y+27),(x+w//2,y+4),(x+w-2,y+27)],roof)
        ln(d,[(x+2,y+27),(x+w//2,y+4),(x+w-2,y+27)],CREAM,2)
    arch(d,x+w//2-4,y+15,9,12,CREAM)
    # Allocate the entrance first. All other openings must be fully
    # inside their floor and must leave room for the frame of the door.
    door = (x+w//2-6,bottom-21,13,18)
    for xx in [x+2,x+w-4]:rc(d,xx,y+29,2,bottom-y-30,CREAM)
    for yy in range(bottom-19,y+29,-20):
        rc(d,x+4,yy-3,w-8,1,light)
        for dx in range(7,w//2-11,17):
            for xx in (x+dx,x+w-dx-10):
                if yy+15>=door[1] and xx+13>door[0] and xx<door[0]+16: continue
                arch(d,xx,yy,10,14,CREAM)
    arch(d,*door,CREAM,"#6c5552")
    rc(d,x-1,bottom-2,w+2,3,CREAM)

def rich_gable(d,x,y,w,bottom,col,roof,kind):
    gable(d,x,y,w,bottom,col,roof,kind)
    rc(d,x-2,bottom-2,w+4,2,"#afada5")

def classical(d,x,y,w,bottom,col,roof):
    h=bottom-y
    rc(d,x,y+7,w,h-7,O);rc(d,x+1,y+8,w-2,h-9,col)
    p(d,[(x-2,y+8),(x+w//2,y-10),(x+w+2,y+8)],O)
    p(d,[(x+2,y+7),(x+w//2,y-7),(x+w-2,y+7)],roof)
    rc(d,x,y+8,w,3,WHITE);rc(d,x,bottom-3,w,3,WHITE)
    for yy in range(bottom-21,y+12,-21):
        rc(d,x+2,yy-3,w-4,2,WHITE)
        for i in range(1,(w-10)//38+1):
            for xx in (x+w//2-i*19-5, x+w//2+i*19-5):
                arch(d,xx,yy,11,16,WHITE)
                rc(d,xx-4,yy-1,2,18,CREAM)
    arch(d,x+w//2-6,bottom-22,13,19,WHITE,"#635952")

def clock_tower(d,x,y,bottom,w):
    cx=x+w//2
    brick(d,x,y+66,w,bottom-y-66,"#a45b4a","#c77d63","#78434a")
    for yy in [y+67,y+90,bottom-4]:
        rc(d,x-2,yy,w+4,3,WHITE)
    for xx in [x+4,x+w-5]:
        rc(d,xx,y+70,2,bottom-y-73,REDL)
    brick(d,x+7,y+30,w-14,38)
    for xx in [x+8,x+w-10]:
        rc(d,xx,y+30,2,40,WHITE)
    clock(d,cx,y+54,11)
    for xx in [cx-9,cx+3]:
        arch(d,xx,y+31,7,10)
    spire(d,x+7,y+2,w-14,30,"#437568")
    star(d,cx,y-2)
    arch(d,cx-8,bottom-28,17,27)
    rc(d,cx-15,bottom-1,31,2,WHITE)

def yoshkar_tower(d,x,y,bottom,w):
    cx=x+w//2
    brick(d,x,y+57,w,bottom-y-57,"#aa614a","#d48c66","#814a46")
    for xx in [x+4,x+w-6]:
        rc(d,xx,y+62,3,bottom-y-66,WHITE)
        rc(d,xx+1,y+64,1,bottom-y-70,REDL)
    for yy in [y+57,y+81,y+105,bottom-3]:
        if yy<bottom:rc(d,x-3,yy,w+6,3,CREAM)
    # Annunciation-style narrow octagonal green spire, glazed clock
    # chamber, cream stone Gothic window surrounds.
    brick(d,x+9,y+31,w-18,26)
    for xx in [x+9,x+w-12]:
        rc(d,xx,y+29,3,30,CREAM)
    for xx in [cx-11,cx+5]:
        arch(d,xx,y+32,8,12)
    spire(d,x+7,y+3,w-14,28,"#407361")
    star(d,cx,y-1)
    clock(d,cx,y+53,10)
    arch(d,cx-8,y+69,17,19,WHITE)
    arch(d,cx-7,bottom-19,15,19,WHITE)
    for xx in [x+9,x+w-16]:
        rc(d,xx,bottom-12,5,10,"#8c5548")
    rc(d,x-2,bottom-1,w+4,2,CREAM)

def moscow_basil(d,x,y,bottom):
    # Deliberately separate the cupola silhouettes and place each in
    # its own vertical drum. Decorative diagonal bands use clipped
    # masks, so painted details never leak into neighboring domes.
    centers=[(x+14,y+41,23,23,"#b98548"),(x+40,y+17,28,33,"#4d9b80"),
             (x+99,y+13,27,34,"#496fae"),(x+124,y+40,23,25,"#a44b57")]
    for ix,(cx,yy,w,h,col) in enumerate(centers):
        drum=yy+h
        brick(d,cx-9,drum,19,bottom-drum,RED,REDL,REDD)
        for ty in range(drum+4,bottom-12,19):arch(d,cx-4,ty,9,15)
        for oy in [0,20]:
            if drum+oy<bottom:rc(d,cx-10,drum+oy,21,2,CREAM)
        onion(d,cx,yy,w,h,col,0 if ix%2 else 1)
    # Slender central tent and gilt cupola.
    cx=x+69
    brick(d,cx-13,y+50,27,bottom-y-50,RED,REDL,REDD)
    spire(d,cx-13,y+7,27,43,"#b25945")
    onion(d,cx,y-3,11,13,GOLD,2)
    for yy in [y+51,y+76,bottom-5]:
        rc(d,cx-15,yy,31,3,CREAM)
    arch(d,cx-5,y+59,11,16)
    arch(d,cx-7,bottom-22,15,22)
    rc(d,x,bottom-2,139,3,WHITE)

def bench(d,x,y):
    rc(d,x+2,y+6,2,6,"#596c73")
    rc(d,x+21,y+6,2,6,"#596c73")
    rc(d,x,y,25,2,"#bd8e69")
    rc(d,x,y+3,25,2,"#986d57")
    rc(d,x-1,y+7,27,2,"#ba906c")
    rc(d,x,y+9,25,1,"#695f5c")

def planting(d,x,y,w=27):
    rc(d,x,y,w,5,"#ad9e91")
    rc(d,x+1,y-2,w-2,3,"#6d9972")
    for i in range(2,w-2,4):
        rc(d,x+i,y-3,2,2,"#d78591")
        rc(d,x+i+1,y-4,1,1,"#f4d5b4")

def cathedral(d,x,y,bottom):
    # central red-brick octagon with five gold cupolas, stepped porches.
    brick(d,x+9,y+59,110,bottom-y-59,"#af6654","#d89976","#824f52")
    for dx,dy,ww,hh in [(18,37,21,24),(42,23,20,27),(94,35,21,24),(115,46,17,18)]:
        cx=x+dx
        drum_top=y+dy+hh
        brick(d,cx-8,drum_top,17,bottom-drum_top-4)
        arch(d,cx-4,drum_top+3,9,13)
        onion(d,cx,y+dy,ww,hh,"#c28d39",2)
    brick(d,x+51,y+35,31,bottom-y-35)
    spire(d,x+48,y+15,37,26,"#3a7166")
    onion(d,x+66,y,20,20,GOLD,2)
    for yy in [y+64,y+86,bottom-3]:
        rc(d,x+7,yy,115,3,WHITE)
    for xx in [x+27,x+60,x+94]:
        arch(d,xx,bottom-23,14,23)
    rc(d,x+2,bottom-1,126,2,CREAM)

def historical_museum(d,x,y,w,bottom):
    # State Historical Museum: neo-Russian facade, twin tall corner
    # pavilions and a central recessed block visibly separated by pilasters.
    brick(d,x+28,y+41,w-56,bottom-y-41,"#ad4e45","#c77c60","#813e40")
    for cx in [x+18,x+w-18]:
        brick(d,cx-17,y+23,35,bottom-y-23)
        spire(d,cx-18,y,37,25,"#736660")
        rc(d,cx-20,y+23,41,3,WHITE)
        for yy in [y+31,y+58,y+83]:
            arch(d,cx-7,yy,15,19)
        for yy in [y+27,y+53,y+78]:
            rc(d,cx-18,yy,37,2,REDL)
    for xx in range(x+39,x+w-43,21):
        for yy in [y+48,y+70,y+91]:
            arch(d,xx,yy,12,16,WHITE)
    for xx in range(x+34,x+w-32,14):
        rc(d,xx,y+37,6,6,RED)
        p(d,[(xx-1,y+37),(xx+3,y+32),(xx+7,y+37)],REDL)
    for yy in [y+42,y+66,y+88,bottom-2]:
        rc(d,x+35,yy,w-70,2,WHITE)

def arcade(d,x,y,w,bottom,col,roof):
    brick(d,x,y+24,w,bottom-y-24,col,g.shade(col,.22),g.shade(col,-.26))
    p(d,[(x-2,y+24),(x+8,y+8),(x+w-9,y+8),(x+w+2,y+24)],roof)
    for xx in range(x+10,x+w-12,18):
        arch(d,xx,y+29,11,14)
        arch(d,xx,bottom-21,12,19)
    for yy in [y+24,bottom-25,bottom-2]:rc(d,x-2,yy,w+4,3,CREAM)
    for xx in range(x+4,x+w-3,18):rc(d,xx,y+29,2,bottom-y-31,WHITE)

def river_reflect(im, bank_y, water_y, end):
    d=ImageDraw.Draw(im); width=im.width
    strip=im.crop((0,bank_y-62,width,bank_y)).transpose(Image.Transpose.FLIP_TOP_BOTTOM).resize((width,end-water_y),Image.Resampling.BILINEAR)
    water=Image.new("RGBA",(width,end-water_y),RIVER)
    # Real river reflections softened and broken into horizontal ripples.
    water.alpha_composite(Image.blend(strip,Image.new("RGBA",strip.size,RIVER),.66))
    im.alpha_composite(water,(0,water_y))
    d=ImageDraw.Draw(im)
    rng=random.Random(829+bank_y)
    for i in range(170):
        xx=rng.randrange(width-12);yy=rng.randrange(water_y,end)
        rc(d,xx,yy,rng.randrange(3,13),1,rng.choice(["#a6bfbb","#93b3b8","#7a9fae","#b0c5be"]))
    rc(d,0,bank_y,width,2,"#a59d95")
    rc(d,0,end,width,3,"#bbb5a4")
    rc(d,0,end+2,width,4,"#8f9ca0")

def near_tile(ch,v,pal):
    im=g.blank(W,160);d=ImageDraw.Draw(im)
    promenade(d,ch,v,pal)
    if ch==11:
        if v==0:
            # The wall stops at a separate approach to the cathedral.
            wall(d,0,88,250,126)
            clock_tower(d,102,8,126,58)
            lot(im,270,164,moscow_basil,10,15,126)
        elif v==1:
            wall(d,8,72,297,95)
            kremlin_tower(d,35,24,95,40,False)
            kremlin_tower(d,258,18,95,43,False)
            lot(im,312,162,classical,6,43,146,95,"#dfcda2","#698478")
            river_reflect(im,95,97,124)
        elif v==2:
            lot(im,5,218,historical_museum,9,20,194,127)
            lot(im,240,234,arcade,7,53,218,127,"#d3bf9f","#83938a")
        else:
            lot(im,7,190,classical,7,55,175,127,"#ddc7aa","#6f8c81")
            wall(d,215,87,265,127)
            clock_tower(d,325,8,127,55)
        if v!=1:
            planting(d,12,135)
            planting(d,422,135)
            bench(d,209 if v == 0 else 222,126)
            if v == 2:
                tree(d,228,131,32)
            elif v == 3:
                tree(d,205,131,28)
        else:
            # Narrow dark posts on the stone coping; reflections remain
            # unobstructed. Lamps live in runtime lantern layer.
            for xx in range(4,W,24):
                rc(d,xx,126,3,6,"#6e7a80")
                rc(d,xx+1,126,1,5,"#c6c3ae")
    else:
        # Coherent Dutch-style blocks, each lot fully clear of its neighbours.
        if v in [0,2]:
            colors=["#b96c58","#dfaa72","#8fa9a9","#ab686a","#c79072","#a9afa7"]
            for i in range(7):
                ix=(i+v)%len(colors)
                lot(im,2+i*68,68,rich_gable,5,31+(ix*11)%22,56,97,colors[ix],["#487863","#9e5e52","#647b88"][ix%3],i+v)
            river_reflect(im,97,99,124)
            for xx in range(4,W,18):
                rc(d,xx,126,2,6,"#62777d")
                rc(d,xx,126,1,6,"#b0b6a9")
            rc(d,0,130,W,1,"#71848b")
        elif v==1:
            lot(im,3,117,rich_gable,7,46,102,127,"#bb7d63","#5d8672",0)
            # Centered detached tall clock tower rather than overwritten windows.
            lot(im,134,62,rich_gable,5,53,50,127,"#b97863","#447562",1)
            lot(im,202,70,yoshkar_tower,8,6,127,54)
            lot(im,278,63,rich_gable,5,52,51,127,"#ce906d","#4e7865",1)
            lot(im,354,120,rich_gable,6,45,106,127,"#b5a6a0","#687d83",0)
        else:
            lot(im,4,139,rich_gable,5,42,126,127,"#c18c70","#3f746b",0)
            lot(im,161,147,cathedral,9,7,127)
            lot(im,325,149,arcade,7,58,134,127,"#bc8069","#4d7668")
            planting(d,133,135,26)
            planting(d,306,135,26)
            bench(d,295,123)
    return im

def skyline_tile(ch,v,pal):
    im=g.blank(W,160);d=ImageDraw.Draw(im);r=random.Random(3217+v+ch)
    # Low, subtle roofline separated from the architectural facades. No
    # mountain silhouettes or fake mountains behind flat river cities.
    for i in range(15):
        x=i*32+2; top=r.randint(97,120); width=26
        col=g.shade(pal["haze"],r.uniform(-.05,.05))
        rc(d,x,top,width,139-top,col)
        p(d,[(x,top),(x+width//2,top-8),(x+width,top)],col)
        rc(d,x+5,top+6,4,6,g.shade(col,.12))
        rc(d,x+16,top+6,4,6,g.shade(col,.12))
    rc(d,0,139,W,21,pal["trees"])
    return im

# Reuse original generator's packaging, retaining its sky/clouds and
# ground art. Replace only the drawing functions for these two districts.
if __name__=="__main__":
    import generate_russian_cities_v17 as base
    base.near_tile=near_tile
    base.skyline_tile=skyline_tile
    base.main()
