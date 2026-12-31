"""Run-cycle renderer. All channels share one cyclic gait phase.
The face, cap and trailing hair use the original in-game atlas as an
attachment. Body, cloth, leather, limbs and shoes are drawn from joint
locations at each sample. Rebuild: python3 tools/generate_sakura_run_v18.py
Requires Pillow, numpy, scipy. Does not change the source character atlas.
"""
from math import sin,cos,pi,hypot,atan2,sqrt
from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np
from scipy.interpolate import CubicSpline
ROOT=Path(__file__).resolve().parents[1]
A=ROOT/'assets/sakura'
N=48
S=3
TAU=pi*2
HIP=121
# Reference run atlas, row 2, cell 8. A single recognizable face and
# cap throughout, instead of changing the painted character every 3 frames.
src=Image.open(A/'sakura_right.png').convert("RGBA")
crown=src.crop((1792+56,256+30,1792+164,256+96))
def curve(p):
    a=np.array(p)
    return CubicSpline(a[:,0],a[:,1:],bc_type='periodic')
# Eight reference beats, mirrored to face right. The first pole is
# suspension; the second is heel strike, third compression, fourth toe
# off. The opposite leg repeats them four beats later. Channel values
# are local to this runner's proportions, NOT images from the reference.
# thigh & shin angles from down, shoe tilt, upper arm & forearm angles
# from forward, shoulder excursion from hip, shoulder drop.
def loop(values):
    return curve([(i/8,*v) for i,v in enumerate(values+[values[0]])])
joints=loop([
 (46,-6,.06, 2.97,1.70, -6,-54),
 (32,8,-.26, 2.82,1.34,-4,-54),
 (18,-17,.01, 2.22,.77,5,-54),
 (-17,-34,.83, .93,-.46,16,-54),
 (-23,-83,1.63, .57,-1.22,18,-55),
 (-11,-112,1.93, .98,-.67,13,-54),
 (23,-87,1.48, 1.61,.62,9,-54),
 (37,-61,1.15, 2.55,.96,-4,-54)])
spring=loop([(138, .245),(145,.232),(152,.167),(144,.16)]*2)
def lerp(a,b,t):return a+(b-a)*t
def add(a,b):return (a[0]+b[0],a[1]+b[1])
def at(a,angle,r):return (a[0]+r*cos(angle),a[1]+r*sin(angle))
def point(a,b,u,v=0):
    dx,dy=b[0]-a[0],b[1]-a[1];L=max(.01,hypot(dx,dy))
    return a[0]+dx*u-dy*v/L,a[1]+dy*u+dx*v/L
def scaled(p):return tuple(round(k*S) for k in p)
def poly(pts,col,stroke=None,w=1):
    pts=list(map(scaled,pts))
    dr.polygon(pts,col)
    if stroke:dr.line(pts+[pts[0]],fill=stroke,width=max(1,round(w*S)),joint='curve')
def line(pts,col,w=1):
    dr.line(list(map(scaled,pts)),fill=col,width=max(1,round(w*S)),joint='curve')
def oval(pos,rx,ry,col,edge=None):
    x,y=pos
    dr.ellipse([scaled((x-rx,y-ry)),scaled((x+rx,y+ry))],col,edge,width=S)
def stripe(a,b,start,stop,half,col):
    poly([point(a,b,u,k*half) for u,k in [(start,1),(start,-1),(stop,-1),(stop,1)]],col)
def bone(a,b,sections,c,edge):
    pts=[point(a,b,u,r) for u,r,l in sections]+[point(a,b,u,-l) for u,r,l in sections[::-1]]
    poly(pts,c,edge,1.25)
def rot(p,theta,origin):
    x,y=p
    return origin[0]+x*cos(theta)-y*sin(theta),origin[1]+x*sin(theta)+y*cos(theta)
def hip_height(t):
    # Two compressions per stride; extension and aerial lift are distinct.
    return spring(t)[0]
