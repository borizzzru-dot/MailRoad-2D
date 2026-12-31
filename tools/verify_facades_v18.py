#!/usr/bin/env python3
"""Check that original town façade openings have a masonry margin and that
every shipped street and skyline matches the deterministic clean generator.
Test the generator without rewriting the release assets.
"""
import itertools
from PIL import Image
import generate_city_v15 as city
from generate_district_art import distant_openings

def disjoint(a,b,margin=0):
    return (a[0]+a[2]+margin<=b[0] or b[0]+b[2]+margin<=a[0]
            or a[1]+a[3]+margin<=b[1] or b[1]+b[3]+margin<=a[1])

def main():
    for w in range(17,50):
        for h in range(17,64):
            door,windows=distant_openings(10,30,w,h)
            for a in windows:
                x,y,aw,ah=a
                assert x>=13 and y>=33 and x+aw<=10+w-3 and y+ah<=30+h-3
                assert disjoint(a,door,2), (w,h,a,door)
            assert all(disjoint(a,b,2) for a,b in itertools.combinations(windows,2))
    for ch,p in city.P.items():
        for name,expected in [('near',city.near_strip(ch,p)),('hills',city.skyline(ch,p))]:
            actual=Image.open(city.DIST/f'c{ch}'/f'{name}.png').convert('RGBA')
            assert actual.size==expected.size, (ch,name,actual.size)
            assert actual.tobytes()==expected.tobytes(),(ch,name,'unexpected paint or old composition')
    print('PASS: 1,551 façade geometries; 10 street strips + 10 skylines match clean generator')
if __name__=='__main__':
    main()
