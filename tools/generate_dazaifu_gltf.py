#!/usr/bin/env python3
"""Generate Dazaifu hybrid 3D from Nam's real photos/video frames.

Same photographic-hybrid method as Kagoshima-Chuo: real-photo textures
(school 日本経済大学 + 太宰府天満宮 frames bundled as .jpg.b64) on
low-poly geometry. Not Gaussian Splatting / photogrammetry.

Run: python3 tools/generate_dazaifu_gltf.py [--render /tmp/dazaifu.png]
"""
from __future__ import annotations
import argparse, math, random, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import generate_kagoshima_chuo_gltf as k
from generate_kagoshima_chuo_gltf import Scene, Mesh, hexcol, load_b64, jpeg, sign_texture

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/models/dazaifu_hybrid.gltf"

def textures():
    t = {}
    def photo(name, asset, size, q=70):
        im = load_b64(asset)
        t[name] = jpeg(im.resize(size), q)
    photo("road", "dazaifu_road", (768, 432))
    photo("university", "dazaifu_university", (640, 400))
    photo("gate", "dazaifu_gate", (640, 400))
    photo("stairs", "dazaifu_stairs", (640, 400))
    photo("torii_photo", "dazaifu_tenmangu_torii", (640, 400))
    photo("bridge_photo", "dazaifu_tenmangu_bridge", (640, 400))
    photo("hall_photo", "dazaifu_tenmangu_hall", (768, 432))
    photo("pond_photo", "dazaifu_tenmangu_pond", (640, 400))
    photo("temizuya_photo", "dazaifu_tenmangu_temizuya", (640, 400))
    photo("umegae_photo", "dazaifu_umegae", (640, 400))
    t["uni_sign"] = jpeg(sign_texture("日本経済大学", "NIHON KEIZAI UNIVERSITY", (245,247,248), (31,55,78), (768,144), (200,40,50)), 82)
    t["tenmangu_sign"] = jpeg(sign_texture("太宰府天満宮", "DAZAIFU TENMANGU", (250,246,238), (120,40,30), (768,144), (190,40,35)), 82)
    t["bridge_sign"] = jpeg(sign_texture("太鼓橋", "Taikobashi", (250,246,238), (140,35,30), (384,128)), 82)
    return t

def cherry(s, x, z, scale=1.0, pink=True):
    m, sh = s.m("color"), s.m("shadow")
    sh.disc((x+2*scale, .16, z+1*scale), 6*scale, 4*scale, (20,30,28))
    m.cylinder((x,0,z),(x+.5*scale,10*scale,z), .6*scale, hexcol("#4a3428"), 8)
    cols = ["#f4b8c8","#f7c9d4","#efa9bd","#f9d7de"] if pink else ["#2f6b3c","#3d7d45","#548c4b","#6b9a52"]
    for i,(dx,dy,dz,r) in enumerate([(0,14,0,7),(-4.5,11.5,1,5.2),(4.5,12,-1,5.4),(0,18,.5,5.4),(-2,9.5,-2.5,4.2)]):
        m.sphere((x+dx*scale,dy*scale,z+dz*scale),(r*scale,r*.75*scale,r*scale),hexcol(cols[i%4]),9,6)

def lantern(s, x, z, scale=1.0):
    m = s.m("color"); stone = hexcol("#8b8d88"); dark = hexcol("#6d6f6a")
    s.m("shadow").disc((x+1,.16,z+.6),2.6*scale,1.8*scale,(20,30,28))
    m.box((x,.8*scale,z),(3.4*scale,1.6*scale,3.4*scale),dark)
    m.cylinder((x,1.6*scale,z),(x,6*scale,z),.8*scale,stone,8)
    m.box((x,7.2*scale,z),(3*scale,2.4*scale,3*scale),stone)
    m.plane((x,7.2*scale,z+1.53*scale),1.6*scale,1.5*scale,hexcol("#ffe9a8"))
    m.cone((x,9.6*scale,z),3.1*scale,2.4*scale,dark,4)
    m.sphere((x,11.2*scale,z),(.7*scale,.9*scale,.7*scale),stone,8,6)