def leg(t,near,hip):
    swing,shin,tilt=joints(t)[:3]
    knee=at(hip,pi/2-swing*pi/180,43.5)
    ax,y=at(knee,pi/2-shin*pi/180,47.5)
    shoe=[(-8,-5),(-1,-5),(5,-2),(10,1),(17,2),(19,5),(17,9),(7,9),(0,8),(-1,9),(-8,9),(-9,5)]
    sole=max(rot(p,tilt,(0,0))[1] for p in shoe)
    # Ease down into contact rather than snapping the shoe to the ground.
    if .125 <= t <= .375:
        y=238.8-sole
    ankle=(ax,min(y,238.8-sole))
    # Key light from the upper right; near and far limbs remain distinct.
    edge,skin,mid,hi=('#6f4050','#cd806f','#f4b690','#ffe1bf') if near else ('#563944','#a56359','#cc8b77','#e8ad93')
    outline,sock,bright,shade=('#545976','#dde3ef','#fffefa','#a2b2ce') if near else ('#414668','#95a3bc','#c7d4e2','#79869e')
    bone(hip,knee,[(-.04,10,10),(.18,10.7,10.4),(.46,10,9.8),(.83,7.6,7.1),(1,6.5,6.6)],skin,edge)
    poly([point(hip,knee,u,w) for u,w in [(.2,-9),(.6,-8),(.93,-6),(1,3),(.76,5),(.53,6),(.36,4)]],mid)
    line([point(hip,knee,.43,-7),point(hip,knee,.73,-6.5),point(hip,knee,.95,-5.5)],hi,2.5)
    bone(knee,ankle,[(0,6.2,6),(.18,6.5,6.3),(.42,7.7,5.8),(.62,6,4.7),(.92,4.2,4.1),(1,4.4,4)],mid,edge)
    oval(knee,6.7,6.45,mid)
    oval(point(hip,knee,.97,-4.5),2,2.5,hi)
    line([point(knee,ankle,.04,5.1),point(knee,ankle,.21,5.8)],skin,2.2)
    bone(knee,ankle,[(.21,6.9,6.8),(.41,7.6,6.1),(.55,6.9,5.3),(.87,4.6,4.2),(.98,5,4.6)],sock,outline)
    poly([point(knee,ankle,u,w) for u,w in [(.24,3),(.24,6),(.4,6.8),(.84,4),(.91,1),(.48,3)]],shade)
    line([point(knee,ankle,.28,-4.8),point(knee,ankle,.5,-4),point(knee,ankle,.84,-3)],bright,2)
    stripe(knee,ankle,.23,.26,6,bright)
    stripe(knee,ankle,.27,.29,6,shade)
    def q(x,y):return rot((x,y),tilt,ankle)
    poly([q(*p) for p in shoe],'#343243' if near else '#252534','#171626',1.4)
    line([q(-7,6),q(5,6),q(17,6)],'#131426',2)
    line([q(-7,4),q(-1,5),q(15,5)],'#696074' if near else '#45405c',1.1)
    line([q(2,-2),q(0,4)],'#151627',3)
    line([q(9,2),q(14,3)],'#9f94a2',1.4)
    oval(q(1,1),1.4,1.1,'#e9b571')
    return ankle,knee
