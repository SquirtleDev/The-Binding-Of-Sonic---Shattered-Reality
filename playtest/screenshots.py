#!/usr/bin/env python3
"""Render playtest snapshots (from bot.js last-run.json) to PNG screenshots."""
import json, os
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
data = json.load(open(os.path.join(HERE, 'last-run.json')))
PAL = [((20,61,36),(28,90,51),(122,77,36)),((42,31,24),(58,42,31),(107,61,28)),((26,13,48),(38,18,69),(77,31,115))]
ECOL = {'chaser':(227,51,51),'shooter':(255,136,0),'dasher':(255,255,0),'tank':(136,136,136),
 'splitter':(51,204,51),'orbiter':(204,51,255),'mini':(102,255,102),'boss':(255,0,255),
 'turret':(153,153,153),'weaver':(0,204,255),'bomber':(255,102,0),'healer':(255,255,255)}
def render(s, path):
    img = Image.new('RGB',(1334,750),(7,11,30)); d = ImageDraw.Draw(img)
    floor,tile,wall = PAL[s['chapter']-1]
    Y = lambda y: 750-y
    d.rectangle([150,Y(660),1184,Y(105)],fill=floor)
    for x in range(12):
        for y in range(7):
            if (x+y)%2==0: d.rectangle([150+x*86,Y(105+(y+1)*86),150+(x+1)*86,Y(105+y*86)],fill=tile)
    d.rectangle([116,Y(694),1218,Y(71)],outline=wall,width=34)
    for o in s['obstacles']:
        d.rectangle([o['x'],Y(o['y']+o['h']),o['x']+o['w'],Y(o['y'])],fill=(138,90,43),outline=(90,58,24),width=4)
    for p in s['pickups']:
        d.ellipse([p['x']-14,Y(p['y'])-14,p['x']+14,Y(p['y'])+14],fill=(255,221,0))
        d.text((p['x']-20,Y(p['y'])+16),p['kind'][:6],fill=(255,255,255))
    if s['portal']:
        d.ellipse([s['portal']['x']-55,Y(s['portal']['y'])-55,s['portal']['x']+55,Y(s['portal']['y'])+55],outline=(0,255,255),width=10)
    for e in s['enemies']:
        r=e['r']; d.ellipse([e['x']-r,Y(e['y'])-r,e['x']+r,Y(e['y'])+r],fill=ECOL.get(e['kind'],(227,51,51)))
        d.rectangle([e['x']-r,Y(e['y'])-r-18,e['x']+r,Y(e['y'])-r-10],fill=(0,0,0))
        d.rectangle([e['x']-r,Y(e['y'])-r-18,e['x']-r+2*r*max(0,e['hp']/e['maxHp']),Y(e['y'])-r-10],fill=(51,255,51))
        d.text((e['x']-24,Y(e['y'])+r+4),e['kind'],fill=(255,255,255))
    px,py=s['player']['x'],Y(s['player']['y'])
    d.rectangle([px-26,py+22,px-6,py+32],fill=(227,51,51)); d.rectangle([px+8,py+22,px+28,py+32],fill=(227,51,51))
    d.ellipse([px-30,py-30,px+30,py+30],fill=(36,86,232))
    d.ellipse([px-16,py-10,px+16,py+22],fill=(242,200,148))
    d.rectangle([px-14,py-16,px-4,py-2],fill=(255,255,255)); d.rectangle([px+4,py-16,px+14,py-2],fill=(255,255,255))
    d.text((28,20),f"HP {s['hp']}/{s['maxHp']}  rings {s['rings']} keys {s['keys']} bombs {s['bombs']}  "
          f"CH{s['chapter']} FLOOR {s['floor']} {s['roomType']} t={s['time']}s items={','.join(s['items']) or 'none'}",
          fill=(255,255,255))
    for r in s['rooms']:
        x,y=map(int,r['k'].split(','))
        c=(255,255,255) if r['k']==f"{s['current']['x']},{s['current']['y']}" else \
          (227,51,51) if r['v']=='boss' else (255,221,0) if r['v']=='treasure' else \
          (0,221,221) if r['v']=='shop' else (102,136,170) if r['visited'] else (51,51,68)
        d.rectangle([1180+x*26,60-y*26,1202+x*26,82-y*26],fill=c)
    img.save(path)
snaps = data.get('snapshots') or []
for i,s in enumerate(snaps):
    render(s, os.path.join(HERE,f'shot-{i:02d}-floor{s["floor"]}-{s["roomType"]}.png'))
print(f'rendered {len(snaps)} screenshots')