def torii(s, x, z, scale=1.0):
    m = s.m("color"); red = hexcol("#c22e24"); dark = hexcol("#8e1f18")
    for dx in (-11,11):
        s.m("shadow").disc((x+dx*scale+1.5,.16,z+1),3.4*scale,2.4*scale,(20,30,28))
        m.cylinder((x+dx*scale,0,z),(x+dx*scale*.92,26*scale,z),1.7*scale,red,12)
        m.cylinder((x+dx*scale,.6*scale,z),(x+dx*scale,3*scale,z),2.1*scale,dark,12)
    # kasagi (curved top beam, segmented) + shimaki + nuki + centre plaque
    for i in range(9):
        t=(i-4)/4; m.box((x+t*17*scale,(30.5+1.6*t*t)*scale,z),(4.6*scale,2.6*scale,3.4*scale),red,rot=0)
    m.box((x,27.6*scale,z),(31*scale,2*scale,2.8*scale),red)
    m.box((x,20*scale,z),(27*scale,1.8*scale,2.2*scale),red)
    m.box((x,23.8*scale,z),(1.8*scale,5.6*scale,2.4*scale),red)
    m.box((x,24*scale,z+1.35*scale),(4.6*scale,5*scale,.4*scale),hexcol("#2b2b2b"))

def bridge(s, x, z):
    m = s.m("color"); red = hexcol("#b83226")
    # Arched deck segments across pond (along x)
    for i in range(13):
        t=(i-6)/6; y=2.2+5.2*(1-t*t); ang=math.degrees(math.atan2(-2*5.2*t/6, 4.6))
        m.box((x+t*27.6,y,z),(5.2,.9,11),hexcol("#7a4a34"))
        for dz in (-5.2,5.2):
            m.box((x+t*27.6,y+2.6,z+dz),(5.2,.55,.55),red)
            m.cylinder((x+t*27.6,y,z+dz),(x+t*27.6,y+2.6,z+dz),.32,red,7)
    for dx in (-14,0,14):
        m.cylinder((x+dx,-1,z-4),(x+dx,4.5,z-4),.8,hexcol("#5d3a28"),8)
        m.cylinder((x+dx,-1,z+4),(x+dx,4.5,z+4),.8,hexcol("#5d3a28"),8)

def roof(s, x, y, z, w, d, color="#3d4148"):
    m=s.m("color")
    # Hip-ish roof: two sloped quads + ridge
    hw, hd = w/2, d/2
    m.quad((x-hw,y,z+hd),(x+hw,y,z+hd),(x+hw*.72,y+7,z),(x-hw*.72,y+7,z),hexcol(color))
    m.quad((x+hw,y,z-hd),(x-hw,y,z-hd),(x-hw*.72,y+7,z),(x+hw*.72,y+7,z),hexcol(color))
    m.box((x,y+7.3,z),(w*.74,1.1,2.2),hexcol("#2c2f36"))

