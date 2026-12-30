"""Create original low-resolution pixel-art parallax textures, reproducibly.
All game layers remain their original 480 px repeat width and collision floor.
"""
from pathlib import Path
import random, math
from PIL import Image, ImageDraw

OUT=Path(__file__).resolve().parents[1]/"assets"
W,H=480,270
rng=random.Random(13029)
def canvas(h): return Image.new("RGBA",(W,h),(0,0,0,0))
def save(im,name): im.save(OUT/name,optimize=True)
def mix(a,b,t): return tuple(round(x+(y-x)*t) for x,y in zip(a,b))

# Layered dawn-blue sky with intentional pixel bands and sun halo.
sky=canvas(H); d=ImageDraw.Draw(sky)
for y in range(0,H,3):
    col=mix((111,181,221),(224,239,222),min(1,y/235)**.85)
    d.rectangle((0,y,W-1,min(H-1,y+2)),fill=col+(255,))
# Separate soft stepped sun, so weather can naturally obscure it.
sun=canvas(H);sd=ImageDraw.Draw(sun)
for r,col in [(27,(170,209,227,128)),(23,(187,220,227,178)),(19,(224,233,217,220)),(15,(255,238,164,255)),(13,(255,246,186,255))]:
    sd.ellipse((380-r,52-r,380+r,52+r),fill=col)
save(sun,"bg_sun.png")
for x,y in [(23,43),(146,48),(277,72),(436,32)]:
    d.line((x,y,x+3,y),fill=(102,143,161));d.line((x+3,y,x+5,y-2),fill=(102,143,161))
    d.line((x+5,y-2,x+7,y),fill=(102,143,161));d.line((x+7,y,x+10,y),fill=(102,143,161))
save(sky,"bg_sky.png")

# Cumulus cloud texture with several depths/highlights, repeat safe: draw wrapped.
def cloud(im,x,y,scale=1.0,shade=0):
    d=ImageDraw.Draw(im); s=max(1,scale)
    def box(dx,dy,w,h,color):
        for xx in (x-W,x,x+W):
            d.rectangle((round(xx+dx*s),round(y+dy*s),round(xx+(dx+w)*s)-1,round(y+(dy+h)*s)-1),fill=color)
    # Build blocky rounded silhouette with clearly stepped pixels.
    colors=((192,216,224,230),(226,239,237,250),(247,250,244,255)) if not shade else ((159,193,214,185),(199,223,237,220),(230,242,243,235))
    box(2,11,37,7,colors[0]); box(9,5,26,13,colors[0]);box(13,1,15,12,colors[1]);box(27,7,15,12,colors[0]);box(0,12,48,5,colors[0])
    box(3,9,35,6,colors[1]);box(10,6,25,8,colors[1]);box(15,0,10,11,colors[2]);box(19,3,14,10,colors[2]);box(29,7,12,8,colors[1]);box(0,12,40,3,colors[2]);box(5,15,37,2,colors[1])
clouds=canvas(90)
for x,y,s in [(12,20,1.0),(88,5,1.3),(207,30,1.1),(312,8,.95),(427,39,1.2)]: cloud(clouds,x,y,s)
save(clouds,"bg_clouds.png")
high=canvas(90)
for x,y,s in [(8,3,.7),(139,26,.8),(245,13,.65),(368,22,.75),(460,6,.5)]: cloud(high,x,y,s,1)
save(high,"bg_high_clouds.png")
# Dark storm bank, used only with weather opacity; tile wraps seamlessly.
storm=canvas(90);d=ImageDraw.Draw(storm)
for x,y,s in [(-22,16,1.65),(72,5,1.9),(182,16,1.8),(286,0,2.0),(402,14,1.9)]:
    cloud(storm,x,y,s,1)
# Layered flat gray-blue overcast strips at top, softened lower silhouettes.
for y in range(0,13):
    d.rectangle((0,y,W-1,y),fill=(113,141,170,200-y*6))
save(storm,"bg_storm_clouds.png")

# Distant layered hills/silhouettes: offset peaks and tree-covered foothills.
hills=canvas(52);d=ImageDraw.Draw(hills)
def mountain(points,color,ridge=None):
    d.polygon([(-1,52)]+points+[(480,52)],fill=color)
    if ridge:
        for p,q in zip(points,points[1:]): d.line((p,q),fill=ridge,width=1)
mountain([(-1,31),(25,24),(47,14),(76,22),(105,3),(130,15),(160,26),(185,18),(219,8),(248,25),(288,16),(312,5),(339,23),(368,30),(402,13),(431,21),(455,9),(479,31)],(153,193,201,255),(163,202,209,255))
mountain([(-1,38),(26,35),(52,28),(90,34),(132,25),(173,33),(212,21),(252,32),(290,26),(322,34),(363,23),(404,33),(448,24),(479,38)],(112,163,169,255),(137,184,184,255))
mountain([(-1,47),(27,42),(70,45),(120,38),(170,43),(211,36),(252,43),(307,38),(357,44),(401,38),(449,43),(479,47)],(104,150,142,255))
for x in range(0,W,4):
    y=rng.randrange(39,48);color=rng.choice([(85,136,130),(93,147,137),(115,162,147)])
    d.rectangle((x,y+3,x+1,52),fill=color);d.polygon([(x-2,y+6),(x,y),(x+3,y+6)],fill=color)
