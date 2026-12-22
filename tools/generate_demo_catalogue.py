#!/usr/bin/env python3
"""Recreate the bundled original product illustrations and demo JSON (Pillow)."""
from pathlib import Path
import json
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'assets/products'
OUT.mkdir(parents=True, exist_ok=True)
NAVY = '#172A5A'
ORANGE = '#F4AB3E'
BLUE = '#9DBBE3'
INK = '#26364D'
WHITE = '#F8FAFC'
PRODUCTS = [
    ('headphones', 'Wireless Headphones', 3499, 'Over-ear wireless headphones with padded ear cups, adjustable headband and a rechargeable battery.'),
    ('smart-watch', 'Smart Watch', 5999, 'A lightweight smartwatch with activity tracking, a clear display and an adjustable strap.'),
    ('backpack', 'Everyday Backpack', 2499, 'A versatile backpack with a spacious main compartment, front pocket and padded shoulder straps.'),
    ('sneakers', 'Casual Sneakers', 4299, 'Comfortable lace-up sneakers with a cushioned sole for everyday wear.'),
    ('speaker', 'Portable Speaker', 2899, 'A compact wireless speaker designed for listening at home or on the go.'),
    ('bottle', 'Insulated Water Bottle', 1499, 'A reusable insulated bottle with a screw-top lid and easy-grip body.'),
    ('mouse', 'Wireless Mouse', 1799, 'An ergonomic wireless mouse with a scroll wheel and a compact receiver.'),
    ('lamp', 'LED Desk Lamp', 3199, 'A minimalist adjustable desk lamp for a study or work area.'),
]

for i, (slug, name, price, desc) in enumerate(PRODUCTS):
    im = Image.new('RGB', (720, 540), '#E8EDF5')
    d = ImageDraw.Draw(im)
    d.ellipse((118, 30, 602, 514), fill='#DCE5F2')
    d.ellipse((154, 447, 566, 484), fill='#C3D0E2')
    # Original clean vector-style demo artwork; not photos of actual items.
    if slug == 'headphones':
        d.arc((198, 73, 522, 400), 180, 360, fill=NAVY, width=38)
        d.arc((216, 90, 504, 383), 180, 360, fill=BLUE, width=9)
        for x in (175, 465):
            d.rounded_rectangle((x, 240, x+80, 423), radius=35, fill=INK)
            d.rounded_rectangle((x+15, 258, x+65, 405), radius=23, fill=NAVY)
        d.line((503, 350, 503, 382), fill=ORANGE, width=8)
    elif slug == 'smart-watch':
        d.rounded_rectangle((302, 40, 418, 472), radius=46, fill=INK)
        for y in (69, 91, 415, 437): d.ellipse((354, y, 366, y+12), fill=BLUE)
        d.rounded_rectangle((233, 145, 487, 372), radius=55, fill=NAVY)
        d.rounded_rectangle((251, 163, 469, 354), radius=42, fill='#0D1728')
        d.arc((294, 197, 425, 328), 270, 530, fill=ORANGE, width=12)
        d.line((359, 262, 359, 220), fill=WHITE, width=7)
        d.line((359, 262, 393, 275), fill=WHITE, width=7)
        d.rounded_rectangle((485, 215, 502, 266), radius=8, fill=INK)
    elif slug == 'backpack':
        d.rounded_rectangle((312, 66, 408, 160), radius=30, outline=INK, width=14)
        d.rounded_rectangle((174, 128, 546, 440), radius=83, fill=INK)
        d.rounded_rectangle((195, 112, 525, 450), radius=77, fill=NAVY)
        d.arc((220, 135, 500, 360), 180, 360, fill=BLUE, width=7)
        d.rounded_rectangle((240, 287, 480, 425), radius=32, fill=BLUE)
        d.line((257, 321, 463, 321), fill=NAVY, width=6)
        d.rounded_rectangle((332, 170, 388, 211), radius=8, fill=ORANGE)
    elif slug == 'sneakers':
        d.polygon([(120,370),(152,250),(256,202),(332,286),(435,329),(553,336),(600,376),(589,415),(125,415)], fill=WHITE)
        d.polygon([(152,250),(256,202),(332,286),(435,329),(553,336),(596,372),(124,383)], fill=BLUE)
        d.line([(168,259),(255,222),(315,288),(359,311)], fill=NAVY, width=15)
        for x,y in [(278,257),(298,279),(318,301)]: d.line((x-18,y+14,x+39,y-5),fill=WHITE,width=11)
        d.rounded_rectangle((115,378,605,431), radius=20, fill=NAVY)
        d.line((140,392,580,392), fill=ORANGE, width=5)
    elif slug == 'speaker':
        d.rounded_rectangle((202,140,518,440), radius=67, fill=NAVY)
        d.rounded_rectangle((222,167,498,423), radius=52, fill=INK)
        for x in range(247, 483, 18):
            for y in range(197, 401, 18): d.ellipse((x,y,x+4,y+4),fill=BLUE)
        d.rounded_rectangle((287,113,433,161),radius=20,fill=NAVY)
        d.ellipse((349,130,371,152),fill=ORANGE)
    elif slug == 'bottle':
        d.rounded_rectangle((268,118,452,453), radius=42, fill=NAVY)
        d.rounded_rectangle((285,61,435,140), radius=24, fill=INK)
        d.rounded_rectangle((288,168,310,405), radius=11, fill=BLUE)
        d.rounded_rectangle((268,278,452,332), radius=8, fill=ORANGE)
        d.line((313,77,406,77),fill=BLUE,width=5)
    elif slug == 'mouse':
        d.rounded_rectangle((235,100,485,447), radius=115, fill=NAVY)
        d.rounded_rectangle((252,112,468,421),radius=104,fill=INK)
        d.line((360,121,360,260),fill=BLUE,width=5)
        d.rounded_rectangle((346,163,374,217),radius=13,fill=ORANGE)
        d.arc((255,150,465,430),0,180,fill=BLUE,width=6)
    elif slug == 'lamp':
        d.rounded_rectangle((204,410,516,454),radius=22,fill=NAVY)
        d.line([(360,421),(360,322),(273,208),(395,123)],fill=INK,width=24,joint='curve')
        d.ellipse((251,187,295,231),fill=ORANGE)
        d.polygon([(386,104),(484,110),(532,218),(355,218)],fill=NAVY)
        d.ellipse((355,200,532,239),fill=ORANGE)
    im.resize((480,360),Image.Resampling.LANCZOS).save(OUT / f'{slug}.png', optimize=True)

records = [{'id': slug, 'name': name, 'price': price, 'description': desc,
            'imageUrl': f'assets/products/{slug}.png'} for slug,name,price,desc in PRODUCTS]
(ROOT / 'data/products_seed.json').write_text(json.dumps(records, indent=2) + '\n')
print(f'Generated {len(records)} demo products and illustrations.')
