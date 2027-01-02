#!/usr/bin/env python3
"""Generate the lightweight Kagoshima-Chuo hybrid 3D pilot.

The scene deliberately combines Nam's real Kagoshima photographs (already
bundled as .jpg.b64 assets) with low-poly geometry. It is a photographic
hybrid / diorama, not Gaussian Splatting or photogrammetry.

Run from the repository root:
  python3 tools/generate_kagoshima_chuo_gltf.py
Optional verification render:
  python3 tools/generate_kagoshima_chuo_gltf.py --render /tmp/kagoshima.png
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/models/kagoshima_chuo_hybrid.gltf"
FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
FONT_REG = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"


def srgb(c):
    return tuple((v / 255.0) ** 2.2 for v in c)


def hexcol(s):
    s = s.lstrip("#")
    if len(s) == 3:
        s = "".join(ch * 2 for ch in s)
    return tuple(int(s[i : i + 2], 16) for i in (0, 2, 4))


class Mesh:
    def __init__(self):
        self.pos = []
        self.nor = []
        self.col = []
        self.uv = []
        self.idx = []

    def tri(self, a, b, c, color=(255, 255, 255), uvs=None):
        a, b, c = [np.array(x, dtype=float) for x in (a, b, c)]
        n = np.cross(b - a, c - a)
        ln = np.linalg.norm(n)
        if ln < 1e-9:
            return
        n /= ln
        base = len(self.pos)
        if uvs is None:
            uvs = [(0, 0), (1, 0), (0, 1)]
        for p, uv in zip((a, b, c), uvs):
            self.pos.append(p.tolist())
            self.nor.append(n.tolist())
            self.col.append(srgb(color))
            self.uv.append(list(uv))
        self.idx.extend([base, base + 1, base + 2])

    def quad(self, a, b, c, d, color=(255, 255, 255), uv=(0, 0, 1, 1)):
        # a-b-c-d around the perimeter; image v=0 is the top in glTF.
        u0, v0, u1, v1 = uv
        self.tri(a, b, c, color, [(u0, v1), (u1, v1), (u1, v0)])
        self.tri(a, c, d, color, [(u0, v1), (u1, v0), (u0, v0)])

    @staticmethod
    def rot_y(p, deg, center=(0, 0, 0)):
        r = math.radians(deg)
        x, y, z = np.array(p, float) - np.array(center, float)
        return (
            center[0] + x * math.cos(r) + z * math.sin(r),
            center[1] + y,
            center[2] - x * math.sin(r) + z * math.cos(r),
        )

    def plane(self, center, w, h, color=(255, 255, 255), rot=0, uv=(0, 0, 1, 1)):
        cx, cy, cz = center
        pts = [
            (cx - w / 2, cy - h / 2, cz),
            (cx + w / 2, cy - h / 2, cz),
            (cx + w / 2, cy + h / 2, cz),
            (cx - w / 2, cy + h / 2, cz),
        ]
        if rot:
            pts = [self.rot_y(p, rot, center) for p in pts]
        self.quad(*pts, color=color, uv=uv)

    def ground(self, center, w, d, color=(255, 255, 255), uv=(0, 0, 1, 1), rot=0):
        cx, cy, cz = center
        pts = [
            (cx - w / 2, cy, cz + d / 2),
            (cx + w / 2, cy, cz + d / 2),
            (cx + w / 2, cy, cz - d / 2),
            (cx - w / 2, cy, cz - d / 2),
        ]
        if rot:
            pts = [self.rot_y(p, rot, center) for p in pts]
        self.quad(*pts, color=color, uv=uv)

    def box(self, center, size, color, rot=0, top_color=None):
        cx, cy, cz = center
        sx, sy, sz = [v / 2 for v in size]
        v = [
            (cx - sx, cy - sy, cz - sz),
            (cx + sx, cy - sy, cz - sz),
            (cx + sx, cy + sy, cz - sz),
            (cx - sx, cy + sy, cz - sz),
            (cx - sx, cy - sy, cz + sz),
            (cx + sx, cy - sy, cz + sz),
            (cx + sx, cy + sy, cz + sz),
            (cx - sx, cy + sy, cz + sz),
        ]
        if rot:
            v = [self.rot_y(p, rot, center) for p in v]
        faces = [
            (4, 5, 6, 7),  # front +z
            (1, 0, 3, 2),  # back
            (5, 1, 2, 6),  # right
            (0, 4, 7, 3),  # left
            (7, 6, 2, 3),  # top
            (0, 1, 5, 4),  # bottom
        ]
        for i, f in enumerate(faces):
            self.quad(*(v[j] for j in f), color=top_color if i == 4 and top_color else color)

    def cylinder(self, a, b, radius, color, sides=10, cap=True):
        a, b = np.array(a, float), np.array(b, float)
        axis = b - a
        axis /= np.linalg.norm(axis)
        helper = np.array([0, 1, 0], float)
        if abs(np.dot(axis, helper)) > 0.9:
            helper = np.array([1, 0, 0], float)
        u = np.cross(axis, helper)
        u /= np.linalg.norm(u)
        v = np.cross(axis, u)
        ring_a, ring_b = [], []
        for i in range(sides):
            t = 2 * math.pi * i / sides
            off = radius * (math.cos(t) * u + math.sin(t) * v)
            ring_a.append(a + off)
            ring_b.append(b + off)
        for i in range(sides):
            j = (i + 1) % sides
            self.quad(ring_a[i], ring_a[j], ring_b[j], ring_b[i], color=color)
        if cap:
            for i in range(1, sides - 1):
                self.tri(a, ring_a[i + 1], ring_a[i], color=color)
                self.tri(b, ring_b[i], ring_b[i + 1], color=color)

    def sphere(self, center, radii, color, lon=10, lat=7):
        cx, cy, cz = center
        rx, ry, rz = radii
        pts = []
        for j in range(lat + 1):
            phi = -math.pi / 2 + math.pi * j / lat
            row = []
            for i in range(lon):
                th = 2 * math.pi * i / lon
                row.append(
                    (
                        cx + rx * math.cos(phi) * math.cos(th),
                        cy + ry * math.sin(phi),
                        cz + rz * math.cos(phi) * math.sin(th),
                    )
                )
            pts.append(row)
        for j in range(lat):
            for i in range(lon):
                k = (i + 1) % lon
                self.quad(pts[j][i], pts[j][k], pts[j + 1][k], pts[j + 1][i], color=color)

    def cone(self, center, radius, height, color, sides=12):
        cx, cy, cz = center
        apex = (cx, cy + height / 2, cz)
        ring = [
            (
                cx + radius * math.cos(2 * math.pi * i / sides),
                cy - height / 2,
                cz + radius * math.sin(2 * math.pi * i / sides),
            )
            for i in range(sides)
        ]
        for i in range(sides):
            self.tri(ring[i], ring[(i + 1) % sides], apex, color=color)

    def disc(self, center, rx, rz, color, sides=18):
        cx, cy, cz = center
        pts = [
            (
                cx + rx * math.cos(2 * math.pi * i / sides),
                cy,
                cz + rz * math.sin(2 * math.pi * i / sides),
            )
            for i in range(sides)
        ]
        for i in range(1, sides - 1):
            self.tri(pts[0], pts[i + 1], pts[i], color=color)


class Scene:
    def __init__(self):
        self.meshes = {}

    def m(self, name):
        return self.meshes.setdefault(name, Mesh())


def load_b64(name):
    raw = base64.b64decode((ROOT / f"assets/images/{name}.jpg.b64").read_text())
    return Image.open(io.BytesIO(raw)).convert("RGB")


def jpeg(im, quality=72):
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=quality, optimize=True, progressive=True)
    return buf.getvalue()


def font(size, bold=True):
    return ImageFont.truetype(FONT if bold else FONT_REG, size)


def sign_texture(text, sub, bg, fg, size=(512, 128), accent=None):
    im = Image.new("RGB", size, bg)
    d = ImageDraw.Draw(im)
    if accent:
        d.rectangle([0, 0, 18, size[1]], fill=accent)
    f = font(54 if len(text) <= 8 else 42)
    box = d.textbbox((0, 0), text, font=f)
    d.text(((size[0] - box[2]) / 2, 8), text, font=f, fill=fg)
    if sub:
        f2 = font(25, False)
        box = d.textbbox((0, 0), sub, font=f2)
        d.text(((size[0] - box[2]) / 2, size[1] - 38), sub, font=f2, fill=fg)
    return im


def sakurajima_texture():
    w, h = 1024, 384
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / h
        d.line([(0, y), (w, y)], fill=(int(220 + 18 * t), int(236 + 10 * t), int(245 + 7 * t)))
    # Hazy volcanic cone, deliberately soft so it reads as distant backdrop.
    d.polygon([(90, 330), (330, 150), (455, 105), (575, 122), (790, 330)], fill=(128, 151, 168))
    d.polygon([(330, 150), (455, 105), (575, 122), (650, 205), (420, 230)], fill=(150, 168, 180))
    d.polygon([(455, 105), (575, 122), (535, 155), (480, 145)], fill=(112, 132, 148))
    for i in range(90):
        x = random.Random(i).randint(150, 760)
        y = random.Random(i + 99).randint(175, 325)
        d.line([(x, y), (x + 28, y + 10)], fill=(88, 112, 130), width=2)
    # Smoke plume.
    for i in range(28):
        x = 535 + i * 7 + math.sin(i) * 8
        y = 105 - i * 2.2
        r = 18 + i * 1.4
        d.ellipse([x - r, y - r * 0.45, x + r, y + r * 0.45], fill=(226, 235, 240))
    im = im.filter(ImageFilter.GaussianBlur(3.4))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 326, w, h], fill=(151, 178, 190))
    return im


def plaza_texture(photo):
    crop = photo.crop((430, 505, 800, 650)).resize((512, 256))
    crop = ImageEnhance.Color(crop).enhance(0.62)
    crop = ImageEnhance.Brightness(crop).enhance(0.88)
    d = ImageDraw.Draw(crop)
    for x in range(0, 513, 64):
        d.line([(x, 0), (x, 256)], fill=(126, 128, 132), width=3)
    for y in range(0, 257, 64):
        d.line([(0, y), (512, y)], fill=(126, 128, 132), width=3)
    return crop


def asphalt_texture():
    rng = random.Random(42)
    im = Image.new("RGB", (512, 256), (48, 52, 56))
    px = im.load()
    for y in range(256):
        for x in range(512):
            n = rng.randint(-9, 11)
            px[x, y] = (48 + n, 52 + n, 56 + n)
    return im.filter(ImageFilter.GaussianBlur(0.6))


def make_textures():
    station = load_b64("kagoshima_station")
    aeon = load_b64("kagoshima_aeon")
    amu = load_b64("kagoshima_amu")
    textures = {}
    # Real-photo crops: city/signs, AEON facade, AMU glass/storefront.
    textures["city"] = jpeg(station.crop((105, 120, 720, 405)).resize((768, 356)), 70)
    textures["aeon"] = jpeg(aeon.crop((120, 115, 620, 445)).resize((640, 424)), 72)
    # Stitch the unobstructed left/right glass and storefront portions of
    # Nam's AMU photo, excluding the Christmas tree and school bus.
    glass = Image.new("RGB", (768, 320))
    glass.paste(amu.crop((0, 0, 285, 250)).resize((384, 320)), (0, 0))
    glass.paste(amu.crop((515, 0, 800, 250)).resize((384, 320)), (384, 0))
    textures["amu_glass"] = jpeg(glass, 72)
    store = Image.new("RGB", (768, 256))
    store.paste(amu.crop((35, 330, 245, 545)).resize((384, 256)), (0, 0))
    store.paste(amu.crop((555, 330, 765, 545)).resize((384, 256)), (384, 0))
    textures["amu_store"] = jpeg(store, 68)
    textures["plaza"] = jpeg(plaza_texture(amu), 72)
    textures["asphalt"] = jpeg(asphalt_texture(), 76)
    textures["sakurajima"] = jpeg(sakurajima_texture(), 72)
    textures["station_sign"] = jpeg(
        sign_texture("鹿児島中央駅", "KAGOSHIMA-CHUO STATION", (245, 247, 248), (31, 55, 78), (768, 160), (220, 48, 48)), 82
    )
    textures["amu_sign"] = jpeg(sign_texture("AMU PLAZA", "アミュプラザ鹿児島", (39, 42, 54), (255, 255, 255), (512, 128), (235, 92, 42)), 82)
    textures["aeon_sign"] = jpeg(sign_texture("AEON", "", (190, 32, 105), (255, 255, 255), (384, 160)), 82)
    textures["east_sign"] = jpeg(
        sign_texture("鹿児島中央駅東口", "Kagoshima Chuo Sta. East Exit", (238, 244, 248), (35, 72, 105), (640, 144), (42, 112, 180)), 82
    )
    textures["bus_sign"] = jpeg(sign_texture("天文館・市役所前", "Tenmonkan", (20, 24, 28), (255, 205, 72), (512, 112)), 82)
    textures["road_sign"] = jpeg(sign_texture("鹿児島中央駅 →", "Kagoshima-Chuo Sta.", (32, 91, 156), (255, 255, 255), (512, 128)), 82)
    return textures


def building_windows(s, x0, x1, y0, y1, z, cols, rows, lit_ratio=0.10):
    m = s.m("color")
    rng = random.Random(int(x0 * 10 + z))
    for r in range(rows):
        for c in range(cols):
            x = x0 + (x1 - x0) * (c + 0.5) / cols
            y = y0 + (y1 - y0) * (r + 0.5) / rows
            lit = rng.random() < lit_ratio
            col = hexcol("#ffd98a") if lit else hexcol("#29475c" if rng.random() > 0.25 else "#6f96aa")
            m.plane((x, y, z), (x1 - x0) / cols * 0.48, (y1 - y0) / rows * 0.44, col)


def tree(s, x, z, scale=1.0, hue=0):
    m = s.m("color")
    shadow = s.m("shadow")
    shadow.disc((x + 2.2 * scale, 0.16, z + 1.2 * scale), 5.5 * scale, 3.6 * scale, (20, 30, 28))
    m.box((x, 1.0 * scale, z), (8 * scale, 2 * scale, 8 * scale), hexcol("#8d8578"), top_color=hexcol("#6d7a62"))
    m.cylinder((x, 1.5 * scale, z), (x + 0.4 * scale, 9 * scale, z), 0.55 * scale, hexcol("#5b4230"), 8)
    greens = ["#2f6b3c", "#3d7d45", "#548c4b", "#6b9a52"]
    blobs = [(0, 12, 0, 6.2), (-3.8, 10, 1, 4.6), (3.8, 10.4, -0.8, 4.8), (0.5, 15, 0.4, 4.7), (-1.5, 8.5, -2.5, 3.8)]
    for i, (dx, dy, dz, r) in enumerate(blobs):
        m.sphere(
            (x + dx * scale, dy * scale, z + dz * scale),
            (r * scale, r * 0.78 * scale, r * scale),
            hexcol(greens[(i + hue) % len(greens)]),
            9,
            6,
        )


def npc(s, x, z, coat, rot=0, bag=True):
    k = 1.38
    m = s.m("color")
    s.m("shadow").disc((x + 0.8, 0.18, z + 0.5), 1.7 * k, 1.1 * k, (25, 30, 32))
    # Legs, torso, arms, head/hair and a shopping bag: readable silhouettes.
    for dx in (-0.42, 0.42):
        p1 = Mesh.rot_y((x + dx * k, 0.2, z), rot, (x, 0, z))
        p2 = Mesh.rot_y((x + dx * 0.75 * k, 3.1 * k, z), rot, (x, 0, z))
        m.cylinder(p1, p2, 0.34 * k, hexcol("#2e3440"), 7)
    m.cylinder((x, 3.0 * k, z), (x, 6.4 * k, z), 1.05 * k, hexcol(coat), 10)
    m.sphere((x, 7.35 * k, z), (0.82 * k, 0.95 * k, 0.82 * k), hexcol("#e8b48f"), 10, 7)
    m.sphere((x, 7.75 * k, z - 0.12), (0.88 * k, 0.62 * k, 0.88 * k), hexcol("#2b211d"), 10, 6)
    for side in (-1, 1):
        a = Mesh.rot_y((x + side * 1.0 * k, 6.1 * k, z), rot, (x, 0, z))
        b = Mesh.rot_y((x + side * 1.55 * k, 3.9 * k, z + 0.25), rot, (x, 0, z))
        m.cylinder(a, b, 0.32 * k, hexcol(coat), 7)
    if bag:
        p = Mesh.rot_y((x + 2.0 * k, 2.7 * k, z + 0.3), rot, (x, 0, z))
        m.box(p, (1.5 * k, 2.2 * k, 0.65 * k), hexcol("#f2ead8"), rot=rot)


def bus(s, x, z, rot=0, body="#e9edf0", stripe="#c93b3b"):
    m = s.m("color")
    # Local +x is the long axis. Build unrotated then rotate boxes/planes.
    def P(px, py, pz):
        return Mesh.rot_y((x + px, py, z + pz), rot, (x, 0, z))

    s.m("shadow").ground(P(2, 0.17, 2), 48, 15, (20, 25, 28), rot=rot)
    m.box(P(0, 7.2, 0), (44, 11.5, 11), hexcol(body), rot=rot, top_color=hexcol("#f7f7f2"))
    for side in (-1, 1):
        m.box(P(0, 4.4, side * 5.62), (43, 2.1, 0.25), hexcol(stripe), rot=rot)
        m.box(P(0, 10.2, side * 5.62), (39, 4.4, 0.25), hexcol("#20384a"), rot=rot)
        for i in range(7):
            m.plane(
                P(-17 + i * 5.6, 10.25, side * 5.78),
                4.5,
                3.7,
                hexcol("#7fa8ba" if i % 2 else "#35566c"),
                rot=rot if side > 0 else rot + 180,
            )
    # Front cab, windshield, destination sign, lights and grille.
    m.box(P(22.4, 6.6, 0), (2.2, 10.5, 10.6), hexcol(body), rot=rot)
    m.plane(P(23.55, 9.8, 0), 8.8, 4.5, hexcol("#263f52"), rot=rot + 90)
    m.plane(P(23.58, 13.0, 0), 8.2, 1.7, hexcol("#151a1e"), rot=rot + 90)
    # Destination texture is placed on the visible long side for readability.
    s.m("bus_sign").plane(P(13, 13.15, 5.78), 15, 2.2, rot=rot)
    for dz in (-3.7, 3.7):
        m.sphere(P(23.7, 4.8, dz), (0.45, 0.75, 0.75), hexcol("#ffe7a3"), 8, 6)
    m.box(P(23.65, 3.2, 0), (0.25, 1.5, 5.8), hexcol("#39434c"), rot=rot)
    for px in (-15, 15):
        for pz in (-5.4, 5.4):
            a, b = P(px, 2.4, pz - 0.45), P(px, 2.4, pz + 0.45)
            m.cylinder(a, b, 2.45, hexcol("#17191c"), 14)
            m.cylinder(P(px, 2.4, pz + (0.52 if pz > 0 else -0.52)), P(px, 2.4, pz + (0.62 if pz > 0 else -0.62)), 1.05, hexcol("#b9c0c6"), 12)
    # Door seams and mirrors.
    for px in (17.5, 20.2):
        m.box(P(px, 6.8, 5.72), (0.18, 9.5, 0.18), hexcol("#59636c"), rot=rot)
    m.cylinder(P(22, 11, 5.8), P(24, 11.8, 7.0), 0.16, hexcol("#222"), 6)
    m.box(P(24.2, 11.8, 7.1), (0.35, 1.8, 1.0), hexcol("#222"), rot=rot)


def car(s, x, z, color, rot=0):
    m = s.m("color")

    def P(px, py, pz):
        return Mesh.rot_y((x + px, py, z + pz), rot, (x, 0, z))

    s.m("shadow").ground(P(1, 0.16, 1), 20, 9, (20, 25, 28), rot=rot)
    m.box(P(0, 3.0, 0), (17, 3.6, 7.2), hexcol(color), rot=rot, top_color=hexcol(color))
    m.box(P(-0.5, 5.8, 0), (9.5, 3.2, 6.5), hexcol("#263f52"), rot=rot, top_color=hexcol(color))
    for px in (-5.8, 5.8):
        for pz in (-3.65, 3.65):
            m.cylinder(P(px, 1.65, pz - 0.3), P(px, 1.65, pz + 0.3), 1.65, hexcol("#15171a"), 12)
    for dz in (-2.4, 2.4):
        m.sphere(P(8.65, 3.3, dz), (0.3, 0.55, 0.7), hexcol("#ffedb0"), 8, 6)


def streetlight(s, x, z, rot=0):
    m = s.m("color")
    m.cylinder((x, 0, z), (x, 17, z), 0.32, hexcol("#4b535b"), 8)
    end = Mesh.rot_y((x + 5, 17.4, z), rot, (x, 0, z))
    m.cylinder((x, 17, z), end, 0.24, hexcol("#4b535b"), 7)
    m.sphere(end, (1.15, 0.45, 0.65), hexcol("#fff0bd"), 9, 6)


def build_scene():
    s = Scene()
    c = s.m("color")
    shadow = s.m("shadow")

    # Distant Sakurajima + real city photo backdrop, softened by haze planes.
    s.m("sakurajima").plane((105, 76, -190), 560, 175)
    s.m("city").plane((-155, 38, -145), 235, 66)

    # Ground: tiled station plaza, asphalt road, sidewalks and planted strips.
    s.m("plaza").ground((0, 0, -8), 540, 170, uv=(0, 0, 24, 8))
    s.m("asphalt").ground((0, 0.04, 78), 540, 62, uv=(0, 0, 22, 3))
    c.ground((0, 0.08, 43), 390, 9, hexcol("#b9b2a4"))
    c.ground((0, 0.09, 112), 390, 10, hexcol("#aaa294"))
    c.ground((-168, 0.07, 5), 34, 150, hexcol("#71806a"))
    c.ground((172, 0.07, 5), 30, 150, hexcol("#71806a"))
    # Plaza expansion joints / tactile paving.
    for x in range(-170, 171, 20):
        c.ground((x, 0.12, 2), 0.45, 105, hexcol("#8f9296"))
    for z in range(-45, 46, 18):
        c.ground((0, 0.12, z), 350, 0.45, hexcol("#96999c"))
    c.ground((0, 0.14, 31), 330, 2.2, hexcol("#e6c84f"))
    for x in range(-160, 161, 8):
        c.disc((x, 0.17, 31), 0.55, 0.55, hexcol("#c9a92e"), 8)

    # Road markings: lane dashes, stop lines, zebra crossing and arrows.
    for x in range(-180, 181, 18):
        c.ground((x, 0.15, 78), 9, 0.75, hexcol("#f4f1df"))
    c.ground((0, 0.15, 55), 390, 0.65, hexcol("#f7f7f7"))
    c.ground((0, 0.15, 101), 390, 0.65, hexcol("#f7f7f7"))
    for i in range(9):
        c.ground((-58 + i * 7.2, 0.16, 78), 4.2, 48, hexcol("#f5f5ef"))
    for x, rot in [(-112, 0), (105, 180)]:
        c.ground((x, 0.16, 66), 18, 1.4, hexcol("#ffffff"), rot=rot)
        c.ground((x + (10 if rot == 0 else -10), 0.16, 66), 7, 5, hexcol("#ffffff"), rot=rot + 45)

    # Main station/AMU complex. Photo glass above, storefront below, deep canopy.
    shadow.ground((8, 0.13, -27), 235, 28, (25, 32, 36))
    c.box((-18, 31, -70), (205, 62, 48), hexcol("#9a7d68"), top_color=hexcol("#6f6259"))
    s.m("amu_glass").plane((-18, 43, -45.7), 202, 34)
    s.m("amu_store").plane((-18, 15.5, -45.55), 202, 21)
    # Mullions and horizontal rails over the photographic glass.
    for x in range(-116, 82, 12):
        c.box((x, 43, -45.25), (0.55, 34, 0.35), hexcol("#d8dde0"))
    for y in (28, 36, 44, 52, 59):
        c.box((-18, y, -45.2), (202, 0.55, 0.35), hexcol("#c9cfd2"))
    c.box((-18, 62.5, -69), (212, 3, 48), hexcol("#514943"), top_color=hexcol("#75685e"))
    # Entrance recess, doors, canopy and columns.
    c.box((-18, 10, -44.8), (76, 20, 2.5), hexcol("#17242e"))
    for x in range(-50, 16, 11):
        c.plane((x, 9.5, -43.35), 8.5, 17, hexcol("#6f9db2" if x % 22 else "#a9c8d2"))
        c.box((x + 5.2, 9.5, -43.2), (0.45, 17, 0.3), hexcol("#e2e6e8"))
    c.box((-18, 23.5, -36), (118, 2.2, 20), hexcol("#7c4b3a"), top_color=hexcol("#a06a52"))
    for x in range(-70, 36, 21):
        c.cylinder((x, 0, -28), (x, 22.5, -28), 0.75, hexcol("#d5d8da"), 10)
    s.m("station_sign").plane((-18, 66.5, -45.2), 92, 13)
    s.m("amu_sign").plane((58, 25.5, -45.15), 48, 10)
    # Clock and small JR-style red/green accents (generic, no logo copy).
    c.cylinder((-78, 55, -44.8), (-78, 55, -44.2), 4.2, hexcol("#f7f7f2"), 20)
    c.box((-78, 56.4, -44.05), (0.45, 2.8, 0.2), hexcol("#222"))
    c.box((-76.8, 55, -44.05), (2.4, 0.45, 0.2), hexcol("#222"))
    c.box((78, 55, -45), (18, 5, 0.5), hexcol("#d93a35"))
    c.box((78, 49.5, -45), (18, 2.2, 0.5), hexcol("#2e8b57"))

    # AMU side tower (right) with window grid and vertical sign.
    c.box((118, 42, -86), (54, 84, 48), hexcol("#b8a99b"), top_color=hexcol("#776c62"))
    building_windows(s, 95, 141, 16, 78, -61.7, 7, 9, 0.18)
    c.box((118, 86, -86), (60, 4, 54), hexcol("#5d554e"))
    s.m("amu_sign").plane((118, 80, -61.5), 42, 9)
    for y in range(16, 86, 14):
        c.box((82.8, y, -70), (0.6, 1.0, 42), hexcol("#8e8073"))

    # AEON building left/back using Nam's photo, plus magenta roof sign volume.
    c.box((-145, 42, -92), (82, 84, 48), hexcol("#b7a28d"), top_color=hexcol("#7d7166"))
    s.m("aeon").plane((-145, 38, -67.7), 80, 68)
    c.box((-145, 90, -88), (34, 15, 26), hexcol("#b51e69"), top_color=hexcol("#d12b7d"))
    s.m("aeon_sign").plane((-145, 90, -74.7), 31, 12)

    # Neighboring city blocks for depth, roofs, AC units and lit windows.
    blocks = [
        (-178, -35, 42, 58, "#c7beb2"),
        (166, -42, 44, 60, "#aeb8bc"),
        (184, -104, 54, 88, "#c2b7a8"),
        (-92, -118, 70, 82, "#b9c0c2"),
        (72, -122, 76, 92, "#c8beb0"),
    ]
    for x, z, w, h, col in blocks:
        c.box((x, h / 2, z), (w, h, 38), hexcol(col), top_color=hexcol("#6d6a66"))
        building_windows(s, x - w / 2 + 4, x + w / 2 - 4, 8, h - 6, z + 19.3, max(4, int(w / 10)), max(4, int(h / 13)), 0.16)
        for dx in (-w / 4, w / 5):
            c.box((x + dx, h + 2, z), (9, 4, 8), hexcol("#8b9296"))

    # Bus terminal canopy, signs, benches, vending machines and planters.
    for x in (-92, -58, 72, 104):
        c.box((x, 15, 24), (30, 1.4, 13), hexcol("#e8e5dc"), top_color=hexcol("#b9c4c8"))
        for dx in (-13, 13):
            c.cylinder((x + dx, 0, 19), (x + dx, 14.5, 19), 0.45, hexcol("#69737b"), 8)
        c.box((x, 4.2, 24), (22, 1.0, 3.2), hexcol("#8a684c"))
        c.box((x, 6.2, 22.6), (22, 3.2, 0.7), hexcol("#76573f"))
    s.m("east_sign").plane((-92, 19, -25.8), 44, 9)
    for x in (-110, -74):
        c.cylinder((x, 0, -26.5), (x, 14, -26.5), 0.45, hexcol("#555f67"), 8)
    for x, col in [(-82, "#d93a35"), (48, "#2477b8"), (84, "#f0f0e8")]:
        c.box((x, 6, -39), (7, 12, 4), hexcol(col), top_color=hexcol("#555"))
        c.plane((x - 1.2, 7.5, -36.85), 3.8, 7.5, hexcol("#bfe3ef"))
        for yy in (4.5, 7, 9.5):
            c.box((x + 2.2, yy, -36.8), (1.4, 1.2, 0.2), hexcol("#ffd166"))
    for x in range(-150, 161, 25):
        if abs(x) > 35:
            c.box((x, 1.5, 38), (15, 3, 5), hexcol("#9a9488"), top_color=hexcol("#5f7d55"))
            for dx in (-5, 0, 5):
                c.sphere((x + dx, 4.2, 38), (3.4, 2.2, 2.8), hexcol("#4d7d46"), 8, 5)

    # Amuran-style Ferris wheel behind AMU: ring, spokes, cabins and supports.
    wheel_c = (122, 112, -104)
    wheel_r = 30
    ring = [
        (wheel_c[0] + wheel_r * math.cos(2 * math.pi * i / 36), wheel_c[1] + wheel_r * math.sin(2 * math.pi * i / 36), wheel_c[2])
        for i in range(36)
    ]
    for a, b in zip(ring, ring[1:] + ring[:1]):
        c.cylinder(a, b, 0.55, hexcol("#e8edf0"), 6, cap=False)
    for i in range(12):
        a = ring[i * 3]
        c.cylinder(wheel_c, a, 0.28, hexcol("#cfd8dd"), 5, cap=False)
        c.box((a[0], a[1] - 2.2, a[2] + 1.2), (4.6, 4.2, 3.6), hexcol(["#d93a35", "#f2c14e", "#2477b8", "#2e8b57"][i % 4]))
    c.cylinder((104, 82, -104), wheel_c, 1.0, hexcol("#d5dde2"), 8)
    c.cylinder((140, 82, -104), wheel_c, 1.0, hexcol("#d5dde2"), 8)
    c.sphere(wheel_c, (3.2, 3.2, 3.2), hexcol("#d93a35"), 12, 8)

    # Tram tracks embedded in the foreground road.
    for dz in (-2.2, 2.2):
        c.ground((0, 0.18, 78 + dz), 540, 0.55, hexcol("#aeb8bd"))
    for x in range(-250, 251, 10):
        c.ground((x, 0.17, 78), 1.1, 6.4, hexcol("#3c4147"))

    # Vehicles: city bus foreground, orange bus and cars on the road.
    bus(s, -28, 67, rot=-4, body="#eef1f2", stripe="#c93b3b")
    bus(s, 112, 91, rot=178, body="#f39a2e", stripe="#315b7d")
    car(s, -128, 91, "#30363d", 180)
    car(s, 58, 91, "#d8dde0", 180)
    car(s, 150, 64, "#315b7d", 0)
    car(s, -158, 64, "#b83a35", 0)

    # Trees, lights, traffic signals, poles/wires and road signs.
    for i, (x, z, sc) in enumerate(
        [(-132, 28, 1.05), (-104, 8, 0.9), (-76, 30, 1.0), (82, 28, 1.0), (118, 8, 0.92), (148, 30, 1.08), (-154, -18, 1.15), (154, -16, 1.1)]
    ):
        tree(s, x, z, sc, i)
    for x, z, rot in [(-150, 48, 0), (-82, 48, 0), (82, 48, 180), (150, 48, 180), (-120, 106, 180), (120, 106, 0)]:
        streetlight(s, x, z, rot)
    # Traffic light gantry.
    for x in (-72, 28):
        c.cylinder((x, 0, 49), (x, 25, 49), 0.55, hexcol("#4d565e"), 8)
    c.cylinder((-72, 25, 49), (28, 25, 49), 0.45, hexcol("#4d565e"), 8)
    for x in (-48, -8):
        c.box((x, 21, 49), (7, 4.2, 2.2), hexcol("#20262c"))
        for i, col in enumerate(["#e5483f", "#f5c542", "#35b558"]):
            c.sphere((x - 2 + i * 2, 21, 50.25), (0.72, 0.72, 0.35), hexcol(col), 10, 7)
    s.m("road_sign").plane((48, 20, 49.5), 34, 8)
    # Power poles and sagging wires (segmented cylinders).
    poles = [(-170, 18), (-118, 18), (-64, 18), (96, 18), (150, 18)]
    for x, z in poles:
        c.cylinder((x, 0, z), (x, 34, z), 0.55, hexcol("#5b4a3a"), 8)
        c.box((x, 31, z), (13, 0.7, 0.7), hexcol("#5b4a3a"))
    for (x1, z1), (x2, z2) in zip(poles, poles[1:]):
        if x2 - x1 > 80:
            continue
        for dy in (0, -2.2):
            pts = []
            for i in range(9):
                t = i / 8
                pts.append((x1 + (x2 - x1) * t, 32.5 + dy - math.sin(math.pi * t) * 2.4, z1))
            for a, b in zip(pts, pts[1:]):
                c.cylinder(a, b, 0.09, hexcol("#20242a"), 5, cap=False)

    # NPC silhouettes crossing plaza / waiting for buses.
    people = [
        (-62, 12, "#315b7d", 18), (-48, 18, "#b83a35", -12), (-8, 8, "#2e7d6b", 8),
        (18, 16, "#e0a83c", -20), (44, 4, "#6b5b95", 15), (76, 18, "#38424e", -8),
        (-96, 30, "#7a4a32", 24), (104, 30, "#8c2f4f", -18), (-24, 36, "#2477b8", 5),
        (30, 36, "#f0f0e8", -6), (-132, 2, "#44546a", 12), (136, 2, "#2f6b3c", -14),
    ]
    for x, z, coat, rot in people:
        npc(s, x, z, coat, rot)

    # Bollards and bicycle silhouettes near station entrance.
    for x in range(-72, 41, 14):
        c.cylinder((x, 0, -20), (x, 4.2, -20), 0.55, hexcol("#39434c"), 9)
        c.cylinder((x, 3.5, -20), (x, 4.25, -20), 0.58, hexcol("#f2d16b"), 9)
    for x in (-112, -104, 126, 134):
        for dx in (-3, 3):
            c.cylinder((x + dx, 2.2, 14.7), (x + dx, 2.2, 15.3), 2.1, hexcol("#22262b"), 12)
        c.cylinder((x - 3, 2.2, 15), (x, 5.2, 15), 0.18, hexcol("#315b7d"), 6)
        c.cylinder((x + 3, 2.2, 15), (x, 5.2, 15), 0.18, hexcol("#315b7d"), 6)
        c.cylinder((x, 5.2, 15), (x + 3.4, 6.4, 15), 0.18, hexcol("#222"), 6)

    return s


def gltf_bytes(scene, textures):
    materials = []
    material_index = {}
    # Vertex-color material first, then one material per texture, then alpha.
    materials.append(
        {
            "name": "Detailed vertex-color geometry",
            "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.04, "roughnessFactor": 0.78},
            "doubleSided": True,
        }
    )
    material_index["color"] = 0
    images, tex = [], []
    for name, data in textures.items():
        images.append({"name": name, "mimeType": "image/jpeg", "uri": "data:image/jpeg;base64," + base64.b64encode(data).decode()})
        tex.append({"source": len(images) - 1, "sampler": 0})
        materials.append(
            {
                "name": f"Nam photo / generated texture: {name}",
                "pbrMetallicRoughness": {
                    "baseColorTexture": {"index": len(tex) - 1},
                    "metallicFactor": 0.0,
                    "roughnessFactor": 0.86,
                },
                "doubleSided": True,
            }
        )
        material_index[name] = len(materials) - 1
    materials.append(
        {
            "name": "Soft contact shadows",
            "pbrMetallicRoughness": {"baseColorFactor": [0.02, 0.03, 0.035, 0.34], "metallicFactor": 0, "roughnessFactor": 1},
            "alphaMode": "BLEND",
            "doubleSided": True,
        }
    )
    material_index["shadow"] = len(materials) - 1
    materials.append(
        {
            "name": "Atmospheric haze",
            "pbrMetallicRoughness": {"baseColorFactor": [0.82, 0.9, 0.94, 0.20], "metallicFactor": 0, "roughnessFactor": 1},
            "alphaMode": "BLEND",
            "doubleSided": True,
        }
    )
    material_index["haze"] = len(materials) - 1

    buffer = bytearray()
    views, accessors, meshes, nodes = [], [], [], []

    def add_array(arr, dtype, typ, normalized=False):
        nonlocal buffer
        while len(buffer) % 4:
            buffer.append(0)
        raw = np.array(arr, dtype=dtype).tobytes()
        offset = len(buffer)
        buffer.extend(raw)
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(raw)})
        acc = {
            "bufferView": len(views) - 1,
            "componentType": {np.float32: 5126, np.uint32: 5125, np.uint16: 5123, np.int16: 5122, np.int8: 5120, np.uint8: 5121}[dtype],
            "count": len(arr),
            "type": typ,
        }
        if normalized:
            acc["normalized"] = True
        if typ == "VEC3" and len(arr):
            a = np.array(arr, dtype=float)
            acc["min"] = a.min(axis=0).tolist()
            acc["max"] = a.max(axis=0).tolist()
        accessors.append(acc)
        return len(accessors) - 1

    order = ["color"] + list(textures.keys()) + ["shadow", "haze"]
    for name in order:
        mesh = scene.meshes.get(name)
        if not mesh or not mesh.idx:
            continue
        # Weld exact vertices (centimetre key), but store spec-compliant
        # float32 POSITION (metres) and NORMAL: glTF 2.0 only allows
        # integer POSITION/NORMAL with KHR_mesh_quantization declared,
        # and centimetre int16 overflowed past 327.67 m (Sakurajima
        # backdrop at x=385 m wrapped), which left model-viewer showing
        # only its sky-blue background on Nam's iMac. Vertex colors stay
        # uint8 normalized (allowed without an extension).
        welded = {}
        pos_q, nor_q, col_q, uv_q, idx_q = [], [], [], [], []
        for old_index in mesh.idx:
            pos = tuple(np.round(np.array(mesh.pos[old_index]) * 100).astype(int))
            nor = tuple(np.round(np.array(mesh.nor[old_index]) * 127).astype(int))
            col = tuple(np.round(np.array(mesh.col[old_index]) * 255).astype(int)) + (255,)
            uv = tuple(np.round(np.array(mesh.uv[old_index]), 5))
            key = (pos, nor, col, uv)
            if key not in welded:
                welded[key] = len(pos_q)
                pos_q.append(tuple(v / 100.0 for v in pos))
                nor_q.append(tuple(v / 127.0 for v in nor))
                col_q.append(col)
                uv_q.append(uv)
            idx_q.append(welded[key])
        attrs = {
            "POSITION": add_array(pos_q, np.float32, "VEC3"),
            "NORMAL": add_array(nor_q, np.float32, "VEC3"),
        }
        if name == "color":
            attrs["COLOR_0"] = add_array(col_q, np.uint8, "VEC4", normalized=True)
        if name in textures:
            attrs["TEXCOORD_0"] = add_array(uv_q, np.float32, "VEC2")
        idx_dtype = np.uint16 if len(pos_q) < 65535 else np.uint32
        idx = add_array(idx_q, idx_dtype, "SCALAR")
        meshes.append(
            {
                "name": name,
                "primitives": [{"attributes": attrs, "indices": idx, "material": material_index[name]}],
            }
        )
        nodes.append({"name": f"Kagoshima-Chuo {name}", "mesh": len(meshes) - 1})

    doc = {
        "asset": {
            "version": "2.0",
            "generator": "MINAMI photographic hybrid generator (Nam photos + low-poly geometry; not Gaussian Splatting)",
        },
        "scene": 0,
        "scenes": [{"name": "Kagoshima-Chuo Station / AMU Plaza hybrid pilot", "nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "textures": tex,
        "images": images,
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "buffers": [{"byteLength": len(buffer), "uri": "data:application/octet-stream;base64," + base64.b64encode(buffer).decode()}],
        "bufferViews": views,
        "accessors": accessors,
        "extras": {
            "photoCredit": "Kagoshima photographs by Nam",
            "technique": "Photographic hybrid diorama: real-photo textures plus low-poly geometry",
            "notGaussianSplatting": True,
        },
    }
    return json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode()


def render(scene, textures, path, size=(1280, 800)):
    """Small software renderer for acceptance screenshots (not shipped)."""
    W, H = size
    img = np.zeros((H, W, 3), dtype=np.float32)
    # Sky gradient.
    for y in range(H):
        t = y / H
        img[y, :, :] = (220 + 18 * t, 236 + 10 * t, 245 + 7 * t)
    zbuf = np.full((H, W), 1e9, dtype=np.float32)
    tex_imgs = {k: np.array(Image.open(io.BytesIO(v)).convert("RGB"), dtype=np.float32) for k, v in textures.items()}
    # Camera matching the widget's initial orbit approximately.
    target = np.array([0, 20, -18], float)
    az, pol, dist = math.radians(17), math.radians(70), 315
    eye = target + dist * np.array(
        [math.sin(pol) * math.sin(az), math.cos(pol), math.sin(pol) * math.cos(az)]
    )
    fwd = target - eye
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, [0, 1, 0])
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)
    focal = H * 1.05
    light = np.array([-0.45, 0.82, 0.55])
    light /= np.linalg.norm(light)

    tris = []
    for name, mesh in scene.meshes.items():
        pos = np.array(mesh.pos)
        nor = np.array(mesh.nor)
        col = np.array(mesh.col)
        uv = np.array(mesh.uv)
        idx = np.array(mesh.idx).reshape(-1, 3)
        rel = pos - eye
        cam = np.stack([rel @ right, rel @ up, rel @ fwd], axis=1)
        for tri in idx:
            if np.any(cam[tri, 2] < 5):
                continue
            tris.append((float(cam[tri, 2].mean()), name, tri, cam, nor, col, uv))
    # Alpha last.
    tris.sort(key=lambda x: (x[1] in ("shadow", "haze"), -x[0]))

    for _, name, tri, cam, nor, col, uv in tris:
        pts = cam[tri]
        sx = W / 2 + focal * pts[:, 0] / pts[:, 2]
        sy = H / 2 - focal * pts[:, 1] / pts[:, 2]
        minx, maxx = max(0, int(math.floor(sx.min()))), min(W - 1, int(math.ceil(sx.max())))
        miny, maxy = max(0, int(math.floor(sy.min()))), min(H - 1, int(math.ceil(sy.max())))
        if minx > maxx or miny > maxy or (maxx - minx) * (maxy - miny) > W * H:
            continue
        xs, ys = np.meshgrid(np.arange(minx, maxx + 1), np.arange(miny, maxy + 1))
        den = (sy[1] - sy[2]) * (sx[0] - sx[2]) + (sx[2] - sx[1]) * (sy[0] - sy[2])
        if abs(den) < 1e-6:
            continue
        w0 = ((sy[1] - sy[2]) * (xs - sx[2]) + (sx[2] - sx[1]) * (ys - sy[2])) / den
        w1 = ((sy[2] - sy[0]) * (xs - sx[2]) + (sx[0] - sx[2]) * (ys - sy[2])) / den
        w2 = 1 - w0 - w1
        inside = (w0 >= -0.001) & (w1 >= -0.001) & (w2 >= -0.001)
        if not inside.any():
            continue
        invz = w0 / pts[0, 2] + w1 / pts[1, 2] + w2 / pts[2, 2]
        depth = 1 / np.maximum(invz, 1e-9)
        sub_z = zbuf[miny : maxy + 1, minx : maxx + 1]
        visible = inside & (depth < sub_z + (2 if name in ("shadow", "haze") else 0))
        if not visible.any():
            continue
        # Perspective-correct interpolation weights.
        pw = np.stack([w0 / pts[0, 2], w1 / pts[1, 2], w2 / pts[2, 2]])
        pw /= np.maximum(pw.sum(axis=0), 1e-9)
        shade = 0.58 + 0.48 * max(0.0, float(np.dot(nor[tri[0]], light)))
        if name in tex_imgs:
            u = pw[0] * uv[tri[0], 0] + pw[1] * uv[tri[1], 0] + pw[2] * uv[tri[2], 0]
            v = pw[0] * uv[tri[0], 1] + pw[1] * uv[tri[1], 1] + pw[2] * uv[tri[2], 1]
            tex = tex_imgs[name]
            tx = np.clip((u % 1.0) * (tex.shape[1] - 1), 0, tex.shape[1] - 1).astype(int)
            ty = np.clip((v % 1.0) * (tex.shape[0] - 1), 0, tex.shape[0] - 1).astype(int)
            rgb = tex[ty, tx] * shade
        elif name == "shadow":
            rgb = np.zeros((*depth.shape, 3), dtype=np.float32) + np.array([18, 24, 28])
        elif name == "haze":
            rgb = np.zeros((*depth.shape, 3), dtype=np.float32) + np.array([224, 238, 244])
        else:
            linear = pw[0][..., None] * col[tri[0]] + pw[1][..., None] * col[tri[1]] + pw[2][..., None] * col[tri[2]]
            rgb = np.power(np.clip(linear, 0, 1), 1 / 2.2) * 255 * shade
        sub = img[miny : maxy + 1, minx : maxx + 1]
        if name == "shadow":
            alpha = 0.34
            sub[visible] = sub[visible] * (1 - alpha) + rgb[visible] * alpha
        elif name == "haze":
            alpha = 0.20
            sub[visible] = sub[visible] * (1 - alpha) + rgb[visible] * alpha
        else:
            sub[visible] = np.clip(rgb[visible], 0, 255)
            sub_z[visible] = depth[visible]
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--render", type=Path)
    args = ap.parse_args()
    textures = make_textures()
    scene = build_scene()
    data = gltf_bytes(scene, textures)
    OUT.write_bytes(data)
    verts = sum(len(m.pos) for m in scene.meshes.values())
    tris = sum(len(m.idx) // 3 for m in scene.meshes.values())
    print(f"wrote {OUT} {len(data)} bytes, {verts} vertices, {tris} triangles, {len(textures)} textures")
    if args.render:
        render(scene, textures, args.render)
        print(f"rendered {args.render}")


if __name__ == "__main__":
    main()