save(hills,"bg_hills.png")

# Near village. Muted colors keep gameplay objects distinct and readable.
near=canvas(40);d=ImageDraw.Draw(near)
d.rectangle((0,36,W,39),fill=(124,165,115));d.rectangle((0,38,W,39),fill=(109,151,103))
def window(x,y,w=5,h=7):
    d.rectangle((x-1,y-1,x+w,y+h),fill=(167,157,145))
    d.rectangle((x,y,x+w-1,y+h-1),fill=(99,157,172))
    d.line((x+2,y,x+2,y+h-1),fill=(224,226,210))
    d.line((x,y+3,x+w-1,y+3),fill=(224,226,210))
def house(x,base,w,h,wall,roof,door):
    top=base-h
    d.rectangle((x+2,top,x+w-2,base),fill=wall)
    d.rectangle((x+w-5,top,x+w-2,base),fill=mix(wall,(116,119,118),.27))
    d.polygon([(x-2,top),(x+w//2,top-9),(x+w+2,top)],fill=roof)
    d.line((x-2,top,x+w+2,top),fill=mix(roof,(67,78,88),.3),width=2)
    d.line((x+2,top-1,x+w//2,top-7),fill=mix(roof,(255,251,228),.25))
    d.rectangle((x+4,top+2,x+w-5,top+3),fill=mix(wall,(255,250,224),.16))
    d.rectangle((x+w//2-3,base-9,x+w//2+3,base),fill=door)
    d.point((x+w//2+2,base-4),fill=(238,219,169))
    window(x+5,top+6)
    window(x+w-10,top+6)
    d.line((x,base,x+w,base),fill=(125,148,126))
def tree(x,base,h,pink=False):
    trunk=(133,112,96)
    d.rectangle((x-1,base-h+9,x+1,base),fill=trunk)
    d.line((x,base-h+17,x-5,base-h+11),fill=trunk,width=1)
    palette=[(158,175,133),(134,165,117),(115,148,108)] if not pink else [(235,175,186),(224,153,176),(199,135,164)]
    for dx,dy,r in [(-6,8,6),(0,3,8),(6,8,6),(0,10,8)]:
        d.ellipse((x+dx-r,base-h+dy-r,x+dx+r,base-h+dy+r),fill=palette[2])
        d.ellipse((x+dx-r,base-h+dy-r,x+dx+r-1,base-h+dy+r-2),fill=palette[0 if dx<=0 else 1])
    for i in range(8):
        d.point((x+rng.randrange(-8,9),base-h+rng.randrange(1,13)),fill=palette[1])
def fence(a,b,y):
    for x in range(a,b,6):
        d.rectangle((x,y-6,x+1,y),fill=(178,157,118))
    d.line((a,y-5,b,y-5),fill=(207,186,142));d.line((a,y-2,b,y-2),fill=(187,168,126))
house(15,36,37,21,(235,209,170),(176,132,115),(120,128,131))
tree(69,37,30,True);fence(83,112,37)
house(117,36,44,26,(224,222,193),(122,149,164),(150,130,111))
tree(175,37,27,False)
house(201,36,47,23,(228,191,181),(145,138,162),(113,139,145));fence(260,291,37)
tree(297,37,34,True)
house(322,36,45,26,(230,211,175),(143,163,129),(131,113,101))
tree(381,37,27,False)
house(402,36,39,21,(213,223,201),(161,142,127),(122,139,149))
tree(464,37,29,True)
for x in range(3,W-2,4):
    if rng.random()<.65: d.point((x,37),fill=rng.choice([(234,198,190),(243,223,162),(190,210,143),(151,186,121)]))
save(near,"bg_near.png")

# Ground: grassy border, paving blocks and dirt cross-section, original 30px depth.
ground=canvas(30);d=ImageDraw.Draw(ground)
d.rectangle((0,0,W-1,2),fill=(124,158,104));d.rectangle((0,3,W-1,5),fill=(174,190,137))
d.rectangle((0,6,W-1,18),fill=(203,184,153));d.rectangle((0,19,W-1,29),fill=(169,133,108))
for row in range(2):
    y=6+row*7
    for x in range(-8 if row else 0,W,16):
        shade=rng.choice([(218,201,172),(209,191,160),(202,181,151),(224,205,176)])
        d.rectangle((x+1,y+1,x+14,y+5),fill=shade)
        d.line((x+1,y+1,x+14,y+1),fill=(232,215,185))
        d.line((x+1,y+5,x+14,y+5),fill=(183,165,139))
for _ in range(350):
    x=rng.randrange(W);y=rng.randrange(20,30);d.point((x,y),fill=rng.choice([(153,119,94),(187,151,118),(179,141,113)]))
for x in range(0,W,13):
    d.line((x,2,x+1,0),fill=(104,141,87))
save(ground,"bg_ground.png")

# Menu uses same authored layered art without any weather overlay.
menu=sky.copy();menu.alpha_composite(sun);menu.alpha_composite(high,(0,3));menu.alpha_composite(clouds,(0,14))
menu.alpha_composite(hills,(0,188));menu.alpha_composite(near,(0,200));menu.alpha_composite(ground,(0,240))
save(menu,"menu_bg.png")
