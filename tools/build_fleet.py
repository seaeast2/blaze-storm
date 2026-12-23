"""Rebuild regional Q7 meshes and separate tank parts after the original eight models."""
from pathlib import Path
from struct import pack, unpack_from
from math import cos, sin, pi

bank = Path(__file__).resolve().parents[1] / "assets/fleet.bin"
data = bank.read_bytes()
end = 0
for model_id in range(8):
    nv, nf = unpack_from("<HH", data, end)
    if model_id == 7:
        player = [unpack_from("<hhh", data, end+4+i*6) for i in range(nv)]
        player_faces = data[end+4+nv*6:end+4+nv*6+nf*8]
    end += 4 + nv*6 + nf*8
assert end <= len(data)
out = bytearray(data[:end])
points, faces = [], []
steel, dark, light, red, glass = 0x596482, 0x17243a, 0xe4f2ff, 0xff5227, 0x47f2ff

def color(c, factor):
    r,g,b = [int(((c>>s)&255)*factor) for s in (16,8,0)]
    return (r>>3)<<11 | (g>>2)<<5 | (b>>3)

def hull(x,y,z,w,h,d,c,tip=1.0,top=1.0):
    # Two trapezoids with independent bow and roof tapers.
    first = len(points)
    for up in (-1,1):
        k = 1 if up<0 else top
        for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]:
            points.append((round(x+u*w*k*(tip if v>0 else 1)),round(y+up*h),round(z+v*d*k)))
    for a,b,f in [(0,1,.5),(1,2,.65),(2,3,.8),(3,0,.55)]:
        face(first,a,b,b+4,a+4,color(c,f))
    face(first,4,5,6,7,color(c,1))

def face(offset,a,b,c,d,rgb):
    for i,j,k in [(a,b,c),(c,d,a)]:
        faces.append((offset+i,offset+j,offset+k,rgb))

def turret(w,dual=False):
    hull(0,20,7,w,18,34,steel,.87,.85)
    for x in ([-15,15] if dual else [0]):
        hull(x,28,68,6,6,50,light)
        hull(x,28,113,8,7,9,dark)
    hull(0,41,2,17,4,10,red)

def naval(heavy):
    w=58 if heavy else 36
    hull(0,-11,-25,w,16,90,steel)
    hull(0,-11,92,w,16,28,light,.08)
    hull(0,14,-43,w*.72,20,34,light,.8,.8)
    hull(0,36,-33,21,6,12,glass)
    if heavy:
        turret(30,True)
        hull(0,51,-56,6,22,6,red)
    else:
        hull(0,13,32,16,7,45,red,.08)
        for side in [-1,1]:
            hull(44*side,0,-50,8,12,46,red,.6)

def tank(paint,heavy,complete=True):
    hull(0,0,0,71,16,80,paint,.88)
    for d in (-1,1):
        hull(68*d,0,0,19,20,95,dark)
        for j in range(-3,4):
            hull(68*d,21,25*j,16,3,7,steel)
    hull(0,17,-9,50,10,53,paint,.92)
    if complete:turret(39,heavy)
    if heavy:
        for d in (-1,1):
            hull(42*d,35,-40,12,11,30,red)

def rotor(paint,heavy):
    hull(0,0,16,36,28,64,paint,.56,.77)
    hull(0,0,-69,13,12,51,steel,1.48)
    hull(0,13,57,20,12,20,glass,.5)
    hull(0,5,-107,48,7,12,paint)
    for d in (-1,1):
        hull(45*d,-7,4,19,9,34,red if heavy else steel)
    hull(0,36,0,6,12,6,dark)
    hull(0,49,0,125,3,7,light)

def walker(paint,heavy):
    hull(0,8,0,51,25,52,paint,.76,.81)
    for side in [-1,1]:
        for z in [-1,1]:
            hull(side*60,0,z*34,21,10,14,steel)
            hull(side*78,-13,z*55,13,21,28,paint,.6)
            hull(side*78,9,z*64,9,4,10,red)
    turret(32,heavy)

def wing(paint,heavy):
    hull(0,0,-16,122,8,36,paint,.32)
    hull(0,5,0,29,23,108,light,.18,.8)
    hull(0,29,26,13,8,24,glass,.5)
    for side in [-1,1]:
        hull(side*68,0,-28,18,19,65,steel,.7)
        hull(side*68,0,-95,14,14,10,red)
        if heavy:hull(side*96,4,8,10,11,51,paint,.5)

def saucer(heavy):
    hull(0,0,0,43,32,44,0xb076ff,.8,.6)
    for j in range(12):
        a=pi*j/6
        hull(77*cos(a),0,77*sin(a),24,10,24,glass if j%3==0 else steel)
    hull(0,33,0,22,6,24,light)
    if heavy:turret(26,True)

def save_mesh():
    out.extend(pack("<HH",len(points),len(faces)))
    for v in points:out.extend(pack("<hhh",*v))
    for f in faces:out.extend(pack("<HHHH",*f))
    points.clear()
    faces.clear()

for zone in range(8):
    for heavy in (False,True):
        points.clear()
        faces.clear()
        if zone==0:naval(heavy)
        if zone==1:
            if heavy:wing(0x269ec7,True)
            else:rotor(0x389edf,False)
        if zone==2:tank(0xe6ae52,heavy)
        if zone==3:walker(0xcd6650,heavy)
        if zone==4:
            if heavy:tank(0x8fae48,True)
            else:rotor(0x7fa84c,False)
        if zone==5:walker(0xff9324,heavy)
        if zone==6:wing(0x496afa if not heavy else 0xcf4755,heavy)
        if zone==7:saucer(heavy)
        save_mesh()

# 24..26 chassis, 27..28 independent turrets. Preserve complete editor models.
for paint,heavy in [(0xe6ae52,False),(0xe6ae52,True),(0x8fae48,True)]:
    tank(paint,heavy,False)
    save_mesh()
for heavy in (False, True):
    turret(39,heavy)
    save_mesh()
# 29..32 left, 33..36 right. Yaw 8 maps local -X to screen right.
for side in (-1, 1):
    for step in range(1, 5):
        angle = side * step * 8 * pi / 180
        c, s = cos(angle), sin(angle)
        out.extend(pack("<HH", len(player), len(player_faces)//8))
        for x, y, z in player:
            out.extend(pack("<hhh", round(c*x-s*y), round(s*x+c*y), z))
        out.extend(player_faces)
# Keep the separately baked boss models when rebuilding the common fleet.
offset = 0
for _ in range(37):
    nv, nf = unpack_from("<HH", data, offset)
    offset += 4 + nv*6 + nf*8
out.extend(data[offset:])
bank.write_bytes(out)