def arm(t,near,base):
    # Opposite the stepping leg. Wrists follow the elbow with a small lag.
    a,b=joints(t)[3:5]
    # Scale hand excursion about a relaxed resting pose. Refit both
    # bones to the new wrist, so the sleeves stay the same length.
    dx,dy=at(at((0,0),a,32),b,31)
    dx,dy=lerp(19,dx,.75),lerp(33,dy,.75)
    hand=add(base,(dx,dy))
    r=hypot(dx,dy)
    along=(32**2-31**2+r**2)/(2*r)
    bend=sqrt(max(0.0,32**2-along**2))
    elbow=point(base,hand,along/r,bend)
    b=atan2(hand[1]-elbow[1],hand[0]-elbow[0])
    linec='#0a1b36'; dark='#102844' if near else '#101d37'
    blue='#23517b' if near else '#183653'
    lit='#43769b' if near else '#244b69'
    bone(base,elbow,[(-.08,6,6),(.08,8.2,8),(.42,7,7),(.84,6.3,6),(1.09,6,6.5)],dark,linec)
    poly([point(base,elbow,u,k) for u,k in [(-.07,-5),(.17,-7),(.52,-5),(.89,-4),(1,1),(.65,0),(.56,4),(.24,3)]],blue)
    oval(base,6.5,6.5,blue)
    line([point(base,elbow,.03,-5),point(base,elbow,.23,-6),point(base,elbow,.42,-5)],lit,2.1)
    oval(elbow,6.6,6,dark)
    bone(elbow,hand,[(-.06,5,5),(.14,7.2,6.4),(.63,5.6,5.6),(.84,6.2,6.2)],dark,linec)
    line([point(elbow,hand,.02,-2.2),point(elbow,hand,.3,-3.5),point(elbow,hand,.64,-3)],blue,5)
    line([point(elbow,hand,.08,-4.2),point(elbow,hand,.58,-4.8)],lit,1.3)
    stripe(elbow,hand,.64,.84,5.9,'#121d34')
    stripe(elbow,hand,.63,.70,6.2,'#e5a956')
    stripe(elbow,hand,.65,.67,6.2,'#fff4bb')
    if near:
        stripe(base,elbow,.11,.18,6.4,'#cf8e40')
        oval(point(base,elbow,.15,-2),1.6,1.5,'#ffe48c')
    def h(x,y):return rot((x,y),b,hand)
    poly([h(*p) for p in [(-5,-4),(1,-6),(6,-5),(9,-1),(8,3),(5,6),(0,6),(-5,4)]],'#f9f0e6' if near else '#b0c2d8','#28243c')
    line([h(-3,3),h(3,4),h(7,1)],'#a7adbf',2)
    line([h(0,1),h(2,-2),h(6,0)],'#b3afba',1)
    line([h(-2,-4),h(3,-4)],'#ffffff',1.8)