def build():
    s=Scene(); c=s.m("color"); sh=s.m("shadow")
    # Far real-photo backdrops: cherry road west, hall east
    c.box((-150,30,-154),(304,62,4),hexcol("#9db3a0"))
    s.m("road").plane((-150,30,-151.8),300,58)
    c.box((170,31,-159),(304,64,4),hexcol("#8fa88f"))
    s.m("hall_photo").plane((170,31,-156.8),300,60)
    # Ground: grass, stone sandō path west-east, campus plaza
    c.ground((0,0,0),560,260,hexcol("#7d9a68"))
    c.ground((0,.06,28),560,34,hexcol("#cfc6b2"))          # sandō
    for x in range(-270,271,18):
        c.ground((x,.1,28),.6,34,hexcol("#b3a98f"))
    c.ground((-185,.07,-28),150,90,hexcol("#c9c2b0"))       # campus plaza
    # Pond under bridge
    c.disc((105,.12,28),52,34,hexcol("#4d7d8a"),24)
    c.disc((105,.15,28),46,29,hexcol("#5f93a3"),24)
    for i in range(14):
        r=random.Random(i); c.disc((105+r.randint(-38,38),.2,28+r.randint(-20,20)),2.6,1.7,hexcol("#e8873a" if i%3 else "#f2f2f2"),8)
    # University building west with real-photo facade + sign
    sh.ground((-185,.13,-52),140,30,(25,32,36))
    c.box((-185,26,-78),(132,52,44),hexcol("#cbb9a0"),top_color=hexcol("#8a7a66"))
    s.m("university").plane((-185,27,-55.6),128,46)
    s.m("uni_sign").plane((-185,56,-55.4),86,13)
    c.box((-185,53,-78),(138,3,48),hexcol("#6b5d4e"))
    s.m("gate").plane((-112,17,-58),52,32)
    s.m("stairs").plane((-258,17,-58),52,32)
    # Tenmangu hall east: photo facade, roof, steps
    sh.ground((205,.13,-48),130,30,(25,32,36))
    c.box((205,20,-76),(118,40,42),hexcol("#e8ddc8"),top_color=hexcol("#8a7a66"))
    s.m("hall_photo").plane((205,21,-54.6),114,37)
    roof(s,205,40,-76,132,54)
    s.m("tenmangu_sign").plane((205,47,-54.2),72,11)
    for i in range(4):
        c.box((205,1+i*1.1,-48+i*2.2),(64,2.2,4.4),hexcol("#b9b2a2"))
    # Torii + lanterns centre, bridge over pond, temizuya + umegae stalls
    torii(s,0,28,1.05)
    lantern(s,-24,8); lantern(s,24,8); lantern(s,-24,50); lantern(s,24,50)
    lantern(s,168,2); lantern(s,242,2)
    bridge(s,105,28)
    s.m("bridge_sign").plane((72,10,46),24,7)
    c.box((-58,20,-72),(69,43,3),hexcol("#7d7466"))
    s.m("torii_photo").plane((-58,20,-70),66,40)
    c.box((105,18,-86),(75,45,3),hexcol("#7d7466"))
    s.m("bridge_photo").plane((105,18,-84),72,42)
    c.box((52,15,-80),(55,35,3),hexcol("#7d7466"))
    s.m("pond_photo").plane((52,15,-78),52,32)
    c.box((150,15,-72),(55,35,3),hexcol("#7d7466"))
    s.m("temizuya_photo").plane((150,15,-70),52,32)
    c.box((-42,14,76),(59,37,3),hexcol("#7d7466"))
    s.m("umegae_photo").plane((-42,14,78),56,34)
    # Temizuya basin + umegae stall geometry
    c.box((150,4,-38),(20,8,10),hexcol("#8b8d88")); c.disc((150,8.3,-38),8.5,3.6,hexcol("#6fa3b5"),16)
    c.box((-42,7,58),(30,14,14),hexcol("#8a5a3c"),top_color=hexcol("#5d3a28"))
    c.box((-42,16,58),(34,2,18),hexcol("#a33b2e"))
    # Cherry + pine rows along sandō and campus
    for i,x in enumerate(range(-260,261,36)):
        if abs(x-105)<58: continue
        cherry(s,x,2,1.0+(i%3)*.12,pink=(i%3!=2))
        cherry(s,x+18,56,.9+(i%2)*.15,pink=(i%4!=3))
    for x in (-240,-130,150,255):
        cherry(s,x,-38,1.15,pink=False)
    # NPC silhouettes (reuse Kagoshima npc)
    for x,z,coat,rot in [(-170,20,"#315b7d",20),(-60,36,"#7a3b4f",-15),(30,40,"#2e6b4f",10),(140,44,"#8a5a2b",-20),(215,18,"#4f4a7a",15)]:
        k.npc(s,x,z,coat,rot)
    # Falling petals hint: small pink discs in air
    for i in range(60):
        r=random.Random(100+i)
        c.disc((r.randint(-260,260),r.randint(6,26),r.randint(-10,60)),.9,.6,hexcol("#f7c9d4"),6)
    return s

def main():
    ap=argparse.ArgumentParser(); ap.add_argument("--render",type=Path); a=ap.parse_args()
    tex=textures(); scene=build(); data=k.gltf_bytes(scene,tex)
    # Patch scene name/credit for Dazaifu
    import json
    doc=json.loads(data); doc["scenes"][0]["name"]="Dazaifu university / Tenmangu hybrid"
    doc["extras"]={"photoCredit":"Dazaifu photographs and video frames by Nam","technique":"Photographic hybrid diorama: real-photo textures plus low-poly geometry","notGaussianSplatting":True}
    for n in doc["nodes"]: n["name"]=n["name"].replace("Kagoshima-Chuo","Dazaifu")
    data=json.dumps(doc,ensure_ascii=False,separators=(",",":")).encode()
    OUT.write_bytes(data)
    verts=sum(len(m.pos) for m in scene.meshes.values()); tris=sum(len(m.idx)//3 for m in scene.meshes.values())
    print(f"wrote {OUT} {len(data)} bytes, {verts} vertices, {tris} triangles, {len(tex)} textures")
    if a.render:
        k.render(scene,tex,a.render); print(f"rendered {a.render}")

if __name__=="__main__": main()
