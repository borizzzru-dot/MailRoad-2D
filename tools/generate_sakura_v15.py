#!/usr/bin/env python3
"""Build the mobile atlas from original v14 keyframes + newly painted keys.

Requires pillow, numpy, scipy and opencv-python-headless. Inbetweens are
bidirectional motion-compensated, not duplicate frames or opacity crossfades.
All runtime sprites share the (128,240) feet pivot and hard alpha.
"""
from pathlib import Path
from PIL import Image, ImageOps
import numpy as np
import cv2
from scipy import ndimage
import json
import hashlib

ROOT = Path(__file__).resolve().parents[1]
ASSET = ROOT / "assets/sakura"
SOURCE = ROOT / "tools/art_sources"
CELL = 256
COLUMNS = 8
PIVOT = (128, 240)

def strip_alpha(arr: np.ndarray) -> np.ndarray:
    # The paint generator's translucent fringe has occasional color noise.
    # Keep its principal connected opaque silhouette; preserve interior detail.
    arr = arr.copy()
    mask = arr[:, :, 3] >= 160
    labels, count = ndimage.label(mask)
    counts = np.bincount(labels.ravel())
    counts[0] = 0
    if count:
        mask = labels == counts.argmax()
    # Remove tiny spurs; no smoothing of broad fine hair shapes.
    arr[:, :, 3] = np.where(mask, 255, 0).astype(np.uint8)
    arr[~mask] = 0
    return arr

def source_cells(name: str, cols: int, rows: int) -> list[Image.Image]:
    sheet = Image.open(SOURCE / name).convert("RGBA")
    w,h = sheet.size
    frames = []
    for i in range(cols * rows):
        x,y=i%cols,i//cols
        frame=sheet.crop((round(x*w/cols),round(y*h/rows),round((x+1)*w/cols),round((y+1)*h/rows)))
        cleaned = Image.fromarray(strip_alpha(np.asarray(frame)))
        frames.append(cleaned.crop(cleaned.getbbox()))
    return frames

