#!/usr/bin/env python3
"""Legacy geometry used ONLY to detect accidental repeating signs in v18.

Coordinates are local to the selected 480x160 authored street block. They
are curated against the v15 scenery so the signs sit on storefronts or
buildings, never in the sky, road, or interface. Native 1-pixel glyphs are
readable with the game's nearest filtering. Deterministic and idempotent.
"""
from pathlib import Path
import sys
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parent.parent
NAME="Al29BUYO"
GLYPHS={
    "A": ("01110","10001","10001","11111","10001","10001","10001"),
    "l": ("010","010","010","010","010","010","011"),
    "2": ("01110","10001","00001","00010","00100","01000","11111"),
    "9": ("01110","10001","10001","01111","00001","00010","11100"),
    "B": ("11110","10001","10001","11110","10001","10001","11110"),
    "U": ("10001","10001","10001","10001","10001","10001","01110"),
    "Y": ("10001","10001","01010","00100","00100","00100","00100"),
    "O": ("01110","10001","10001","10001","10001","10001","01110"),
}
WIDTH,HEIGHT=52,13
def sign(draw,x,y):
    # Walnut mount + thin gold rim and dark petrol-blue hand-painted board.
    draw.rectangle((x,y,x+WIDTH-1,y+HEIGHT-1),fill="#473744")
    draw.rectangle((x+1,y+1,x+WIDTH-2,y+HEIGHT-2),fill="#d5ae72")
    draw.rectangle((x+2,y+2,x+WIDTH-3,y+HEIGHT-3),fill="#25485a")
    draw.line([(x+3,y+2),(x+WIDTH-4,y+2)],fill="#70929a",width=1)
    draw.line([(x+3,y+HEIGHT-3),(x+WIDTH-4,y+HEIGHT-3)],fill="#193846",width=1)
    text_width=sum(len(GLYPHS[c][0]) for c in NAME)+len(NAME)-1
    xx=x+(WIDTH-text_width)//2
    for c in NAME:
        for row,bits in enumerate(GLYPHS[c]):
            for col,bit in enumerate(bits):
                if bit=="1":
                    draw.point((xx+col,y+3+row),fill="#fff3cc")
        xx+=len(GLYPHS[c][0])+1
def verify():
    ideal=Image.new("RGBA",(WIDTH,HEIGHT))
    sign(ImageDraw.Draw(ideal),0,0)
    # Check every location, not just the old coordinates. Match the
    # frame in native RGBA rows to catch old repeating artwork.
    line=ideal.crop((0,0,WIDTH,1)).tobytes()
    for ch in range(1,13):
        path=ROOT/f"assets/districts/c{ch}/near.png"
        im=Image.open(path).convert("RGBA")
        packed=im.tobytes()
        offset=packed.find(line)
        while offset>=0:
            if offset%4==0:
                x,y=offset//4%im.width,offset//4//im.width
                assert im.crop((x,y,x+WIDTH,y+HEIGHT)).tobytes()!=ideal.tobytes(),f"Repeated sign on district {ch}: {x},{y}"
            offset=packed.find(line,offset+1)
    print("No repeating developer plaques in 12 districts")
if __name__=="__main__": verify()