def frame(i):
    global dr
    t=i/N
    out=Image.new('RGBA',(256*S,256*S))
    dr=ImageDraw.Draw(out)
    wave=cos(t*TAU);rhythm=sin(2*TAU*t)
    hx=HIP+1.3*sin(TAU*t);hy=hip_height(t)
    def tr(x,y):return hx+x-y*spring(t)[1],hy+y
    def shape(pts,c,edge=None,w=1):poly([tr(*p) for p in pts],c,edge,w)
    def path(pts,c,w=1):line([tr(*p) for p in pts],c,w)
    def shoulder_pos(u):
        sx,sy=joints(u)[5:7]
        return hx+lerp(6,sx,.75),hy+sy
    shoulder=shoulder_pos(t)
    arm((t+.5)%1,False,shoulder_pos((t+.5)%1))
    leg((t+.5)%1,False,(hx+2,hy))
    leg(t,True,(hx-1,hy))
    # Pleated skirt follows the pelvis, lifted at the back in flight.
    hem=14+2.6*sin(2*TAU*t-.85)
    shape([(-17,-14),(13,-14),(28,hem+1),(18,hem+2),(7,hem+4),(-13,hem+3),(-32,hem-3)],'#11223f','#111933',1.4)
    for k in range(7):
        x=-16+4.4*k
        u=-31+8.25*k
        h=hem+3-abs(k-4)*1.4+1.2*sin(2*TAU*t+.4*k)
        shape([(x,-11),(x+4,-11),(u+7.6,h-1),(u+1,h)],'#23476b','#142744',.65)
        path([(x+3,-7),(u+6,h-3)],'#3c6288',1.4)
    shape([(-17,-8),(-13,-30),(-15,-50),(-10,-60),(10,-60),(19,-51),(21,-41),(15,-28),(16,-10),(21,0),(4,2),(-21,-1)],'#173655','#09182e',1.6)
    shape([(-6,-55),(10,-58),(18,-49),(20,-41),(15,-29),(16,-6),(-1,-8),(-6,-28)],'#205078')
    path([(11,-56),(18,-47),(18,-42),(14,-37)],'#4786aa',2)
    path([(8,-57),(9,-37),(7,-23),(10,0)],'#fce1a3',1.3)
    path([(-17,-1),(6,1),(20,-1)],'#b5c7d5',1.5)
    for yy in [-47,-39,-30,-9]:oval(tr(12,yy),1.1,1.1,'#ffce75')
    shape([(-15,-19),(16,-20),(17,-14),(-16,-13)],'#101b30')
    shape([(5,-20),(12,-20),(12,-14),(5,-14)],'#352c3d','#ecae54',1.4)
    # Leather mailbag, on a strap that lags the shoulder rotation.
    bag=tr(-29+2.5*sin(TAU*t-.25),-6+3.4*sin(2*TAU*t-1.35))
    strap=[tr(3,-55),tr(0,-33),bag]
    line(strap,'#402638',6)
    line(strap,'#b36b37',3.1)
    line([tr(-10,-51),add(bag,(-8,-6))],'#502f30',2.5)
    def leather(pts,c,o=None):poly([rot(p,.24+.16*rhythm,bag) for p in pts],c,o,1)
    leather([(-17,-15),(12,-14),(17,-9),(17,12),(12,15),(-14,15),(-17,10)],'#5b3030','#301929')
    leather([(-12,-10),(16,-10),(16,12),(-11,12)],'#96452e','#402437')
    leather([(-14,-14),(12,-14),(16,-11),(15,-1),(2,4),(-12,0)],'#be6337','#472334')
    leather([(-13,-12),(12,-13),(15,-9),(10,-10),(-11,-10)],'#eb9956')
    leather([(-1,-3),(5,-3),(5,4),(-1,4)],'#edb957','#522c2f')
    shape([(-9,-56),(-11,-65),(10,-65),(10,-54),(4,-50)],'#132a45','#13203b')
    path([(9,-65),(9,-55),(3,-52)],'#ffcb76',1.5)
    # Wrapping shoulder seam follows the rib cage on the backswing.
    if shoulder[0]<hx+1:
        line([tr(0,-54),shoulder],'#162e49',15)
        line([tr(0,-56),add(shoulder,(0,-3))],'#29567b',6)
    arm(t,True,shoulder)
    # A pinned ponytail root. The travelling wave only moves the loose tip.
    final=out.resize((256,256),Image.Resampling.LANCZOS)
    arr=np.array(final);arr[:,:,3]=np.where(arr[:,:,3]>112,255,0)
    final=Image.fromarray(arr)
    head=Image.new('RGBA',(124,80))
    for column in range(crown.width):
        u=max(0,(52-column)/52)
        dy=round(9*u*sin(2*TAU*t+u*1.6-1.1))
        head.alpha_composite(crown.crop((column,0,column+1,crown.height)),(column+6,10+dy))
    # The runner keeps a relaxed, happy expression, painted in face
    # coordinates so the smile and catchlights move with her chin.
    face=ImageDraw.Draw(head)
    face.ellipse((83,60,89,62),'#ffb89f')
    face.line([(84,61),(87,61)],'#ff967f')
    face.point((85,60),'#ffdfbb')
    face.rectangle((86,54,87,55),'#e0fcff')
    face.point((89,57),'#73ddff')
    face.polygon([(89,65),(91,66),(95,65),(94,68),(92,69),(90,67)],fill='#9b4751')
    face.line([(91,66),(93,66)],fill='#fff8e4')
    face.line([(92,68),(93,68)],fill='#ff8980')
    face.point((89,65),'#bf6960')
    head=head.rotate(4.0+1.35*sin(2*TAU*t-.7),Image.Resampling.NEAREST,center=(80,40))
    final.alpha_composite(head,(round(hx-74+spring(t)[1]*74),round(hy-127)))
    return final
if __name__=='__main__':
    frames=[frame(i) for i in range(N)]
    atlas=Image.new('RGBA',(8*256,6*256))
    for i,f in enumerate(frames):atlas.alpha_composite(f,((i%8)*256,(i//8)*256))
    atlas.save(A/'sakura_run_v18.png',optimize=True)
    sheet=Image.new('RGB',(4*220,2*240),'#aac6ce')
    for j in range(8):
        cell=frames[j*6].crop((10,10,230,250))
        sheet.paste(cell,((j%4)*220,(j//4)*240),cell)
    sheet.save('/tmp/stride.png')
