"""Generate a fixed repertoire. No freetype, fonts or codepage library on ARM."""
import json,struct,sys
from pathlib import Path
from PIL import Image,ImageFont,ImageDraw

table=json.loads(Path("assets/localization.json").read_text())
font=ImageFont.truetype(sys.argv[1],12)
chars=sorted({c for v in table.values() for c in v if ord(c)>127})
assert all(0xac00<=ord(c)<=0xd7a3 for c in chars)
assert len(chars)<=384
with open('assets/font12.bin','wb') as out:
    for ch in chars:
        im=Image.new('L',(12,12))
        d=ImageDraw.Draw(im)
        a,b,c,e=d.textbbox((0,0),ch,font=font)
        d.text(((12-c-a)//2,(12-e-b)//2),ch,font=font,fill=255)
        rows=[sum((im.getpixel((x,y))>=98)<<x for x in range(12)) for y in range(12)]
        out.write(struct.pack('<13H',ord(ch),*rows))
print(len(table),'phrases',len(chars),'glyphs')
