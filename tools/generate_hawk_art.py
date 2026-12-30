"""Original hand-authored pixel art: a red-brown hawk in four flapping poses."""
from PIL import Image, ImageDraw
from pathlib import Path
out=Path(__file__).resolve().parents[1]/"assets"
# natural warm palette which stays legible against sky/weather
ink="#332936"; shade="#604034"; russet="#885032"; brown="#a66a3d"; ochre="#c18a54"; cream="#e4c38a"; white="#f8e2b2"; dark="#382b31"
for idx,(tip_y,near_tip) in enumerate([(10,6),(4,15),(15,20),(21,13)]):
    im=Image.new("RGBA",(80,74))
    d=ImageDraw.Draw(im)
    def poly(points,color):d.polygon(points, fill=color, outline=ink)
    def line(points,color,width=1):d.line(points,fill=color,width=width)
    # swept far wing; each primary feather tapers and interlocks
    poly([(38,42),(33,28),(40,14),(52,tip_y),(67,tip_y+6),(73,tip_y+13),
          (68,tip_y+23),(61,tip_y+20),(60,tip_y+28),(52,tip_y+23),(50,tip_y+30),
          (43,tip_y+27),(43,39)],shade)
    for j in range(5):
        x=48+j*4;y=tip_y+6+j*2
        poly([(x, y),(x+8,y+1),(x+5,y+17),(x-2,y+12)],russet if j%2 else brown)
        line([(x+1,y+3),(x+2,y+12)],ochre)
    # near wing rises above the body and has a cream shoulder
    poly([(40,43),(34,36),(30,23),(22,near_tip+2),(6,near_tip),(2,near_tip+8),
          (8,near_tip+17),(12,near_tip+13),(14,near_tip+24),(19,near_tip+19),
          (22,near_tip+29),(27,near_tip+24),(31,near_tip+35),(37,near_tip+32),(42,46)],brown)
    for j in range(6):
        x=5+j*4;y=near_tip+3+j*4
        poly([(x,y),(x+9,y+5),(x+11,y+18),(x+4,y+14)],russet if j%2 else shade)
        line([(x+2,y+2),(x+6,y+10)],ochre)
    poly([(24,near_tip+10),(36,near_tip+19),(42,40),(34,44),(27,30)],cream)
    line([(26,near_tip+12),(33,near_tip+20),(37,37)],white,2)
    # fan-shaped tail, individual dark bars
    poly([(48,42),(62,38),(76,44),(70,49),(76,53),(66,55),(60,52),(52,56),(44,52)],russet)
    for y in [43,48,52]: line([(58,y),(70,y+2)],dark,2)
    # streamlined body and pale streaked breast
    poly([(22,35),(29,30),(40,35),(52,39),(59,46),(53,54),(39,58),(28,55),(17,46)],shade)
    poly([(17,39),(25,34),(32,39),(42,42),(45,51),(36,56),(26,52),(19,46)],cream)
    for j in range(5):
        x=25+j*3;y=44+(j%2)*3
        line([(x,y),(x+2,y+4)],brown,2)
    # hooked beak, sharp eye and head
    poly([(7,39),(11,34),(19,31),(26,33),(30,40),(25,46),(15,47),(9,44)],russet)
    poly([(7,39),(12,38),(13,43),(8,45),(4,43),(4,41)],"#d8aa46")
    line([(9,43),(6,46)],"#be7b32",2)
    d.point((17,36),fill=white);d.rectangle((17,37,20,39),fill=dark)
    d.point((18,37),fill="#f6c84f")
    line([(15,35),(22,36)],ochre,2)
    # talons tucked into dive, not touching ground
    for x in [34,43]:
        line([(x,53),(x+2,58),(x-2,61)],"#bd823d",2)
        line([(x-2,61),(x-5,61)],ink)
        line([(x+2,58),(x+6,60)],ink)
    im.save(out/f"hawk_{idx}.png")
