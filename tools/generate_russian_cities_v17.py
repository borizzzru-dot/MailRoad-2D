#!/usr/bin/env python3
"""Original 480p-native pixel scenery, inspired by public landmarks, not a surveyed map.
Two 1920×160 near layers, two 1440×160 distant skylines. Reuses only the
project's original sky/cloud drawing routines and unchanged texture dimensions.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import random, math
import generate_district_art as g
import generate_city_v15 as old
from add_developer_signs_v16 import sign

ROOT=g.ROOT
W=480
O="#483e50"; CREAM="#fce0af"; WHITE="#eddbc0"; GOLD="#e6b956"
RED="#b95854"; REDL="#dc8470"; REDD="#7b484e"; GREEN="#3e7476"
BLUE="#526c91"; RIVER="#789ea9"; DARK="#46616e"

P={11:dict(old.P[1],sky0="#7daac5",sky1="#b7d7dc",sky2="#f3ddbc",far="#a99da8",ridge="#9d9ba7",trees="#789f99",haze="#c2bbb3",grass0="#7d9a8c",grass1="#abc0a3",grass2="#d0d2ad",curb="#d0b8aa",road0="#c5aea3",road1="#ac9591",soil="#938786"),
12:dict(old.P[5],sky0="#7caebf",sky1="#c3ded5",sky2="#f8dfb8",far="#baa9a1",ridge="#8eaaa9",trees="#87a79b",haze="#c1c7b5",grass0="#779989",grass1="#9eb7a0",grass2="#d2d3a7",curb="#d6c6b6",road0="#c3b2a0",road1="#a39b92",soil="#938d7d")}

def rc(d,x,y,w,h,c):g.rect(d,x,y,w,h,c)
def p(d,pts,c):g.poly(d,pts,c)
def ln(d,pts,c,w=1):g.line(d,pts,c,w)
def e(d,x,y,w,h,c):g.ellipse(d,x,y,w,h,c)

def brick(d,x,y,w,h,col=RED,light=REDL,shade=REDD,spacing=5):
    rc(d,x,y,w,h,shade)
    rc(d,x+1,y+1,w-2,h-2,col)
    for i,yy in enumerate(range(y+2,y+h-1,spacing)):
        for xx in range(x+1-(i%2)*5,x+w-1,10):
            sx=max(x+1,xx+1); end=min(xx+9,x+w-1)
            rc(d,sx,yy,max(0,end-sx),spacing-1,light if ((xx//10+i)%5==1) else col)
            rc(d,max(x+1,xx),yy,1,min(spacing-1,y+h-1-yy),shade)
    rc(d,x+1,y+1,w-2,1,light)

def arch(d,x,y,w,h,col=CREAM,glass="#63818b"):
    rc(d,x,y+3,w,h-3,O); e(d,x,y,w,w,O)
    rc(d,x+1,y+4,w-2,h-5,col); e(d,x+1,y+1,w-2,w-2,col)
    rc(d,x+3,y+5,w-6,h-7,glass); e(d,x+3,y+3,w-6,w-6,glass)
    rc(d,x+w//2,y+3,1,h-4,col);rc(d,x+3,y+h//2,w-6,1,col)
    rc(d,x-1,y+h-1,w+2,2,col)

def clock(d,cx,y,r):
    e(d,cx-r-2,y-r-2,2*r+5,2*r+5,O)
    e(d,cx-r-1,y-r-1,2*r+3,2*r+3,GOLD)
    e(d,cx-r,y-r,2*r+1,2*r+1,"#364250")
    for i in range(12):
        a=math.pi*i/6; xx=round(cx+(r-1)*math.sin(a)); yy=round(y-(r-1)*math.cos(a))
        rc(d,xx,yy,1,1,CREAM)
    ln(d,[(cx,y-r+2),(cx,y),(cx+3,y+2)],GOLD)
    rc(d,cx,y,1,1,WHITE)

def star(d,cx,y):
    pts=[]
    for i in range(10):
        radius=6 if i%2==0 else 2.4
        a=-math.pi/2+i*math.pi/5
        pts.append((round(cx+radius*math.cos(a)),round(y+radius*math.sin(a))))
    p(d,pts,O);p(d,[(cx,y-4),(cx+1,y-1),(cx+4,y-1),(cx+2,y+1),(cx+2,y+4),(cx,y+2),(cx-3,y+4),(cx-2,y+1),(cx-4,y-1),(cx-1,y-1)],"#e86b67")

def spire(d,x,y,w,h,green=GREEN):
    p(d,[(x,y+h),(x+w//2,y),(x+w,y+h)],O)
    p(d,[(x+3,y+h-1),(x+w//2,y+3),(x+w-2,y+h-1)],green)
    p(d,[(x+3,y+h-1),(x+w//2,y+3),(x+w//2,y+h-1)],g.shade(green,.22))
    for yy in range(y+10,y+h-3,6):
        wid=int(w*(yy-y)/h)//2
        ln(d,[(x+w//2-wid+2,yy),(x+w//2+wid-2,yy)],g.shade(green,-.16))
    rc(d,x-2,y+h-1,w+5,3,WHITE)

def kremlin_tower(d,x,y,bottom,w=45,big=True):
    cx=x+w//2
    base_top=y+48
    brick(d,x,base_top,w,bottom-base_top)
    # White stone window surrounds, pilasters and dentil cornice.
    for xx in [x+3,x+w-6]:
        rc(d,xx,base_top+2,3,bottom-base_top-3,REDL)
    rc(d,x-3,base_top-3,w+6,4,WHITE)
    w2=w-10; xx=x+5
    brick(d,xx,y+32,w2,17)
    rc(d,xx-3,y+31,w2+6,3,WHITE)
    for n in range(5):rc(d,xx-2+n*(w2+1)//5,y+28,5,4,REDL)
    spire(d,xx+1,y+3,w2-2,25)
    if big:star(d,cx,y-1)
    else:rc(d,cx,y-2,1,8,GOLD)
    if big:clock(d,cx,y+57,9)
    else:arch(d,cx-4,y+53,9,17)
    arch(d,cx-7,bottom-25,15,25)
    rc(d,x-2,bottom-2,w+4,3,REDD)
    if big:
        for tx in [x+7,x+w-10]:
            rc(d,tx,y+44,3,4,WHITE)
            rc(d,tx,y+71,3,13,REDL)
        rc(d,x+2,y+69,w-4,2,WHITE)

def wall(d,x,y,w,bottom):
    brick(d,x,y+5,w,bottom-y-5)
    rc(d,x,y+5,w,2,REDL)
    for xx in range(x,x+w-5,13):
        p(d,[(xx,y-3),(xx+3,y),(xx+6,y-3),(xx+6,y+8),(xx,y+8)],REDD)
        p(d,[(xx+1,y-2),(xx+3,y+1),(xx+5,y-2),(xx+5,y+6),(xx+1,y+6)],REDL)
    for xx in range(x+8,x+w-8,29):
        rc(d,xx,y+11,2,9,REDD)
    rc(d,x,bottom-2,w,3,REDD)

def onion(d,cx,y,w,h,color,design=0):
    # Native pixel stepped onion silhouette and cross.
    pts=[(cx,y),(cx-3,y+5),(cx-w//2+3,y+h//3),(cx-w//2,y+h//2),(cx-w//2+1,y+2*h//3),(cx-w//3,y+h-2),(cx+w//3,y+h-2),(cx+w//2-1,y+2*h//3),(cx+w//2,y+h//2),(cx+w//2-3,y+h//3),(cx+3,y+5)]
    p(d,pts,O); p(d,[(cx,y+2),(cx-w//2+2,y+h//2),(cx-w//3,y+h-3),(cx+w//3,y+h-3),(cx+w//2-2,y+h//2)],color)
    if design==0:
        for j in range(-w//2+3,w//2-1,5):
            ln(d,[(cx,y+4),(cx+j,y+h//2),(cx+j//2,y+h-3)],g.shade(color,.5))
    elif design==1:
        for j in range(6,y+h-y,5):
            yy=y+j
            for xx in range(cx-w//2+4,cx+w//2-3,6):
                if abs(xx-cx)<=w//3:rc(d,xx+(j%2),yy,3,2,WHITE)
    else:
        for xx in range(cx-w//3,cx+w//3,4):
            ln(d,[(xx,y+h-4),(cx,y+4)],g.shade(color,-.25))
    rc(d,cx-1,y-5,2,6,GOLD);rc(d,cx-3,y-3,7,1,GOLD)
    rc(d,cx-w//3,y+h-1,2*w//3+1,2,WHITE)

def basil(d,x,y,bottom):
    # Five principal visible domes, taller tented central church, paneled brick bodies.
    settings=[(-46,25,21,25,"#78a8a4",0),(-25,15,25,30,"#a54e66",1),(24,14,25,30,"#527ba0",1),(45,37,22,25,"#bc7752",0)]
    cx=x+59
    brick(d,x+4,bottom-31,110,31,RED,REDL,REDD)
    for off,dy,w,h,col,design in settings:
        xx=cx+off
        onion(d,xx,y+dy,w,h,col,design)
        dr=y+dy+h
        brick(d,xx-w//3-1,dr,w*2//3+3,bottom-dr,RED,REDL,REDD)
        arch(d,xx-4,dr+8,9,17,WHITE)
        rc(d,xx-w//3-2,dr+1,w*2//3+5,3,WHITE)
    # central tent tower draws in front.
    brick(d,cx-14,y+50,29,bottom-y-50,RED,REDL,REDD)
    spire(d,cx-14,y+5,29,45,"#ad7663")
    onion(d,cx,y-6,10,12,GOLD,0)
    for yy in [y+51,y+76,bottom-8]:rc(d,cx-17,yy,35,3,WHITE)
    arch(d,cx-6,y+61,13,19)
    arch(d,cx-7,bottom-23,15,23)
    rc(d,x-2,bottom-3,124,4,WHITE)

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
    for yy in range(y+36,bottom-15,20):
        rc(d,x+1,yy-3,w-2,2,light)
        for xx in range(x+5,x+w-11,17):arch(d,xx,yy,10,14,CREAM)
    for xx in [x+2,x+w-4]:rc(d,xx,y+29,2,bottom-y-30,CREAM)
    arch(d,x+w//2-6,bottom-19,13,19,CREAM,"#6c5552")
    rc(d,x-1,bottom-2,w+2,3,CREAM)

def classical(d,x,y,w,bottom,col,roof):
    h=bottom-y
    rc(d,x,y+7,w,h-7,O);rc(d,x+1,y+8,w-2,h-9,col)
    p(d,[(x-2,y+8),(x+w//2,y-10),(x+w+2,y+8)],O)
    p(d,[(x+2,y+7),(x+w//2,y-7),(x+w-2,y+7)],roof)
    rc(d,x,y+8,w,3,WHITE);rc(d,x,bottom-3,w,3,WHITE)
    for yy in range(y+16,bottom-14,22):
        for xx in range(x+10,x+w-11,19):arch(d,xx,yy,11,16,WHITE)
        rc(d,x+2,yy-3,w-4,2,WHITE)
    for xx in range(x+3,x+w,19):rc(d,xx,y+12,3,h-15,CREAM)
    arch(d,x+w//2-6,bottom-23,13,22,WHITE,"#635952")

def museum(d,x,y,w,bottom):
    brick(d,x,y+25,w,bottom-y-25)
    for cx in [x+21,x+w//2,x+w-21]:
        hh=20 if cx==x+w//2 else 32
        spire(d,cx-12,y+hh-17,24,22,"#885c63")
        brick(d,cx-11,y+hh+5,23,bottom-y-hh-5)
        arch(d,cx-5,y+hh+11,11,18)
        rc(d,cx-14,y+hh+3,29,3,WHITE);rc(d,cx,y+hh-22,1,7,GOLD)
        arch(d,cx-6,bottom-21,13,20)
    for xx in range(x+5,x+w-8,18):
        arch(d,xx,y+54,10,16)
    rc(d,x-1,bottom-3,w+2,3,WHITE)

def lamppost(d,x,y,bottom):
    rc(d,x-2,y+6,5,bottom-y-6,O); rc(d,x,y+7,1,bottom-y-8,"#89928a")
    rc(d,x-5,y,11,8,O);rc(d,x-3,y+1,7,6,"#f7d391")
    p(d,[(x-6,y),(x,y-5),(x+6,y)],O);rc(d,x-5,bottom-2,11,3,O)

def rail(d,x,y,w):
    for xx in range(x,x+w,11):
        rc(d,xx,y,2,15,DARK);rc(d,xx,y,1,14,"#aeb8b2")
    rc(d,x,y,w,2,DARK);rc(d,x,y+10,w,2,DARK)
    rc(d,x,y+1,w,1,"#aeb8b2")
    rc(d,x,y+15,w,2,CREAM)

def promenade(d,ch,v,pal):
    rc(d,0,120,W,15,pal["grass0"]);rc(d,0,133,W,3,pal["grass1"])
    rc(d,0,136,W,4,pal["curb"]);rc(d,0,140,W,20,pal["road0"])
    for x in range(0,W,16):rc(d,x,143,1,8,pal["road1"]);rc(d,x+8,151,1,8,pal["road1"])
    rc(d,0,151,W,1,pal["road1"])
    g.spatter(d,random.Random(ch*19+v),(0,122,W,10),200,[pal["grass0"],pal["grass2"],pal["grass1"]])

def water(d,y,w=W):
    rc(d,0,y,w,118-y,RIVER)
    for i in range(180):
        rng=random.Random(i*197+11);xx=rng.randrange(w-5); yy=rng.randrange(y,118)
        rc(d,xx,yy,rng.randrange(2,10),1,rng.choice(["#b9cdd0","#93b5b9","#688d9f"]))

def tree(d,cx,bottom,h):
    rc(d,cx-2,bottom-h,4,h,"#786058");rc(d,cx,bottom-h,1,h,"#a4896f")
    for dx,dy,r in [(-8,9,10),(8,10,12),(0,0,13),(-11,19,9),(11,20,10)]:
        e(d,cx+dx-r,bottom-h+dy-r,r*2,r*2,"#476e6c");e(d,cx+dx-r+2,bottom-h+dy-r+1,r*2-3,r*2-4,"#80a585");e(d,cx+dx-r+4,bottom-h+dy-r+3,r,6,"#c0c798")

def near_tile(ch,v,pal):
    im=g.blank(W,160);d=ImageDraw.Draw(im);promenade(d,ch,v,pal)
    if ch==11:
        if v==0:
            wall(d,0,88,480,127)
            kremlin_tower(d,84,10,128,50,True);kremlin_tower(d,15,38,128,37,False)
            basil(d,255,18,128)
            tree(d,220,130,31);lamppost(d,180,91,135);lamppost(d,443,91,135)
        elif v==1:
            water(d,98)
            wall(d,0,77,340,104);kremlin_tower(d,35,29,108,40,False)
            classical(d,118,56,190,97,"#dbcd96","#789684")
            for x in [170,255]:onion(d,x,38,25,25,GOLD,2)
            rail(d,0,115,W);lamppost(d,265,89,135);lamppost(d,435,89,135)
        elif v==2:
            museum(d,7,23,198,129);classical(d,252,54,199,129,"#c7b3a0","#8a9d9c")
            sign(d,300,105);tree(d,225,132,38);lamppost(d,465,87,135)
        else:
            classical(d,28,60,132,128,"#dfc5a1","#789692")
            wall(d,178,92,302,128);kremlin_tower(d,256,13,129,52,True)
            tree(d,183,132,38);tree(d,424,131,36);sign(d,49,105)
    else:
        if v==0 or v==2:
            water(d,100)
            colors=["#b46559","#e0ad70","#b8a997","#a76974","#c99275","#a5aeb0"]
            heights=[56,38,52,44,60,42]
            for i in range(7):
                x=5+i*69; ix=(i+v)%6
                gable(d,x,heights[ix]-7,65,105,colors[ix],["#557e80","#9b695e","#526983"][ix%3],i+v)
            # Water is a distinct horizontal band in front of the opposite bank.
            rc(d,0,105,W,2,CREAM);rc(d,0,107,W,20,RIVER)
            for k in range(105):
                rng=random.Random(k*71+ch+v);xx=rng.randrange(W-7); yy=rng.randrange(109,126)
                rc(d,xx,yy,rng.randrange(2,8),1,rng.choice(["#b9cdd0","#93b5b9","#688d9f","#d7cbb0"]))
            rail(d,0,125,W);lamppost(d,120,94,140);lamppost(d,360,94,140)
            if v==2:
                sign(d,79,86)
        elif v==1:
            # Patriarch square: tall red brick clock structure and adjoining stepped roofs.
            for x in [15,81,326,392]:gable(d,x,65+(x%3)*7,65,127,"#bf7e6a","#526b80",0)
            brick(d,147,65,176,62,"#c17b68","#da9c7c",REDD)
            kremlin_tower(d,213,9,128,46,True)
            for x in [161,185,276,300]:arch(d,x,84,12,20)
            for x in [160,193,263,297]:spire(d,x,48,23,21,"#5b7c8d")
            rc(d,148,68,175,3,CREAM);rc(d,148,110,175,2,CREAM)
            lamppost(d,23,88,135);lamppost(d,455,88,135);tree(d,125,132,35)
        else:
            # Republic Square/maritime-style facades and church cupolas.
            gable(d,12,51,80,127,"#bb886b","#64848f",0)
            gable(d,94,40,80,127,"#a46c63","#7c6467",1)
            classical(d,208,56,161,127,"#d5b5a0","#6d8d89")
            brick(d,267,33,46,25,"#c98e79","#e7bd9f","#925b65")
            onion(d,290,11,29,24,GOLD,2);onion(d,235,31,19,20,GOLD,2);onion(d,342,31,19,20,GOLD,2)
            tree(d,192,133,35);tree(d,404,132,43);sign(d,103,102);lamppost(d,448,88,135)
    return im

def skyline_tile(ch,v,pal):
    im=g.blank(W,160);d=ImageDraw.Draw(im);r=random.Random(17021+v+ch)
    # Muted city silhouettes so foreground landmarks are prominent.
    # Real cities have no alpine backdrop: softly stepped rooftops, not mountains.
    for i in range(29):
        x=i*17-3; top=r.randint(74,113)
        col=g.shade(pal["haze"],r.uniform(-.09,.10))
        rc(d,x,top,18,146-top,col)
        if i%4 in [1,2]:
            p(d,[(x-2,top),(x+8,top-10),(x+18,top)],col)
    for i in range(20):
        x=i*24; y=r.randint(70,122)
        col=g.shade(pal["far"],r.uniform(-.11,.10))
        rc(d,x,y,23,142-y,col)
        if ch==11 and (i+v)%5==0:
            p(d,[(x,y),(x+11,y-15),(x+23,y)],col)
        elif ch==12:
            p(d,[(x-1,y),(x+10,y-13),(x+24,y)],col)
        for xx in [x+5,x+13]:
            for yy in range(y+7,138,10):rc(d,xx,yy,3,5,g.shade(col,.19))
    if ch==11:
        for x,h in [(31,55),(52,47),(80,69),(108,89)]:
            c=pal["ridge"]; rc(d,x,145-h,15,h,c)
            for y in range(148-h,145,5):rc(d,x+2,y,11,1,g.shade(c,.2))
    rc(d,0,139,W,21,pal["trees"])
    for x in range(-4,W,13):e(d,x,132+r.randint(-6,5),21,14,pal["trees"])
    return im

def main():
    for ch,pal in P.items():
        dst=g.DIST/f"c{ch}"
        near=g.blank(1920,160); hills=g.blank(1440,160)
        for v in range(4):near.alpha_composite(near_tile(ch,v,pal),(W*v,0))
        for v in range(3):hills.alpha_composite(skyline_tile(ch,v,pal),(W*v,0))
        sky=g.make_sky(pal,1);sun=g.make_sun(pal,1)
        clouds=old.cloud_strip(ch,pal,0);high=old.cloud_strip(ch,pal,1);storm=old.cloud_strip(ch,pal,2)
        ground=g.make_ground(pal,1)
        for name,art in [('sky',sky),('sun',sun),('clouds',clouds),('high_clouds',high),('storm_clouds',storm),('near',near),('hills',hills),('ground',ground)]:
            g.save(art,dst/f"{name}.png")
        for v in range(4):
            comp=sky.copy()
            for art,y in [(sun,0),(high,4),(clouds,14),(hills.crop((W*(v%3),0,W*(v%3+1),160)),80),(near.crop((W*v,0,W*(v+1),160)),80),(ground,240)]:
                comp.alpha_composite(art.crop((0,0,W,art.height)),(0,y))
            g.save(comp,ROOT/"docs"/"visuals"/f"russian-city-{ch}-block-{v+1}.png")
            if v==0:
                g.save(comp.crop((0,40,480,232)).resize((200,80),Image.Resampling.NEAREST),dst/"card.png")
    print("Generated original Moscow and Yoshkar-Ola visual layers and 8 native-resolution previews.")
if __name__=="__main__":main()
