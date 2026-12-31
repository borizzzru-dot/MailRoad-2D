#!/usr/bin/env python3
"""Contact-driven run cycle: articulated legs plus original painted upper body.
The source sprite is preserved; this is a separate 48-frame atlas.
Run from any directory with Pillow, NumPy and SciPy installed.
"""
from pathlib import Path
from math import *
from PIL import Image, ImageDraw
import numpy as np
from scipy.ndimage import label
ROOT=Path(__file__).resolve().parents[1]
CELL=256
N=48
A=ROOT/'assets/sakura'
src=Image.open(A/'sakura_right.png').convert('RGBA')
# Painted upper-body silhouettes include the cap, face, hair, uniform, arms and bag.
# The lower edges follow the skirt in the original art, replacing only the legs.
# y coordinates for each sprite key, measured on the original 256px cell.
keys=[]
hem=[161,161,156,155,158,161,160,164,163,161,160,160,163,164,165,165]
for j in range(16):
 i=j+8
 im=src.crop((i%8*CELL,i//8*CELL,(i%8+1)*CELL,(i//8+1)*CELL))
 ar=np.array(im)
 ar[hem[j]+5:,:,:]=0
 # bottom segment follows the skirt silhouette; cut out any remaining skin pixels
 rgb=ar[:,:,:3].astype(int)
 warm=(rgb[:,:,0]>rgb[:,:,2]+30)&(rgb[:,:,1]>100)&(rgb[:,:,0]>160)
 ar[(np.arange(CELL)[:,None]>=hem[j]-5)&(warm | ((rgb[:,:,0]>125)&(rgb[:,:,0]>rgb[:,:,2]+6)))]=0
 labels,n=label(ar[:,:,3]>100)
 counts=np.bincount(labels.ravel()); counts[0]=0
 ar[labels!=counts.argmax()]=0
 keys.append(Image.fromarray(ar))
def mix(a,b,t):return a+(b-a)*t
def smooth(x):return x*x*(3-2*x)
def lerp_points(points,t):
 k=min(int(t*(len(points)-1)),len(points)-2)
 f=smooth(t*(len(points)-1)-k)
 return tuple(mix(a,b,f) for a,b in zip(points[k],points[k+1]))
def foot(t):
 # Stance: fixed height and uniform backward velocity in body space.
 # Swing: heel folds back, then knee leads forwards into next strike.
 if t<.43:
  u=t/.43
  return 37-73*u,231, mix(-.15,.40,u)
 u=(t-.43)/.57
 return lerp_points([(-36,231,.4),(-39,204,1.12),(-15,184,1.0),(34,193,-.15),(37,231,-.15)],u)
def add(a,b):return a[0]+b[0],a[1]+b[1]
def mul(a,s):return a[0]*s,a[1]*s
def point(a,b,t):return add(a,mul((b[0]-a[0],b[1]-a[1]),t))
def strip(draw,a,b,wa,wb,c,edge,light):
 vx=b[0]-a[0];vy=b[1]-a[1];L=max(1,hypot(vx,vy)); n=(-vy/L,vx/L)
 p=lambda o,w:add(o,mul(n,w))
 draw.polygon([p(a,wa),p(b,wb),p(b,-wb),p(a,-wa)],fill=c,outline=edge,width=2)
 aa=point(a,b,.08);bb=point(a,b,.9)
 draw.polygon([p(aa,-wa*.65),p(bb,-wb*.65),p(bb,-wb*.15),p(aa,-wa*.15)],fill=light)
def leg(out,t,hip,near):
 d=ImageDraw.Draw(out)
 ox,fy,rot=foot(t)
 shap=[(-7,-6),(1,-7),(7,-1),(16,1),(18,5),(15,9),(-6,8),(-9,4)]
 co,si=cos(rot),sin(rot)
 sole=max(p[0]*si+p[1]*co for p in shap)
 ankle=(128+ox,239-sole if t<.43 else min(fy-2,239-sole))
 dx=ankle[0]-hip[0];dy=ankle[1]-hip[1]
 L=min(hypot(dx,dy),80.0)
 # Two bone analytic IK. Knees point forwards; lengths do not change.
 q=(dx/max(.01,hypot(dx,dy)),dy/max(.01,hypot(dx,dy)))
 l1=45;l2=43
 h=sqrt(max(0,l1*l1-((l1*l1-l2*l2+L*L)/(2*L))**2))
 along=(l1*l1-l2*l2+L*L)/(2*L)
 knee=add(add(hip,mul(q,along)),mul((q[1],-q[0]),h))
 edge='#8e5353' if near else '#654f60'
 skin='#edaf93' if near else '#c18e80'
 shine='#ffddc3' if near else '#e4b0a0'
 sock='#e6e9f4' if near else '#a7aec2'
 socklight='#fff9ff' if near else '#d3d9e6'
 # Rounded contours, no mechanical-looking knee seams. Sample spline
 # outlines from anatomical cross-sections (thigh, patella, calf, ankle).
 def normal(a,b):
  dx=b[0]-a[0];dy=b[1]-a[1];l=hypot(dx,dy)
  return (-dy/l,dx/l)
 def ribbon(sections,color,outline):
  sides=[]
  for sign in [-1,1]:
   pts=[add(p,mul(n,sign*w)) for p,n,w in sections]
   curve=[]
   for i in range(len(pts)-1):
    p0=pts[max(0,i-1)];p1=pts[i];p2=pts[i+1];p3=pts[min(len(pts)-1,i+2)]
    for k in range(9):
     u=k/9
     curve.append(tuple(.5*((2*b)+(-a+c)*u+(2*a-5*b+4*c-e)*u*u+(-a+3*b-3*c+e)*u*u*u) for a,b,c,e in zip(p0,p1,p2,p3)))
   sides.append(curve+[pts[-1]])
  d.polygon(sides[0]+sides[1][::-1],fill=color,outline=outline,width=1)
 n1=normal(hip,knee);n2=normal(knee,ankle)
 nm=((n1[0]+n2[0])*.5,(n1[1]+n2[1])*.5)
 mid=point(knee,ankle,.19)
 sections=[(hip,n1,10),(point(hip,knee,.25),n1,10.5),(point(hip,knee,.7),n1,8.6),(knee,nm,8.2),(mid,n2,7.4),(point(knee,ankle,.48),n2,8.0),(point(knee,ankle,.82),n2,5.3),(ankle,n2,4.8)]
 ribbon(sections,skin,edge)
 ribbon([(add(p,mul(n,-w*.4)),n,w*.48) for p,n,w in sections[1:5]],"#f3c1a6" if near else "#d0a298","#f3c1a6" if near else "#d0a298")
 ribbon([(add(p,mul(n,-w*.49)),n,w*.32) for p,n,w in sections[1:5]],shine,shine)
 ribbon(sections[4:],sock,'#858698')
 ribbon([(add(p,mul(n,-w*.35)),n,w*.48) for p,n,w in sections[4:]],socklight,socklight)
 # Shoe geometry rotates about ankle; intentional pivot, not stretched pixels.
 co,si=cos(rot),sin(rot)
 shap=[(-7,-6),(1,-7),(7,-1),(16,1),(18,5),(15,9),(-6,8),(-9,4)]
 drop=max(ankle[1]+p[0]*si+p[1]*co for p in shap)-239 if t<.43 else 0
 def sp(p):return (ankle[0]+p[0]*co-p[1]*si,ankle[1]+p[0]*si+p[1]*co-drop)
 d.polygon([sp(p) for p in shap],fill='#292835' if near else '#242733',outline='#151821',width=2)
 d.line([sp(p) for p in [(-6,5),(5,6),(16,5)]],fill='#4d4c58',width=2)
 d.line([sp(p) for p in [(-3,-4),(2,-4),(6,0)]],fill='#77727a',width=2)
# Keep the painted head and upper body together; this prevents neck seams.
# The original upper-body pose sequence supplies authored arm, bag and hair
# motion. The independent 48-frame articulated gait supplies leg motion.
def upper(phase):
 j=round(phase*16)%16
 return keys[j]

def frame(i):
 phase=i/N
 # A pair of suspension windows (both feet in recovery).
 stance=phase%.5/.5
 bob=round(4*cos(2*pi*stance))
 # Smooth, repeated torso rhythm with the original arm action from each half.
 j=round(phase*16)%16
 up=upper(phase)
 out=Image.new('RGBA',(CELL,CELL))
 leg(out,(phase+.5)%1,(122,152+bob),False)
 leg(out,phase,(127,152+bob),True)
 # Cap and torso do not stretch: aligned by the skirt's actual height.
 out.alpha_composite(up,(0,164-hem[j]+bob))
 # Ensure no small disconnected artifact survives the compositing.
 ar=np.array(out); labs,n=label(ar[:,:,3]>100); counts=np.bincount(labs.ravel());counts[0]=0;ar[labs!=counts.argmax()]=0;out=Image.fromarray(ar)
 return out

frames=[frame(i) for i in range(N)]
atlas=Image.new('RGBA',(8*256,6*256))
for i,f in enumerate(frames):
 atlas.alpha_composite(f,((i%8)*256,(i//8)*256))
atlas.save(A/'sakura_run_v18.png',optimize=True)
preview=Image.new('RGB',(8*144,6*222),'#9cbac1')
for i,f in enumerate(frames):
 c=f.crop((46,25,190,247));preview.paste(c,(i%8*144,i//8*222),c)
preview.save('/tmp/sakura-v18-run.png')
