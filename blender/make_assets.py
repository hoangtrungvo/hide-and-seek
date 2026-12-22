"""Dung toan bo mo hinh low-poly (kieu PS2) va xuat .glb cho Godot.
Chay: blender --background --python make_assets.py
Quy uoc: nhan vat quay mat ve +Y (Blender) = -Z (Godot).
"""
import os
import zlib
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "models")
os.makedirs(OUT, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, noise=0.10, stripe=0, tile=0, glow=0.0):
    """Vat lieu texture 32x32 pixel, loc nearest cho ra ve tho."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    n = 32
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    img = np.ones((n, n, 4), dtype=np.float32)
    base = np.array(rgb, dtype=np.float32) / 255.0
    img[:, :, :3] = base * (1.0 + (rng.random((n, n, 1)) - 0.5) * noise * 2)
    img[: n // 4, :, :3] *= 0.86  # vet ban phia duoi
    if stripe:
        img[:, ::stripe, :3] *= 0.72
    if tile:
        img[::tile, :, :3] *= 0.55
        img[:, ::tile, :3] *= 0.55
    np.clip(img, 0, 1, out=img)
    bim = bpy.data.images.new(name, n, n, alpha=True)
    bim.pixels = img.ravel()
    bim.pack()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bim
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.95
    bsdf.inputs["Specular IOR Level"].default_value = 0.1
    if glow:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = glow
    return mat


def cube_uv(bm, scale):
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        nx, ny, nz = (abs(v) for v in f.normal)
        for loop in f.loops:
            c = loop.vert.co
            if nx >= ny and nx >= nz:
                p = (c.y, c.z)
            elif ny >= nz:
                p = (c.x, c.z)
            else:
                p = (c.x, c.y)
            loop[uv].uv = (p[0] * scale, p[1] * scale)


class Part:
    """Gom nhieu khoi vao 1 object co goc tai khop (de Godot xoay)."""

    def __init__(self, name, pivot=(0, 0, 0), parent=None, uv=1.6):
        self.name, self.pivot, self.parent, self.uv = name, Vector(pivot), parent, uv
        self.bm = bmesh.new()
        self.mats = []

    def _add(self, verts, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        idx = self.mats.index(mat)
        for v in verts:
            for f in v.link_faces:
                f.material_index = idx

    def _matrix(self, c, rot):
        m = Matrix.Translation(Vector(c) - self.pivot)
        if rot:
            for axis, ang in zip("XYZ", rot):
                if ang:
                    m = m @ Matrix.Rotation(ang, 4, axis)
        return m

    def box(self, mat, c, size, rot=None, taper=1.0):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        for v in r["verts"]:
            k = taper if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
        bmesh.ops.transform(self.bm, matrix=self._matrix(c, rot), verts=r["verts"])
        self._add(r["verts"], mat)
        return self

    def cyl(self, mat, c, r1, depth, r2=None, seg=8, rot=None):
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=r1,
                                  radius2=r1 if r2 is None else r2, depth=depth)
        bmesh.ops.transform(self.bm, matrix=self._matrix(c, rot), verts=r["verts"])
        self._add(r["verts"], mat)
        return self

    def ball(self, mat, c, size, sub=2):
        r = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0)
        for v in r["verts"]:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        bmesh.ops.transform(self.bm, matrix=self._matrix(c, None), verts=r["verts"])
        self._add(r["verts"], mat)
        return self

    def build(self):
        self.bm.normal_update()
        cube_uv(self.bm, self.uv)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(ob)
        if self.parent:
            ob.parent = self.parent.ob
            ob.location = self.pivot - self.parent.pivot
        else:
            ob.location = self.pivot
        self.ob = ob
        return self


def export(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                              export_yup=True, export_animations=False)


# ---------------------------------------------------------------- nhan vat
def humanoid(name, skin, cloth, pants, head_fn, height=1.0, width=1.0, arm_len=0.66,
             extra_fn=None):
    reset()
    S = material(name + "_skin", skin, 0.12)
    C = material(name + "_cloth", cloth, 0.10, stripe=7)
    P = material(name + "_pants", pants, 0.10)
    K = material("shoe", (28, 24, 24), 0.15)
    hip, sh = 0.86 * height, 1.45 * height

    torso = Part("Torso", (0, 0, hip))
    torso.box(C, (0, 0, (hip + sh) / 2), (0.40 * width, 0.24 * width, sh - hip), taper=1.18)
    torso.box(P, (0, 0, hip), (0.40 * width, 0.25 * width, 0.14))
    torso.build()

    for side, sx in (("L", -1), ("R", 1)):
        x = sx * 0.11 * width
        leg = Part("Leg" + side, (x, 0, hip))
        leg.box(P, (x, 0, hip * 0.5 + 0.03), (0.15 * width, 0.17 * width, hip - 0.06), taper=1.2)
        leg.box(K, (x, 0.05, 0.05), (0.15, 0.28, 0.10))
        leg.build()

        ax = sx * (0.29 * width + 0.02)
        arm = Part("Arm" + side, (ax, 0, sh - 0.05), torso)
        arm.box(C, (ax, 0, sh - 0.05 - arm_len * 0.45), (0.11, 0.13, arm_len * 0.9), taper=1.2)
        arm.box(S, (ax, 0, sh - 0.05 - arm_len * 0.98), (0.10, 0.09, 0.14))
        arm.build()

    head = Part("Head", (0, 0, sh), torso, uv=2.4)
    head_fn(head, sh, S, C)
    head.build()
    if extra_fn:
        extra_fn(torso, S, C)
    export(name)


def eyes(h, mat, z, y, dx=0.06, r=0.028):
    for sx in (-1, 1):
        h.box(mat, (sx * dx, y, z), (r * 2, 0.02, r * 1.4))


def dark():
    return material("black", (10, 8, 10), 0.05)


def white():
    return material("white", (228, 222, 204), 0.08)


def yellow_glow():
    return material("eye_glow", (255, 214, 90), 0.05, glow=2.5)


def red_glow():
    return material("eye_red", (255, 40, 30), 0.05, glow=2.5)


def head_human(h, z, S, C):
    hair = material("hair", (34, 22, 18), 0.3, stripe=3)
    h.cyl(S, (0, 0, z + 0.05), 0.06, 0.10)
    h.box(S, (0, 0, z + 0.22), (0.22, 0.23, 0.27), taper=0.95)
    h.box(hair, (0, -0.02, z + 0.36), (0.25, 0.27, 0.09))
    h.box(hair, (0, -0.12, z + 0.26), (0.24, 0.05, 0.22))
    eyes(h, dark(), z + 0.24, 0.118)
    h.box(S, (0, 0.125, z + 0.19), (0.035, 0.04, 0.06))
    h.box(dark(), (0, 0.117, z + 0.13), (0.08, 0.012, 0.018))


def head_longneck(h, z, S, C):
    for i in range(5):
        h.cyl(S, (0, 0.015 * i, z + 0.08 + i * 0.13), 0.065 - i * 0.004, 0.15, seg=6)
    top = z + 0.80
    h.ball(S, (0, 0.08, top), (0.14, 0.17, 0.16))
    eyes(h, yellow_glow(), top + 0.02, 0.245, dx=0.055, r=0.022)
    h.box(dark(), (0, 0.235, top - 0.07), (0.11, 0.02, 0.016))
    h.ball(dark(), (0, 0.03, top + 0.13), (0.11, 0.12, 0.08), 1)


def head_cyclops(h, z, S, C):
    h.ball(S, (0, 0, z + 0.22), (0.26, 0.23, 0.25))
    h.ball(white(), (0, 0.18, z + 0.27), (0.12, 0.08, 0.12))
    h.ball(red_glow(), (0, 0.255, z + 0.27), (0.045, 0.02, 0.05), 1)
    h.box(dark(), (0, 0.215, z + 0.10), (0.20, 0.02, 0.035))
    for i in range(5):
        h.box(white(), (-0.08 + i * 0.04, 0.228, z + 0.11), (0.018, 0.012, 0.035))


def head_horned(h, z, S, C):
    h.box(S, (0, 0.01, z + 0.18), (0.27, 0.27, 0.30), taper=0.85)
    bone = material("bone", (214, 196, 156), 0.18, stripe=5)
    for sx in (-1, 1):
        h.cyl(bone, (sx * 0.17, 0, z + 0.36), 0.06, 0.24, r2=0.035, seg=6, rot=(0, sx * 0.9, 0))
        h.cyl(bone, (sx * 0.28, 0, z + 0.51), 0.035, 0.22, r2=0.0, seg=6, rot=(0, sx * 0.15, 0))
    eyes(h, yellow_glow(), z + 0.22, 0.14, dx=0.065)
    h.box(S, (0, 0.17, z + 0.10), (0.15, 0.10, 0.10))
    h.box(dark(), (0, 0.225, z + 0.12), (0.08, 0.012, 0.025))


def head_blank(h, z, S, C):
    h.cyl(S, (0, 0, z + 0.06), 0.07, 0.12, seg=6)
    h.ball(S, (0, 0, z + 0.30), (0.15, 0.16, 0.23))


def head_grin(h, z, S, C):
    h.ball(S, (0, 0, z + 0.20), (0.22, 0.19, 0.20))
    h.box(dark(), (0, 0.165, z + 0.14), (0.31, 0.05, 0.11))
    for i in range(7):
        x = -0.13 + i * 0.0433
        h.cyl(white(), (x, 0.195, z + 0.175), 0.018, 0.05, r2=0.0, seg=4, rot=(np.pi, 0, 0))
        h.cyl(white(), (x, 0.195, z + 0.105), 0.018, 0.05, r2=0.0, seg=4)
    eyes(h, white(), z + 0.28, 0.165, dx=0.09, r=0.016)


def head_deer(h, z, S, C):
    bone = material("bone", (214, 196, 156), 0.18, stripe=5)
    h.cyl(S, (0, 0, z + 0.08), 0.06, 0.16, seg=6)
    h.box(bone, (0, 0.02, z + 0.28), (0.24, 0.22, 0.22))
    h.box(bone, (0, 0.19, z + 0.22), (0.13, 0.18, 0.12))
    for sx in (-1, 1):
        h.box(dark(), (sx * 0.065, 0.132, z + 0.30), (0.065, 0.02, 0.07))
        h.box(red_glow(), (sx * 0.065, 0.145, z + 0.30), (0.018, 0.01, 0.018))
        h.cyl(bone, (sx * 0.14, -0.02, z + 0.50), 0.025, 0.30, r2=0.018, seg=5, rot=(0, sx * 0.6, 0))
        h.cyl(bone, (sx * 0.26, -0.02, z + 0.70), 0.018, 0.22, r2=0.0, seg=5, rot=(0, sx * 1.1, 0))
        h.cyl(bone, (sx * 0.17, -0.02, z + 0.70), 0.016, 0.22, r2=0.0, seg=5)


def head_lampguard(h, z, S, C):
    cap = material("cap", (30, 38, 66), 0.12)
    h.box(S, (0, 0, z + 0.20), (0.28, 0.25, 0.32), taper=0.9)
    h.cyl(cap, (0, 0, z + 0.40), 0.19, 0.09, seg=10)
    h.box(cap, (0, 0.17, z + 0.37), (0.24, 0.14, 0.025))
    h.box(material("brass", (196, 158, 62), 0.2), (0, 0.19, z + 0.42), (0.05, 0.02, 0.05))
    eyes(h, red_glow(), z + 0.25, 0.128, dx=0.07)
    h.box(dark(), (0, 0.125, z + 0.11), (0.18, 0.015, 0.03))


def head_counter(h, z, S, C):
    cap = material("cap2", (70, 24, 28), 0.12)
    h.cyl(S, (0, 0, z + 0.10), 0.055, 0.22, seg=6)
    h.ball(S, (0, 0, z + 0.40), (0.19, 0.16, 0.24))
    for x, dz, r in ((-0.08, 0.46, 0.035), (0.07, 0.48, 0.028), (0.0, 0.39, 0.045),
                     (-0.09, 0.34, 0.024), (0.10, 0.36, 0.032)):
        h.ball(white(), (x, 0.145, z + dz), (r, 0.025, r), 1)
        h.ball(dark(), (x, 0.172, z + dz), (r * 0.4, 0.008, r * 0.4), 1)
    h.box(dark(), (0, 0.14, z + 0.24), (0.07, 0.02, 0.07))
    h.cyl(cap, (0, 0, z + 0.66), 0.14, 0.12, seg=10)
    h.cyl(cap, (0, 0, z + 0.60), 0.21, 0.025, seg=10)


def tail(torso, S, C):
    hip = torso.pivot.z
    t = Part("Tail", (0, -0.12, hip), torso)
    for i in range(5):
        t.box(S, (0, -0.18 - i * 0.12, hip - 0.08 - i * 0.09), (0.09 - i * 0.012,) * 2 + (0.16,),
              rot=(-0.9, 0, 0))
    t.build()


def flashlight_prop(torso, S, C):
    metal = material("metal", (90, 92, 98), 0.15, stripe=4)
    sh = torso.pivot.z / 0.86 * 1.45
    z = sh - 0.05 - 0.68 * 0.98
    x = 0.29 * 1.15 + 0.02
    lamp = Part("Lamp", (x, 0.1, z), torso)
    lamp.cyl(metal, (x, 0.14, z), 0.04, 0.22, rot=(np.pi / 2, 0, 0))
    lamp.cyl(metal, (x, 0.28, z), 0.045, 0.08, r2=0.075, rot=(-np.pi / 2, 0, 0))
    lamp.cyl(material("lens", (255, 244, 200), 0.02, glow=4.0), (x, 0.325, z), 0.065, 0.012,
             rot=(np.pi / 2, 0, 0))
    lamp.build()


def characters():
    humanoid("human", (214, 164, 128), (70, 104, 116), (48, 50, 66), head_human)
    humanoid("longneck", (168, 176, 164), (92, 78, 62), (40, 36, 36), head_longneck, width=0.9,
             arm_len=0.78)
    humanoid("cyclops", (112, 150, 92), (126, 96, 52), (62, 52, 44), head_cyclops, height=0.92,
             width=1.4)
    humanoid("horned", (164, 74, 62), (44, 42, 54), (30, 28, 34), head_horned, height=1.12,
             width=1.2, extra_fn=tail)
    humanoid("blank", (196, 190, 186), (54, 62, 58), (36, 40, 40), head_blank, height=1.04,
             width=0.88, arm_len=0.82)
    humanoid("grin", (132, 104, 150), (112, 44, 48), (40, 30, 40), head_grin, height=0.84,
             width=1.15, arm_len=0.6, extra_fn=tail)
    humanoid("deer", (86, 72, 66), (38, 54, 72), (28, 30, 40), head_deer, height=1.06,
             arm_len=0.76)
    humanoid("guard_lamp", (122, 132, 150), (32, 42, 76), (24, 28, 46), head_lampguard,
             height=1.18, width=1.15, arm_len=0.68, extra_fn=flashlight_prop)
    humanoid("guard_count", (206, 186, 170), (78, 26, 30), (32, 20, 22), head_counter,
             height=1.34, width=0.85, arm_len=1.0)


def hands():
    """Tay nguoi choi (goc nhin thu nhat): tay ao choang + ban tay deo gang quai."""
    reset()
    sleeve = material("cloak", (58, 50, 44), 0.15, stripe=5)
    glove = material("glove", (110, 138, 92), 0.2)
    skin = material("p_skin", (214, 164, 128), 0.1)
    for side, sx in (("L", -1), ("R", 1)):
        a = Part("Hand" + side, (sx * 0.3, 0, 0))
        a.box(sleeve, (sx * 0.3, 0.02, 0), (0.13, 0.42, 0.12), rot=(0, 0, sx * 0.14))
        a.box(skin, (sx * 0.272, 0.245, 0), (0.085, 0.05, 0.065), rot=(0, 0, sx * 0.14))
        a.box(glove, (sx * 0.255, 0.32, 0), (0.11, 0.12, 0.07), rot=(0, 0, sx * 0.14))
        for i in range(3):
            x = sx * 0.255 + (i - 1) * 0.037
            a.box(glove, (x, 0.41, -0.005), (0.028, 0.09, 0.03))
            a.cyl(dark(), (x, 0.475, -0.005), 0.012, 0.05, r2=0.0, seg=4, rot=(-np.pi / 2, 0, 0))
        a.build()
    export("hands")


# ---------------------------------------------------------------- nha ga
def train():
    reset()
    body = material("train_body", (112, 132, 118), 0.14, stripe=9)
    trim = material("train_trim", (150, 62, 48), 0.12)
    roof = material("train_roof", (70, 74, 78), 0.2)
    win = material("train_win", (255, 206, 120), 0.3, glow=0.9)
    black = dark()
    p = Part("Train", uv=0.8)
    L = 14.0
    p.box(body, (0, 0, 1.75), (2.6, L, 2.3))
    p.box(roof, (0, 0, 3.05), (2.3, L - 0.3, 0.3), taper=0.8)
    p.box(trim, (0, 0, 1.15), (2.66, L + 0.02, 0.25))
    p.box(black, (0, 0, 0.45), (2.2, L - 1.0, 0.35))
    for y in (-5.0, -3.6, 3.6, 5.0):
        p.cyl(black, (0, y, 0.30), 0.34, 2.3, seg=10, rot=(0, np.pi / 2, 0))
    for sx in (-1, 1):
        for y in (-5.6, -3.2, -1.8, 1.8, 3.2, 5.6):
            p.box(black, (sx * 1.31, y, 2.15), (0.03, 1.16, 0.92))
            p.box(win, (sx * 1.33, y, 2.15), (0.03, 1.0, 0.76))
        for y in (-4.4, 0.0, 4.4):
            p.box(roof, (sx * 1.31, y, 1.62), (0.05, 1.05, 1.95))
            for dy in (-0.25, 0.25):
                p.box(win, (sx * 1.345, y + dy, 2.15), (0.02, 0.3, 0.7))
    p.build()
    export("train")


def fresh():
    """Canh moi + 2 vat lieu dung chung cho do vat."""
    reset()
    return (material("wood", (122, 80, 46), 0.2, stripe=6),
            material("metal_dark", (52, 56, 62), 0.2))


def props():
    wood, metal = fresh()
    b = Part("Bench")
    for i in range(3):
        b.box(wood, (0, -0.16 + i * 0.16, 0.46), (1.8, 0.13, 0.05))
        b.box(wood, (0, -0.27, 0.68 + i * 0.15), (1.8, 0.05, 0.11))
    for x in (-0.75, 0.75):
        b.box(metal, (x, 0, 0.22), (0.08, 0.42, 0.44))
        b.box(metal, (x, -0.29, 0.62), (0.08, 0.05, 0.75))
    b.build()
    export("bench")

    wood, metal = fresh()
    p = Part("Pillar", uv=1.2)
    tile = material("pillar_tile", (176, 170, 148), 0.12, tile=8)
    p.box(tile, (0, 0, 1.9), (0.5, 0.5, 3.8))
    p.box(metal, (0, 0, 0.12), (0.64, 0.64, 0.24))
    p.box(metal, (0, 0, 3.68), (0.72, 0.72, 0.24))
    p.box(material("poster", (172, 60, 50), 0.35), (0, 0.26, 1.75), (0.38, 0.02, 0.55))
    p.build()
    export("pillar")

    wood, metal = fresh()
    v = Part("Vending")
    v.box(material("vend", (170, 40, 44), 0.12), (0, 0, 0.95), (1.0, 0.7, 1.9))
    v.box(material("vend_glass", (170, 224, 230), 0.2, glow=1.2), (-0.1, 0.36, 1.2), (0.62, 0.02, 1.05))
    cans = [material("can%d" % i, c, 0.1) for i, c in
            enumerate(((230, 80, 50), (70, 140, 90), (240, 200, 60)))]
    for row in range(4):
        for col in range(4):
            v.cyl(cans[(row + col) % 3], (-0.33 + col * 0.15, 0.38, 0.82 + row * 0.25), 0.045, 0.14)
    v.box(metal, (-0.1, 0.36, 0.38), (0.62, 0.03, 0.22))
    v.box(metal, (0.37, 0.36, 1.15), (0.14, 0.03, 0.5))
    v.build()
    export("vending")

    wood, metal = fresh()
    c = Part("Clock", uv=2.0)
    c.cyl(metal, (0, 0, 0), 0.45, 0.22, seg=14, rot=(np.pi / 2, 0, 0))
    for sy in (-1, 1):
        c.cyl(material("clock_face", (230, 224, 196), 0.06, glow=0.7), (0, sy * 0.115, 0), 0.38,
              0.02, seg=14, rot=(np.pi / 2, 0, 0))
        c.box(dark(), (0, sy * 0.135, 0.12), (0.035, 0.01, 0.26))
        c.box(dark(), (0.09, sy * 0.135, 0), (0.20, 0.01, 0.04))
    c.box(metal, (0, 0, 0.72), (0.08, 0.08, 0.6))
    c.build()
    export("clock")

    wood, metal = fresh()
    g = Part("Gate")
    frame = material("gate", (86, 92, 96), 0.2, stripe=5)
    for x in (-3.9, -2.6, -1.3, 0.0, 1.3, 2.6, 3.9):
        g.box(frame, (x, 0, 0.55), (0.22, 1.2, 1.1))
        g.box(material("gate_lamp", (90, 255, 140), 0.05, glow=2.0), (x, 0.61, 0.95), (0.1, 0.02, 0.1))
    g.box(frame, (0, 0, 2.95), (8.2, 0.35, 0.45))
    g.build()
    export("gate")


characters()
hands()
train()
props()
print("XONG")
