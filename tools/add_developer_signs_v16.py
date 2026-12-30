#!/usr/bin/env python3
"""Integrate the developer name as small painted storefront plaques.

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
# (block index, x, y) — each plaque attached to a recognizable façade.
PLACEMENTS={
  1: [(0,159,91),(2,214,81)],
  2: [(0,169,91),(2,219,91)],
  3: [(0,49,91),(2,53,91)],
  4: [(0,155,91),(2,60,93)],
  5: [(0,265,89),(2,54,87)],
  6: [(0,76,84),(2,219,91)],
  7: [(0,63,72),(2,357,91)],
  8: [(0,70,96),(2,365,92)],
  9: [(0,153,100),(2,204,82)],
 10: [(0,49,101),(2,205,96)],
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
    for ch,positions in PLACEMENTS.items():
        path=ROOT/f"assets/districts/c{ch}/near.png"
        im=Image.open(path).convert("RGBA")
        for block,x,y in positions:
            actual=im.crop((block*480+x,y,block*480+x+WIDTH,y+HEIGHT))
            assert actual.tobytes()==ideal.tobytes(),f"Missing/mismatched plaque {ch}/{block}: {NAME}"
    print(f"Verified {sum(map(len,PLACEMENTS.values()))} exact pixel-text plaques on ten districts: {NAME}")
def apply():
    for ch,positions in PLACEMENTS.items():
        path=ROOT/f"assets/districts/c{ch}/near.png"
        im=Image.open(path).convert("RGBA")
        assert im.size==(1920,160),str(path)
        draw=ImageDraw.Draw(im)
        for block,x,y in positions:sign(draw,block*480+x,y)
        im.save(path,optimize=True)
    print(f"Painted {sum(map(len,PLACEMENTS.values()))} developer storefront signs: {NAME}")
if __name__=="__main__":
    if "--verify" not in sys.argv:apply()
    verify()
