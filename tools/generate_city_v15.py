#!/usr/bin/env python3
"""Generate v15 city textures and preview sheets from the original v14 art and
new authored district cutout strips. All drawing remains in logical game pixels.
A 1,920-pixel near strip and 1,440-pixel skyline avoid short repeating streets.
Only visual layers are generated; gameplay collisions remain independent.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps
import random
import generate_district_art as g

ROOT=g.ROOT
DIST=g.DIST
SRC=ROOT/"tools"/"art_sources"
W=480
P=g.P.copy()
def palette(base, **kw):
    return dict(g.P[base], **kw)
P.update({
 5:palette(1, sky0="#8bbbd7",sky1="#ddebd6",sky2="#ffe2b7",sun="#fff6c8",
   far="#9eb9c2",ridge="#8aa6b0",trees="#83aaa5",haze="#b3c4ba",
   wall="#e6c8a2",shadow="#b9a090",outline="#675b68",roof="#526578",roofmid="#71869e",rooflight="#b5c5bf",
   grass0="#858979",grass1="#a8a987",grass2="#d1cb9a",path="#c4b59b",
   curb="#e0cbb5",road0="#d9c5a6",road1="#b39c8e",soil="#8d7d76",accent="#ca866d",
   leaf="#7d9a76",leafd="#557b70",leafl="#b6c994"),
 6:palette(2, sky0="#8baac5",sky1="#c6dbd5",sky2="#e9e7cd",sun="#f1efd0",
   far="#a0bac6",ridge="#7899ab",trees="#6c9c93",haze="#b4c8c0",
   wall="#dfd4bf",shadow="#b2a8a3",outline="#536673",roof="#416b73",roofmid="#719895",rooflight="#9cbabe",
   grass0="#638773",grass1="#87a980",grass2="#b7cc90",path="#b8b8a9",
   curb="#d2d2bc",road0="#c4c0a8",road1="#a6ac9e",soil="#718977",accent="#a9758a",
   leaf="#669c7b",leafd="#4c766b",leafl="#a3c58c"),
 7:palette(3, sky0="#557b98",sky1="#8dacbd",sky2="#d2d4c7",sun="#e5eecb",
   far="#87a9b3",ridge="#7296a7",trees="#587d8c",haze="#99b1b8",
   wall="#b1aaa1",shadow="#82969e",outline="#425766",roof="#355b6b",roofmid="#587c86",rooflight="#91aeb2",
   grass0="#687f82",grass1="#809393",grass2="#a5b4a7",path="#a8b5b0",
   curb="#bcc9c5",road0="#9caeaa",road1="#718b92",soil="#586f7b",accent="#bc7466",
   leaf="#628d87",leafd="#4c6c77",leafl="#9eb6ac"),
 8:palette(4, sky0="#3b4774",sky1="#8f739d",sky2="#f5a996",sun="#ffdfae",
   far="#a89bac",ridge="#8488ab",trees="#737b98",haze="#b0a4b4",
   wall="#d5b8a3",shadow="#9b889d",outline="#544d75",roof="#48567e",roofmid="#70779d",rooflight="#ada2c0",
   grass0="#747482",grass1="#90929b",grass2="#beb1ac",path="#b3a4a8",
   curb="#d7b8ad",road0="#c0aaa3",road1="#948594",soil="#685f79",accent="#db8c83",
   leaf="#8c988d",leafd="#6b788d",leafl="#b9c4a7"),
 9:palette(1, sky0="#86bad3",sky1="#cde8d3",sky2="#ffe5b5",sun="#fff6bd",
   far="#a4c4ab",ridge="#8cad94",trees="#779779",haze="#b5c7ad",
   wall="#e5d5b5",shadow="#bca28a",outline="#6b6859",roof="#826653",roofmid="#ac9276",rooflight="#d1b897",
   grass0="#77926e",grass1="#9aaf71",grass2="#bec27f",path="#c7b08b",
   curb="#cbb693",road0="#c8ae87",road1="#b59a72",soil="#887b58",accent="#cf975b",
   leaf="#7d9c65",leafd="#537958",leafl="#b9c88c"),
 10:palette(1, sky0="#76b4d8",sky1="#b8dfed",sky2="#f6e8ce",sun="#fff4b8",
   far="#7cafc2",ridge="#578fb2",trees="#6599a6",haze="#9fc5d0",
   wall="#e8d4b5",shadow="#b8b4af",outline="#4f6271",roof="#416d8a",roofmid="#7296aa",rooflight="#a8c5ce",
   grass0="#a9a88c",grass1="#c0c09a",grass2="#d7d3aa",path="#dbcba7",
   curb="#e7d7b5",road0="#dbcbab",road1="#bba989",soil="#ada085",accent="#d9a273",
   leaf="#8da17e",leafd="#648a7c",leafl="#c2cba2"),
})

def alpha_parts(im):
    """Split on fully transparent column gaps. Adjacent cutouts remain intact."""
    opaque=im.getchannel("A").point(lambda x: 255 if x>10 else 0)
    spans=[]; start=None
    for x in range(im.width+1):
        used=x<im.width and opaque.crop((x,0,x+1,im.height)).getbbox() is not None
        if used and start is None: start=x
        elif not used and start is not None:
            if x-start>5:
                obj=im.crop((start,0,x,im.height)); bbox=obj.getbbox()
                if bbox: spans.append(obj.crop(bbox))
            start=None
    return spans

def tone(im,p,factor):
    if factor<=0: return im
    out=Image.blend(im,Image.new("RGBA",im.size,g.rgba(p["haze"])),factor)
    out.putalpha(im.getchannel("A"))
    return out

def pine(d,x,base,h,p):
    trunk=g.shade(p["outline"],-.13)
    g.rect(d,x-2,base-h,4,h,trunk)
    for i,(wide,dy,hh) in enumerate(((h*.22,2,h*.53),(h*.34,h*.22,h*.55),(h*.47,h*.43,h*.52))):
        a=int(wide); y=int(base-h+dy); b=int(y+hh)
        g.poly(d,[(x,y),(x-a,b),(x+a,b)],p["leafd"])
        g.poly(d,[(x-1,y+5),(x-a+3,b-3),(x+2,b-3)],p["leaf"])
        g.poly(d,[(x-1,y+11),(x-a//2,b-8),(x-2,b-8)],p["leafl"])
    g.rect(d,x-4,base-1,8,2,trunk)

def lanterns(d,x0,x1,y,p):
    col=g.shade(p["outline"],-.15)
    n=6
    ps=[]
    for i in range(n+1):
        t=i/n
        x=round(x0+(x1-x0)*t); yy=round(y+9*4*t*(1-t))
        ps.append((x,yy))
    g.line(d,ps,col)
    for i,(x,yy) in enumerate(ps[1:-1]):
        colr=["#e3ba8c","#d7958f","#e0b7a4"][i%3]
        g.rect(d,x-2,yy+1,5,5,g.shade(colr,-.18))
        g.rect(d,x-1,yy+1,3,4,colr)
        g.rect(d,x,yy+2,1,2,"#fff0bf")

def near_base(p,ch,variant):
    im=g.blank(W,160);d=ImageDraw.Draw(im)
    rng=random.Random(15401+ch*101+variant*313)
    # Rear decorative walls, grassy borders or wharf balustrade, all above actor footing.
    g.rect(d,0,117,W,19,p["grass0"])
    g.rect(d,0,126,W,7,p["grass1"])
    g.spatter(d,rng,(0,121,W,13),130,[p["grass0"],p["grass1"],p["grass2"]])
    if ch in (3,7):
        g.rect(d,0,112,W,4,p["rooflight"])
        g.rect(d,0,121,W,4,p["roofmid"])
        for x in range(0,W,24):g.rect(d,x,109,2,21,p["outline"])
    elif ch==10:
        # Small dunes and low wooden shore rail, leaving open sea visible.
        for x in range(0,W,24):
            g.rect(d,x,119,2,14,p["roofmid"])
            g.rect(d,x+2,122,22,2,p["rooflight"])
        for x in range(4,W,11):
            y=128-rng.randint(0,6)
            g.rect(d,x,y,1,133-y,p["leafd"])
            g.line(d,[(x,y+3),(x-2,y),(x-3,y-2)],p["leaf"])
    elif ch==9:
        # A low wooden rural fence and wheat behind the walking surface.
        for x in range(0,W,14):
            g.rect(d,x,111,2,21,p["outline"])
            g.rect(d,x+2,117,12,2,p["roofmid"])
            g.rect(d,x+2,124,12,2,p["roofmid"])
        for x in range(2,W,5):
            y=127-rng.randint(1,5)
            g.rect(d,x,y,1,133-y,p["grass2"])
            g.rect(d,x-1,y,2,2,p["accent"])
    elif ch in (2,6):
        g.rect(d,0,122,W,3,p["rooflight"])
        for x in range(5,W,22):g.rect(d,x,116,2,15,p["roofmid"])
    else:
        # Cornice or garden wall at the far edge of the walk.
        g.rect(d,0,127,W,2,g.shade(p["wall"],-.12))
        g.rect(d,0,129,W,4,p["wall"])
        for x in range(0,W,35):g.rect(d,x,129,1,4,p["shadow"])
    return im

def rear_features(im,p,ch,variant):
    d=ImageDraw.Draw(im); rng=random.Random(ch*501+variant*83)
    if ch in (2,6):
        for x in (28,198,342,451):
            pine(d,x,130,rng.randint(42,65),p) if ch==6 else g.tree(d,x,132,29,39,p,rng,bloom=True,dim=True)
    elif ch in (3,7):
        for x in (65,287,433):
            g.lamppost(d,x,76,56,p,True)
    elif ch==10:
        # Fine beach grass and dunes: no dense trees or buildings behind the
        # individually authored seaside landmarks.
        for x in range(18,W,39):
            g.ellipse(d,x-9,124,30,11,g.shade(p["grass1"],.08))
            for j in range(3):
                xx=x+j*4;yy=128-rng.randint(2,8)
                g.line(d,[(xx,131),(xx,yy),(xx+2,yy-2)],p["leafd"])
    elif ch==9:
        for x in (41,173,324,448):
            g.tree(d,x,131,46,44,p,rng,bloom=False,dim=True)
        for x in range(12,W,25):
            g.rect(d,x,125,11,3,p["grass2"])
    elif ch==8:
        for x in (13,158,322,467):g.lamppost(d,x,74,58,p,True)
        lanterns(d,13,158,77,p);lanterns(d,322,467,77,p)
    else:
        # Muted shop fronts sit visually behind the detailed authored silhouettes.
        for x in (35,183,352,419):
            h=rng.randint(35,51)
            g.distant_house(d,x,131-h,34,h,p,rng,variant%2)

def finish_near(im,p,ch,variant):
    d=ImageDraw.Draw(im);rng=random.Random(15171+ch*19+variant*257)
    # Quiet level sandstone/cobble corridor. No gameplay-like props below y=134.
    g.rect(d,0,135,W,25,p["path"])
    g.rect(d,0,135,W,1,p["grass2"])
    g.rect(d,0,138,W,1,g.shade(p["path"],-.09))
    if ch not in (9,10):
        for y in (144,154):
            g.rect(d,0,y,W,1,g.shade(p["path"],-.09))
            for x in range(-15+(y%3)*5,W,24):
                g.rect(d,x,y,1,10,g.shade(p["path"],-.065))
    else:
        # Rural lane: subtle dusty wheel-ruts, not obstacle-like blocks.
        g.rect(d,0,143,W,2,g.shade(p["path"],-.035))
        g.rect(d,0,152,W,2,g.shade(p["path"],.035))
        g.spatter(d,rng,(0,138,W,20),220,[g.shade(p["path"],-.09),g.shade(p["path"],.1)],wide=(1,2))
    g.spatter(d,rng,(0,139,W,18),180,[g.shade(p["path"],-.035),g.shade(p["path"],.055)],wide=(1,3))
    for x in range(5,W-4,13):
        if rng.random()<.46:
            col=(p["accent"] if ch in (2,5,8) else p["grass1"])
            g.rect(d,x,132,2,1,col)
    if ch in (3,7):
        for x in range(20,W-10,47):
            if rng.random()<.7:g.rect(d,x,147+rng.randrange(-5,5),rng.randrange(4,11),1,g.shade(p["path"],.17))
    if ch==8:
        # Tiny petal-sized festival confetti on the sidewalk, not glowing collectibles.
        for x in range(23,W,37):g.rect(d,x,140+rng.randrange(12),2,1,g.shade(p["accent"],.16))
    g.rect(d,0,158,W,2,g.shade(p["path"],-.16))

def supplemental(ch):
    mapped = ch if ch>=5 else {1:5,2:6,3:7,4:8}[ch]
    return [Image.open(SRC/f"c{mapped}_alt{i}.png").convert("RGBA") for i in range(1,5 if ch in (9,10) else 4)]

def fit_art(a,width,height):
    factor=min(width/a.width,height/a.height,1.0)
    if factor>=1.0:return a
    a=a.resize((round(a.width*factor),round(a.height*factor)),Image.Resampling.NEAREST)
    return a

def lay_objects(im,objects,theme,variant):
    """Place whole sprites at the baseline, with modest variable street gaps."""
    total=sum(a.width for a in objects)
    if total>W-16:
        scale=(W-16)/total
        objects=[fit_art(a,round(a.width*scale),a.height) for a in objects]
    total=sum(a.width for a in objects)
    gap=max(2,(W-total)//(len(objects)+1));pos=gap
    for n,a in enumerate(objects):
        b=tone(a,theme,.018*variant)
        if variant==2 and n%2==1:b=ImageOps.mirror(b)
        im.alpha_composite(b,(pos,134-b.height))
        pos+=b.width+gap

def near_strip(ch,p):
    source=SRC/f"c{ch}.png"
    art=Image.open(source).convert("RGBA")
    objs=alpha_parts(art)
    extras=supplemental(ch)
    wide=g.blank(W*4,160)
    for v in range(4):
        im=near_base(p,ch,v); d=ImageDraw.Draw(im)
        rear_features(im,p,ch,v)
        if v==0:
            # Preserve first street composition; isolated extra landmarks fill
            # the market/festival shoulders whenever there is room.
            a=art
            side=(W-a.width)//2
            if side>=45:
                for idx,x in enumerate([2,W-side+2]):
                    small=fit_art(extras[idx],side-5,75)
                    im.alpha_composite(small,(x,134-small.height))
            im.alpha_composite(a,((W-a.width)//2,134-a.height))
        elif ch>=5:
            # New district variants include more individually authored
            # landmarks, rearranged around consistent decorative paving.
            order=extras[(v-1)%len(extras):]+extras[:(v-1)%len(extras)]
            if ch in (9,10): order=order[:3]
            if v==3:
                # In this section the district architecture includes one of
                # the older town landmarks; the city feels connected.
                older=alpha_parts(Image.open(SRC/f"c{6 if ch==9 else 3 if ch==10 else ch-4}.png").convert("RGBA"))
                order=[order[0],fit_art(older[0],125,118),order[2]]
            lay_objects(im,order,p,v)
        elif v==2:
            # Each older neighbourhood gains a new building, not only a recolor.
            orig=objs if len(objs)>1 else [art]
            order=[fit_art(orig[0],140,119),extras[1],fit_art(orig[-1],140,119)]
            lay_objects(im,order,p,v)
        else:
            order=objs[v%len(objs):]+objs[:v%len(objs)]
            if v==3: order=list(reversed(order))
            lay_objects(im,order,p,v)
        # Decorative foreground detailing only above baseline, behind player.
        for x in [7,473]:
            g.pot(d,x,126,p,small=True)
        finish_near(im,p,ch,v)
        wide.alpha_composite(im,(v*W,0))
    return wide

def skyline_tile(ch,p,variant):
    im=g.blank(W,160);d=ImageDraw.Draw(im);rng=random.Random(ch*1009+variant*917)
    if ch==10:
        # Ocean horizon: blue open water stretches continuously across the
        # whole skyline. Fine bands and wavelets retain calm pixel detail.
        for y in range(54,151):
            t=(y-54)/97
            col=g.mix("#639ec4","#9fc7cc",min(t*1.12,1.0))
            g.rect(d,0,y,W,1,col)
        g.rect(d,0,54,W,1,"#88bdd3")
        for _ in range(230):
            x=rng.randrange(3,W-17);y=rng.randrange(57,149)
            t=(y-54)/97;w=rng.randint(2,4+round(t*15))
            g.rect(d,x,y,w,1,g.mix("#9dcbd6","#edf4db",rng.uniform(0,.38)+t*.26))
        # Very small isolated offshore sails with muted silhouettes.
        for x in (84+variant*27,356-variant*16):
            y=rng.randint(82,101)
            g.poly(d,[(x,y),(x+16,y),(x+12,y+3),(x+4,y+3)],"#638b9a")
            g.rect(d,x+6,y-15,1,15,"#6d97a6")
            g.poly(d,[(x+7,y-14),(x+15,y-2),(x+7,y-2)],"#d7e9de")
        # Shallow water foam and a distant curved stripe of sand.
        for y in (139,144,149):
            g.rect(d,0,y,W,1,"#bed8d3")
        g.rect(d,0,151,W,9,p["grass1"])
        return im
    if ch==6:
        # Mountain country: taller peaks with rocky faces and snow caps.
        shape=[(0,70),(30,36),(71,50),(128,9),(166,45),(230,70),(278,22),(335,51),(392,15),(438,57),(480,70)]
        g.poly(d,shape+[(480,160),(0,160)],p["far"])
        for x,y in [(30,36),(128,9),(278,22),(392,15)]:
            g.poly(d,[(x,y),(x-12,y+18),(x-2,y+13),(x+6,y+20),(x+14,y+22)],g.shade(p["far"],.43))
            g.poly(d,[(x+2,y+6),(x+30,y+40),(x+10,y+42)],g.shade(p["far"],-.11))
        for _ in range(1100):
            x=rng.randrange(4,476); y=rng.randrange(80,126)
            g.rect(d,x,y,rng.randrange(1,4),1,g.shade(p["far"],rng.uniform(-.045,.045)))
        for i in range(36):pine(d,i*14-6,145,rng.randint(17,29),dict(p,leafd=p["ridge"],leaf=p["trees"],leafl=g.shade(p["trees"],.1),outline=p["ridge"]))
    else:
        g.far_mountains(d,0,p,1 if ch==5 else 3 if ch==7 else 4 if ch==8 else ch)
    if ch in (3,7):
        # A distant river or open harbor, low horizon, ships and cranes.
        g.rect(d,0,112 if ch==7 else 127,W,49 if ch==7 else 33,g.mix(p["ridge"],"#719faf",.43))
        for _ in range(180):
            x=rng.randrange(W-8);y=rng.randrange(115 if ch==7 else 128,158)
            g.rect(d,x,y,rng.randint(3,10),1,g.mix(p["far"],p["cloud"],rng.random()*.32))
        for x in (18,149,294,411):
            ww=rng.randint(20,40); y=rng.randint(134,151)
            g.poly(d,[(x,y),(x+ww,y),(x+ww-5,y+5),(x+4,y+5)],p["trees"])
            g.rect(d,x+ww//2,y-15,1,15,p["trees"])
            g.poly(d,[(x+ww//2+2,y-15),(x+ww//2+10,y-3),(x+ww//2+2,y-3)],g.mix(p["haze"],p["wall"],.4))
        if ch==7:
            for x in (66,245,381):
                g.rect(d,x,68,3,45,p["ridge"]);g.line(d,[(x,68),(x+23,54),(x+55,54),(x+26,68)],p["ridge"],2)
                g.line(d,[(x+43,54),(x+43,90)],p["trees"])
                g.rect(d,x+39,90,8,2,p["trees"])
    elif ch==9:
        # Pasture and crop fields tapering into a far wooded horizon, with
        # small muted roofs at long intervals rather than a city skyline.
        g.rect(d,0,111,W,40,p["grass1"])
        for j in range(10):
            x=j*48
            col=g.shade(p["grass2"],-.05 if (j+variant)%3 else .02)
            g.poly(d,[(x,111),(x+22,111),(x+39,151),(x-12,151)],col)
            for y in (118,127,136,147):
                g.rect(d,x+3,y,22,1,g.shade(col,-.055))
        for x in [75+variant*9,291-variant*10,409]:
            g.distant_house(d,x,123,24,17,p,rng,0)
        for _ in range(90):
            x=rng.randrange(3,W-3);y=rng.randrange(117,149)
            g.rect(d,x,y,2,1,g.shade(p["grass1"],-.06))
    elif ch==2:
        # A series of rose-tinted far tree crowns.
        for x in range(-4,480,20):
            yy=rng.randint(115,128)
            g.ellipse(d,x,yy,33,22,g.mix(p["ridge"],"#b29cb5",.35))
    else:
        # Soft architecture layers and fine windows, varied heights and rhythm.
        x=5+rng.randrange(8)
        while x<W-35:
            width=min(rng.randint(20,43),W-7-x)
            height=rng.randint(22,61 if ch in (4,5,8) else 36)
            g.distant_house(d,x,144-height,width,height,p,rng,rng.randrange(2))
            if ch in (4,8):
                for xx in range(x+4,x+width-3,7):
                    for yy in range(150-height,140,9):
                        if rng.random()<.4:g.rect(d,xx,yy,2,3,g.mix(p["far"],"#f4d69c",.45))
            x+=width+rng.randint(4,10)
    g.rect(d,0,151,W,9,g.mix(p["trees"],p["grass0"],.3))
    return im

def skyline(ch,p):
    out=g.blank(W*3,160)
    for v in range(3):out.alpha_composite(skyline_tile(ch,p,v),(v*W,0))
    return out

def cloud_strip(ch,p,style):
    src=g.make_clouds(p,ch if ch<=4 else 1 if ch in (5,9,10) else 2 if ch==6 else 3 if ch==7 else 4,style)
    # The generated cloud art is seamless per 480px section; stagger the
    # second half, retaining its periodic boundaries and opacity.
    out=g.blank(W*2,src.height)
    out.alpha_composite(src,(0,0));out.alpha_composite(src,(W,0))
    # Same cloud silhouette can repeat but the background skyline and street
    # cycle are longer and independent. Keep transitions seam-free.
    return out

def main():
    previews=ROOT/"docs"/"visuals"; previews.mkdir(exist_ok=True,parents=True)
    sheet=Image.new("RGB",(960,1350),"#283440")
    for ch,p in P.items():
        dst=DIST/f"c{ch}";dst.mkdir(exist_ok=True,parents=True)
        # district-specific colors retain the visual continuity of the original game
        ref=ch if ch<=4 else {5:1,6:2,7:3,8:4,9:1,10:1}[ch]
        sky=g.make_sky(p,ref);sun=g.make_sun(p,ref)
        clouds=cloud_strip(ch,p,0); high=cloud_strip(ch,p,1);storm=cloud_strip(ch,p,2)
        hills=skyline(ch,p); near=near_strip(ch,p); ground=g.make_ground(p,ref)
        if ch in (9,10):
            ground=g.blank(W,30); gd=ImageDraw.Draw(ground); rng=random.Random(1909)
            g.rect(gd,0,0,W,3,p["curb"]);g.rect(gd,0,3,W,20,p["road0"]);g.rect(gd,0,23,W,7,p["soil"])
            g.rect(gd,0,8,W,4,g.shade(p["road0"],-.035))
            g.rect(gd,0,17,W,3,g.shade(p["road0"],.045))
            g.spatter(gd,rng,(0,4,W,19),250,[g.shade(p["road0"],-.10),g.shade(p["road0"],.10)],wide=(1,3))
            g.spatter(gd,rng,(0,24,W,6),150,[g.shade(p["soil"],-.1),g.shade(p["soil"],.1)])
        for name,im in [("sky",sky),("sun",sun),("clouds",clouds),("high_clouds",high),("storm_clouds",storm),("hills",hills),("near",near),("ground",ground)]:
            g.save(im,dst/f"{name}.png")
        comp=sky.copy()
        for im,y in [(sun,0),(high,4),(clouds,14),(hills,80),(near,80),(ground,240)]:
            comp.alpha_composite(im.crop((0,0,480,im.height)),(0,y))
        comp.save(previews/f"district{ch}-composite.png",optimize=True)
        sheet.paste(comp.convert("RGB"),(((ch-1)%2)*480,((ch-1)//2)*270))
    sheet.save(previews/"districts-contact-v15.png",optimize=True)
    print("Generated 80 district textures, ten districts, 1,920px near strips, 1,440px skylines.")
if __name__=="__main__":main()