def normalize_new(im: Image.Image, scale: float, target_max_height: int | None = None) -> np.ndarray:
    w,h=im.size
    z=scale
    if target_max_height is not None:
        z=min(z,target_max_height/h)
    # Pixel-art resize with antialias solely before quantizing hard alpha.
    new=im.resize((round(w*z),round(h*z)),Image.Resampling.LANCZOS)
    a=strip_alpha(np.asarray(new))
    new=Image.fromarray(a)
    new=new.crop(new.getbbox())
    # All keys' visible contact feet land at exactly y=239.
    out=Image.new("RGBA",(CELL,CELL))
    out.alpha_composite(new,(PIVOT[0]-new.width//2,PIVOT[1]-new.height))
    return np.asarray(out).copy()

def composited_gray(a: np.ndarray) -> np.ndarray:
    rgb = a[:,:,:3].astype(float)
    alpha=a[:,:,3:4].astype(float)/255
    rgb=rgb*alpha+104*(1-alpha)
    return cv2.cvtColor(rgb.astype(np.uint8),cv2.COLOR_RGB2GRAY)

yy,xx=np.mgrid[:CELL,:CELL].astype(np.float32)
flow_engine=cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)

def warp(a: np.ndarray, flow: np.ndarray, ratio: float) -> np.ndarray:
    # Inverse solve target=source+ratio*flow(source). 4 iterations over
    # the smoothly interpolated motion field. Sample original pixel art
    # via nearest neighbor; no fuzzy subpixel RGB.
    mx,my=xx.copy(),yy.copy()
    for _ in range(4):
        fx=cv2.remap(flow[:,:,0],mx,my,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
        fy=cv2.remap(flow[:,:,1],mx,my,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
        mx=xx-ratio*fx
        my=yy-ratio*fy
    return cv2.remap(a,mx,my,cv2.INTER_NEAREST,borderMode=cv2.BORDER_CONSTANT)

def box(a: np.ndarray) -> tuple[int,int,int,int]:
    y,x = np.where(a[:,:,3]>127)
    return int(y.min()),int(y.max()),int(x.min()),int(x.max())

def shape_preserving_fallback(a: np.ndarray,b: np.ndarray,f: np.ndarray,g: np.ndarray,ratio:float) -> np.ndarray:
    # Large occlusions (two crossing knees in a run or tucked-to-extended
    # legs in a jump) can leave one shoe unmatched in either dense flow.
    # Keep a complete keyframe's anatomy, ease its local joint/hair motion,
    # then remap its whole silhouette to the actual intermediate foot/head
    # bounds. No translucent double limbs or floating truncated stockings.
    ya0,ya1,xa0,xa1=box(a)
    yb0,yb1,xb0,xb1=box(b)
    target_y0=round((1-ratio)*ya0+ratio*yb0)
    target_y1=round((1-ratio)*ya1+ratio*yb1)
    target_xc=(1-ratio)*(xa0+xa1)/2+ratio*(xb0+xb1)/2
    # The longer keyframe is a safer basis for an unfolding leg.
    source,field,amnt=(a,f,ratio) if (ya1-ya0)>=(yb1-yb0) else (b,g,1-ratio)
    safe=np.empty_like(field)
    for j,limit in [(0,9.0),(1,5.0)]:
        safe[:,:,j]=np.clip(ndimage.gaussian_filter(field[:,:,j],4.0),-limit,limit)
    w=warp(source,safe,amnt)
    # Reject any local remap that risks losing anatomy; the global affine
    # interpolation still yields a unique, anatomically intact tween.
    if np.count_nonzero(w[:,:,3])<0.94*np.count_nonzero(source[:,:,3]):
        w=source.copy()
    y0,y1,x0,x1=box(w)
    patch=Image.fromarray(w[y0:y1+1,x0:x1+1]).resize((x1-x0+1,target_y1-target_y0+1),Image.Resampling.NEAREST)
    out=Image.new("RGBA",(CELL,CELL))
    out.alpha_composite(patch,(round(target_xc-patch.width/2),target_y0))
    return np.asarray(out).copy()

def tween(a: np.ndarray,b: np.ndarray,ratio: float=.5,grounded:bool=True)->np.ndarray:
    ga,gb=composited_gray(a),composited_gray(b)
    f=flow_engine.calc(ga,gb,None)
    g=flow_engine.calc(gb,ga,None)
    ap,bp=warp(a,f,ratio),warp(b,g,1-ratio)
    ma,mb=ap[:,:,3]>127,bp[:,:,3]>127
    sa=ndimage.distance_transform_edt(ma)-ndimage.distance_transform_edt(~ma)
    sb=ndimage.distance_transform_edt(mb)-ndimage.distance_transform_edt(~mb)
    mask = ((1-ratio)*sa+ratio*sb)>0
    # Color selection follows the better-supported warped silhouette. The
    # palette remains crisp; only the geometry is interpolated.
    choose_a= (ma & ~mb) | ((ma & mb) & (sa+(.5-ratio)*2>=sb))
    out=np.where(choose_a[:,:,None],ap,bp).copy()
    out[:,:,3]=np.where(mask,255,0).astype(np.uint8)
    out[~mask]=0
    # A small disconnected dot may occur due to very rapid overlapping feet.
    labels,n=ndimage.label(mask)
    if n>1:
        sizes=np.bincount(labels.ravel())
        sizes[0]=0
        winner=sizes.argmax()
        # Allow legitimate separate pixels only within 2px of body.
        primary=labels==winner
        mask=mask & ndimage.binary_dilation(primary,iterations=2)
        out[~mask]=0
    if grounded:
        # Preserve original airborne micro-frames, but retain the
        # interpolated baseline exactly so sneakers don't slide vertically.
        row=np.where(np.any(out[:,:,3]>127,axis=1))[0]
        arow=np.where(np.any(a[:,:,3]>127,axis=1))[0]
        brow=np.where(np.any(b[:,:,3]>127,axis=1))[0]
        desired=round((1-ratio)*int(arow[-1])+ratio*int(brow[-1]))
        if len(row):
            dy=desired-int(row[-1])
            if dy:
                out=np.roll(out,dy,axis=0)
                if dy>0: out[:dy]=0
                else: out[dy:]=0
    ya0,ya1,_,_=box(a)
    yb0,yb1,_,_=box(b)
    yo0,yo1,_,_=box(out)
    desired_top=(1-ratio)*ya0+ratio*yb0
    desired_bottom=(1-ratio)*ya1+ratio*yb1
    area=np.count_nonzero(out[:,:,3])
    minimum_area=0.91*min(np.count_nonzero(a[:,:,3]),np.count_nonzero(b[:,:,3]))
    if abs(yo0-desired_top)>7 or abs(yo1-desired_bottom)>9 or area<minimum_area:
        out=shape_preserving_fallback(a,b,f,g,ratio)
    return out

def expand(keys:list[np.ndarray],loop:bool=True,grounded:bool=True)->list[np.ndarray]:
    result=[]
    for i,key in enumerate(keys):
        result.append(key)
        if i<len(keys)-1 or loop:
            result.append(tween(key,keys[(i+1)%len(keys)],grounded=grounded))
    return result

def crop_old(i:int)->np.ndarray:
    return np.asarray(old.crop((i%8*CELL,i//8*CELL,i%8*CELL+CELL,i//8*CELL+CELL))).copy()

old=Image.open(ASSET/"sakura_right.png").convert("RGBA")
idle=expand([crop_old(i) for i in range(8)])
run=expand([crop_old(i) for i in range(8,24)])
jump=expand([crop_old(i) for i in range(24,32)],False,False)
emotion_keys=source_cells("sakura-v15-emotion-keys.png",4,2)
crouch_keys=[normalize_new(im,.465,105) for im in source_cells("sakura-v15-crouch-keys.png",4,2)]
crouch=expand(crouch_keys)
# Different action/emotional postures: generated keyframes are tightly
# cropped and aligned to existing stature, and get a short eased transition.
hurt_keys=[normalize_new(emotion_keys[i],.49,198) for i in [4,5]]
happy_keys=[normalize_new(emotion_keys[i],.49,198) for i in [6,7]]
hurt=expand(hurt_keys,False)
happy=expand(happy_keys,False)
# Additional standalone expressions suitable for a stopped hero and dialogue.
expression_keys=source_cells("sakura-v15-expression-keys.png",2,2)
worried_keys=[normalize_new(expression_keys[i],.35,198) for i in [0,1]]
celebrate_keys=[normalize_new(expression_keys[i],.35,198) for i in [2,3]]
worried=expand(worried_keys,False)
celebrate=expand(celebrate_keys,False)
groups={"idle":idle,"run":run,"jump":jump,"crouch":crouch,"hurt":hurt,"happy":happy,"worried":worried,"celebrate":celebrate}
durations={
"idle":[90]*16,"run":[32.5]*32,
# Keep v14 timing exactly: split the first seven source frame durations.
"jump":[], "crouch":[46]*16,
"hurt":[90,65,130],"happy":[90,70,150],"worried":[100,80,160],"celebrate":[110,80,180]
}
for duration in [90,90,65,70,110,70,100]:
    durations["jump"] += [duration/2,duration/2]
durations["jump"] += [120]
metadata={"cell_width":CELL,"cell_height":CELL,"columns":COLUMNS,"pivot_pixels":{"x":PIVOT[0],"y":PIVOT[1]},"pixel_filter":"nearest","mirror":"runtime flip_h (same symmetric pivot)","original_keys":32,"new_painted_crouch_keys":8,"new_painted_emotion_keys":8,"animations":{}}
all_frames=[]
for name,frames in groups.items():
    start=len(all_frames)
    all_frames.extend(frames)
    metadata["animations"][name]={"start":start,"count":len(frames),"end_inclusive":len(all_frames)-1,"durations_ms":durations[name],"loop":name in {"run","idle","crouch"}}
rows=(len(all_frames)+COLUMNS-1)//COLUMNS
metadata["rows"]=rows
metadata["total_frames"]=len(all_frames)
metadata["distinct_rasters"]=len({hashlib.sha256(frame).hexdigest() for frame in all_frames})
atlas=Image.new("RGBA",(COLUMNS*CELL,rows*CELL))
for i,frame in enumerate(all_frames):
    atlas.alpha_composite(Image.fromarray(frame),((i%COLUMNS)*CELL,(i//COLUMNS)*CELL))
atlas.save(ASSET/"sakura_v15.png",optimize=True)
(ASSET/"animations_v15.json").write_text(json.dumps(metadata,ensure_ascii=False,indent=2)+"\n")
print(json.dumps({k:v for k,v in metadata.items() if k!="animations"},indent=2))

# Review strip. Crop only for docs / QA, not runtime.
cell_size=128
preview=Image.new("RGBA",(COLUMNS*cell_size,rows*cell_size),(39,52,68,255))
for i,frame in enumerate(all_frames):
    cell=Image.fromarray(frame).resize((cell_size,cell_size),Image.Resampling.NEAREST)
    preview.alpha_composite(cell,((i%COLUMNS)*cell_size,(i//COLUMNS)*cell_size))
preview.convert("RGB").save("/tmp/sakura_v15_preview.png")
