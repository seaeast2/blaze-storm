"""Bake eight SM_Ship GLBs from POLYGON Sci-Fi Space into fleet slots 37..44."""
import ctypes as ct
import io
import json
import math
from pathlib import Path
import struct
import sys

from PIL import Image

# Map order, armor tint and illuminated panels. All ships face screen down.
SHIPS = [
    ("Cruiser_03", 0x4086AC, 0x51EDFF),
    ("Bomber_01", 0xBF3041, 0xFFB744),
    ("Fighter_Heavy_02", 0xC78329, 0x59FFEF),
    ("Stealth_04", 0x7154A9, 0xFD77BF),
    ("Bomber_03", 0x368C65, 0xECFF66),
    ("Cruiser_01", 0xAE4629, 0xFF9524),
    ("Stealth_05", 0x455287, 0x79E6FF),
    ("Bomber_02", 0xDB9D37, 0xFFF6B2),
]


def read_ship(path):
    data = path.read_bytes()
    length, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20+length])

    def view(index):
        v = doc["bufferViews"][index]
        offset = 28 + length + v.get("byteOffset", 0)
        return data[offset:offset+v["byteLength"]]

    def values(index):
        a = doc["accessors"][index]
        fmt = {"VEC3": "<3f", "VEC2": "<2f"}.get(a["type"])
        if not fmt:
            fmt = {5123: "<H", 5125: "<I"}[a["componentType"]]
        start = a.get("byteOffset", 0)
        buf = view(a["bufferView"])[start:start+a["count"]*struct.calcsize(fmt)]
        return list(struct.iter_unpack(fmt, buf))

    prim = doc["meshes"][0]["primitives"][0]
    pos = values(prim["attributes"]["POSITION"])
    uv = values(prim["attributes"]["TEXCOORD_0"])
    ids = [i for i, in values(prim["indices"])]
    atlas = Image.open(io.BytesIO(view(doc["images"][0]["bufferView"]))).convert("RGB")
    return pos, uv, ids, atlas


def bake(path, paint, lamp, simplify):
    pos, uv, ids, atlas = read_ship(path)
    verts = (ct.c_float * (len(pos)*3))(*(v for p in pos for v in p))
    indices = ct.c_uint * len(ids)
    result = indices()
    count = simplify(result, indices(*ids), len(ids), verts, len(pos), 12, 700*3, 1, None)
    if not 30 <= count <= 2100:
        raise ValueError(f"{path}: unexpected index count {count}")
    # Center the ship at the collision core. Limit distortion on slender hulls.
    axes = list(zip(*pos))
    mid = [(max(a)+min(a))/2 for a in axes]
    scale = [max(a)-min(a) for a in axes]
    extent = max(scale)
    points = {}
    faces = bytearray()
    for at in range(0, count, 3):
        tri = []
        for idx in result[at:at+3]:
            x, y, z = [(v-m)*244/max(r, extent*0.74) for v,m,r in zip(pos[idx],mid,scale)]
            tri.append((round(x), round(-z*0.75), round(y)))
        a,b,c = tri
        u,v,w = [j-i for i,j in zip(a,b)]
        l,m,n = [j-i for i,j in zip(a,c)]
        nx,ny,nz = v*n-w*m,w*l-u*n,u*m-v*l
        norm = math.hypot(nx,ny,nz)
        if not norm:
            continue
        light = 0.42 + 0.82*abs((-0.55*nx+0.75*ny-0.36*nz)/norm)
        s,t = uv[result[at]]
        rgb = atlas.getpixel((int(s%1*atlas.width),int(t%1*atlas.height)))
        value = sum(rgb)/765
        # High-contrast livery follows the hull across mirrored wing panels.
        wing = abs(sum(p[0] for p in tri))/3
        bow = sum(p[2] for p in tri)/3
        tint = paint
        if wing < 15 or 67 < wing+bow*0.23 < 82:
            tint = 0xCFDFEC
        elif 41 < wing < 49 or max(rgb)-min(rgb)>85:
            tint = lamp
            light = max(1.0,light)
        elif 85 < wing < 97:
            tint = 0x263349
        channels = []
        for shift in (16,8,0):
            base = (tint>>shift)&255
            color = (base*(0.87+value*0.4)+value*74+12)*light
            channels.append(min(255,round(color)))
        r,g,b = channels
        color = (r>>3)<<11 | (g>>2)<<5 | (b>>3)
        faces.extend(struct.pack("<4H", *(points.setdefault(p,len(points)) for p in tri), color))
    print(path.stem,len(points),len(faces)//8)
    return (struct.pack("<HH",len(points),len(faces)//8)
            + b"".join(struct.pack("<3h",*p) for p in points) + faces)


if __name__ == "__main__":
    folder, library = sys.argv[1:]
    simplify = ct.CDLL(library).meshopt_simplifySloppy
    simplify.restype = ct.c_size_t
    simplify.argtypes = [ct.c_void_p,ct.c_void_p,ct.c_size_t,ct.c_void_p,ct.c_size_t,
                         ct.c_size_t,ct.c_size_t,ct.c_float,ct.c_void_p]
    bank = Path(__file__).resolve().parents[1]/"assets/fleet.bin"
    data = bank.read_bytes()
    end = 0
    for _ in range(37):
        nv,nf = struct.unpack_from("<HH",data,end)
        end += 4+6*nv+8*nf
    bosses = b"".join(bake(Path(folder)/f"SM_Ship_{name}.glb",paint,lamp,simplify)
                      for name,paint,lamp in SHIPS)
    bank.write_bytes(data[:end]+bosses)
