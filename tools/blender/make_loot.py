"""Voxel-style dog loot (DogTreat, ChewToy, Sneaker, GoldenBone), same pipeline as make_creatures.py.
Run: blender --background --factory-startup --python tools/blender/make_loot.py -- <projectDir>
Outputs art/blender/<id>.blend, art/glb/loot.glb (all four) and art/glb/loot.json. Items sit on y = 0, centred on x = z = 0.

Based on: Voxel-style dog + creatures for Paranormal Pets, built in Blender from code (Blender 5.x).

Run:  blender --background --factory-startup --python tools/blender/make_creatures.py -- <projectDir>
Writes, under <projectDir>/art:
  blender/<name>.blend      one file per model, open it in Blender to look or tweak
  glb/<name>.glb            the same model for Studio's 3D Importer
  glb/all_models.glb        every model in one file (one import in Studio)
  glb/all_models.json       each mesh's box in Roblox studs (center, size) and triangle count

Style: dense voxels (lots of small cubes), 3 tones per color (lighter belly, darker back) plus a little speckle,
big shiny eyes, chunky shapes. Only faces that touch air are emitted, so the meshes stay small.
Every layout number is a ROBLOX coordinate (x right, y up, front = -Z, 1 unit = 1 stud).
Dog parts sit where the Dog rig's parts sit (README "Dog rig contract"). Creatures sit on the ground (y = 0) centered
on x = z = 0, matching the placeholder Root box of their weight class.
Meshes named <Model>_Glow_<hex> are meant to be Neon in Studio (one color each).
"""
import json
import math
import os
import random
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROJECT = os.path.abspath(argv[0] if argv else ".")
ART = os.path.join(PROJECT, "art")

COLORS = {
    "GOLD": (232, 170, 70), "BROWN": (160, 98, 48), "CREAM": (252, 236, 200), "INK": (24, 20, 30),
    "WHITE": (255, 255, 255), "PINK": (255, 140, 165), "RED": (225, 50, 60), "TAG": (255, 214, 60),
    "SHEET": (240, 240, 252), "TAN": (205, 150, 95), "LAV": (190, 160, 240), "LILAC": (225, 205, 255),
    "PLUM": (110, 60, 160), "FLUFF": (250, 245, 230), "ORANGE": (245, 135, 30), "DKORANGE": (200, 90, 20),
    "GREEN": (70, 150, 60), "DKGREEN": (40, 95, 40), "STEM": (110, 80, 40), "BLACK": (40, 36, 56),
    "MAGENTA": (255, 60, 200), "CYAN": (40, 240, 230),
    "BISCUIT": (214, 162, 96), "ICING": (255, 240, 220), "ROPE": (220, 60, 60), "YELLOW": (255, 210, 70),
    "SHOE": (238, 238, 244), "SOLE": (150, 100, 60), "LACE": (70, 110, 200), "TONGUE": (225, 70, 70), "BITE": (60, 50, 50),
    "GOLDB": (255, 196, 50), "SHINE": (255, 248, 210),
}


def tones(rgb):
    light = tuple(min(255, int(c * 1.12 + 18)) for c in rgb)
    dark = tuple(int(c * 0.72) for c in rgb)
    return [light, rgb, dark]


# ---------------------------------------------------------------- primitives
# (kind, part, center, size, color, shade). kind: box | rbox (rounded, radius in size[3]) | ell (ellipsoid, size = radii)
# shade: "auto" (belly light, back dark), "flat", or "ridge" (pumpkin stripes).

def box(part, c, s, color, shade="auto"):
    return ("box", part, c, s, color, shade)


def rbox(part, c, s, r, color, shade="auto"):
    return ("rbox", part, c, (s[0], s[1], s[2], r), color, shade)


def ell(part, c, r, color, shade="auto"):
    return ("ell", part, c, r, color, shade)


def inside(kind, c, s, p):
    dx, dy, dz = p[0] - c[0], p[1] - c[1], p[2] - c[2]
    if kind == "box":
        return abs(dx) <= s[0] / 2 and abs(dy) <= s[1] / 2 and abs(dz) <= s[2] / 2
    if kind == "ell":
        return (dx / s[0]) ** 2 + (dy / s[1]) ** 2 + (dz / s[2]) ** 2 <= 1.0
    r = s[3]
    qx = max(abs(dx) - (s[0] / 2 - r), 0)
    qy = max(abs(dy) - (s[1] / 2 - r), 0)
    qz = max(abs(dz) - (s[2] / 2 - r), 0)
    return abs(dx) <= s[0] / 2 and abs(dy) <= s[1] / 2 and abs(dz) <= s[2] / 2 and qx * qx + qy * qy + qz * qz <= r * r


def extent(kind, c, s):
    h = (s[0], s[1], s[2]) if kind == "ell" else (s[0] / 2, s[1] / 2, s[2] / 2)
    return [c[i] - h[i] for i in range(3)], [c[i] + h[i] for i in range(3)]


def voxelize(prims, v, seed):
    rng = random.Random(seed)
    grid = {}  # (i, j, k) -> (part, rgb); later primitives win
    for kind, part, c, s, color, shade in prims:
        lo, hi = extent(kind, c, s)
        rng_i = [range(math.floor(lo[a] / v), math.ceil(hi[a] / v)) for a in range(3)]
        tset = tones(COLORS[color])
        for i in rng_i[0]:
            for j in rng_i[1]:
                for k in rng_i[2]:
                    p = ((i + 0.5) * v, (j + 0.5) * v, (k + 0.5) * v)
                    if not inside(kind, c, s, p):
                        continue
                    if shade == "flat":
                        t = 1
                    else:
                        f = (p[1] - lo[1]) / max(hi[1] - lo[1], 1e-6)
                        t = 0 if f < 0.3 else (2 if f > 0.78 else 1)
                        if shade == "ridge":
                            ang = math.atan2(p[0] - c[0], p[2] - c[2])
                            if (ang / (2 * math.pi) * 10) % 1 < 0.2:
                                t = 2
                        if rng.random() < 0.12:
                            t = max(0, min(2, t + rng.choice((-1, 1))))
                    grid[(i, j, k)] = (part, tset[t])
    return grid


# ---------------------------------------------------------------- models
def dog_treat():
    P = [rbox("Body", (0, 0.13, 0), (0.6, 0.24, 0.26), 0.06, "BISCUIT")]
    for sx in (-1, 1):
        for sz in (-1, 1):
            P.append(ell("Body", (sx * 0.3, 0.13, sz * 0.11), (0.14, 0.13, 0.14), "BISCUIT"))
    P += [box("Body", (0, 0.26, 0), (0.36, 0.03, 0.1), "ICING", "flat")]
    for x, z in ((-0.15, 0.06), (0.05, -0.07), (0.18, 0.05)):
        P.append(box("Body", (x, 0.255, z), (0.04, 0.02, 0.04), "BROWN", "flat"))
    return P, 0.03


def chew_toy():
    P = [rbox("Body", (0, 0.17, 0), (0.62, 0.24, 0.24), 0.08, "ROPE")]
    for i, x in enumerate((-0.24, -0.08, 0.08, 0.24)):
        P.append(box("Body", (x, 0.17, 0), (0.05, 0.25, 0.25), "WHITE" if i % 2 else "ROPE", "flat"))
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.4, 0.17, 0), (0.15, 0.16, 0.16), "YELLOW"),
              box("Body", (sx * 0.5, 0.09, 0.07), (0.08, 0.12, 0.06), "YELLOW"),
              box("Body", (sx * 0.52, 0.12, -0.06), (0.06, 0.1, 0.06), "YELLOW")]
    P += [rbox("Body", (0, 0.31, 0), (0.18, 0.08, 0.18), 0.04, "ICING", "flat")]
    return P, 0.03


def sneaker():
    P = [rbox("Body", (0, 0.08, 0), (0.62, 0.16, 1.08), 0.06, "SOLE"),
         rbox("Body", (0, 0.32, 0.05), (0.56, 0.36, 0.9), 0.12, "SHOE"),
         ell("Body", (0, 0.24, -0.36), (0.28, 0.17, 0.2), "SHOE"),
         rbox("Body", (0, 0.55, 0.3), (0.56, 0.3, 0.4), 0.1, "SHOE"),
         box("Body", (0, 0.66, 0.3), (0.36, 0.06, 0.26), "BITE", "flat"),
         rbox("Body", (0, 0.66, 0.08), (0.28, 0.24, 0.1), 0.04, "TONGUE", "flat")]
    for z in (-0.22, -0.1, 0.02):
        P.append(box("Body", (0, 0.5, z), (0.38, 0.04, 0.05), "LACE", "flat"))
    P += [box("Body", (0.18, 0.44, -0.4), (0.05, 0.12, 0.05), "LACE", "flat"),
          box("Body", (0.22, 0.4, -0.46), (0.05, 0.05, 0.08), "LACE", "flat")]
    # chew marks: dark bite holes and a torn edge
    for c, s in (((-0.29, 0.35, -0.15), (0.04, 0.12, 0.12)), ((-0.29, 0.28, 0.12), (0.04, 0.08, 0.08)),
                 ((0.29, 0.4, 0.25), (0.04, 0.1, 0.1)), ((0.0, 0.42, -0.42), (0.1, 0.06, 0.04))):
        P.append(box("Body", c, s, "BITE", "flat"))
    return P, 0.04


def golden_bone():
    P = [rbox("Body", (0, 0.26, 0), (1.1, 0.36, 0.4), 0.1, "GOLDB")]
    for sx in (-1, 1):
        for sz in (-1, 1):
            P.append(ell("Body", (sx * 0.58, 0.27, sz * 0.18), (0.25, 0.25, 0.25), "GOLDB"))
    P += [box("Glow_fff6c8", (-0.15, 0.45, -0.05), (0.6, 0.03, 0.06), "SHINE", "flat"),
          box("Glow_fff6c8", (-0.62, 0.53, -0.2), (0.1, 0.03, 0.08), "SHINE", "flat")]
    return P, 0.05


MODELS = [("dog_treat", "DogTreat", dog_treat), ("chew_toy", "ChewToy", chew_toy),
          ("sneaker", "Sneaker", sneaker), ("golden_bone", "GoldenBone", golden_bone)]

# ---------------------------------------------------------------- meshing
DIRS = [((1, 0, 0), 0, 1), ((-1, 0, 0), 0, -1), ((0, 1, 0), 1, 1), ((0, -1, 0), 1, -1), ((0, 0, 1), 2, 1), ((0, 0, -1), 2, -1)]


def to_blender(p):
    return (p[0], -p[2], p[1])


def build_model(model_id, prims, v, seed):
    grid = voxelize(prims, v, seed)
    parts = {}
    for (i, j, k), (part, rgb) in grid.items():
        parts.setdefault(part, {})[(i, j, k)] = rgb
    colors = sorted({rgb for _, rgb in grid.values()})
    index = {c: n for n, c in enumerate(colors)}
    # Each color is a 32x32 block in an 8-wide grid, so Roblox's texture filtering and mipmaps never blend neighbors.
    cols, block = 8, 32
    rows = (len(colors) + cols - 1) // cols
    img = bpy.data.images.new(f"{model_id}Palette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for n, c in enumerate(colors):
        cx, cy = (n % cols) * block, (n // cols) * block
        for y in range(cy, cy + block):
            for x in range(cx, cx + block):
                o = (y * cols * block + x) * 4
                px[o:o + 4] = [c[0] / 255, c[1] / 255, c[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new(f"{model_id}Palette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9

    info = {}
    objs = []
    for part, cells in parts.items():
        lo = [min(c[a] for c in cells) * v for a in range(3)]
        hi = [(max(c[a] for c in cells) + 1) * v for a in range(3)]
        center = [(lo[a] + hi[a]) / 2 for a in range(3)]
        verts, faces, uvs = [], [], []
        for (i, j, k), rgb in cells.items():
            n = index[rgb]
            u = ((n % cols + 0.5) / cols, (n // cols + 0.5) / rows)
            for d, axis, sign in DIRS:
                if (i + d[0], j + d[1], k + d[2]) in cells:
                    continue
                o = [(i + 0.5) * v, (j + 0.5) * v, (k + 0.5) * v]
                o[axis] += sign * v / 2
                ua, wa = (axis + 1) % 3, (axis + 2) % 3
                quad = []
                for du, dw in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = list(o)
                    p[ua] += du * v / 2
                    p[wa] += dw * v / 2
                    quad.append(p)
                if sign < 0:
                    quad.reverse()
                base = len(verts)
                for p in quad:
                    b = to_blender([p[a] - center[a] for a in range(3)])
                    verts.append(b)
                faces.append((base, base + 1, base + 2, base + 3))
                uvs.append(u)
        name = f"{model_id}_{part}" if model_id != "Dog" else part
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        uvl = me.uv_layers.new(name="UVMap")
        for f, u in zip(me.polygons, uvs):
            for li in f.loop_indices:
                uvl.data[li].uv = u
        me.materials.append(mat)
        me.update()
        ob = bpy.data.objects.new(name, me)
        ob.location = to_blender(center)
        bpy.context.scene.collection.objects.link(ob)
        objs.append(ob)
        info[name] = {"model": model_id, "part": part, "center": [round(x, 4) for x in center],
                      "size": [round(hi[a] - lo[a], 4) for a in range(3)], "tris": len(faces) * 2}
    return info


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    os.makedirs(os.path.join(ART, "blender"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb"), exist_ok=True)
    allinfo = {}
    for n, (fname, model_id, fn) in enumerate(MODELS):
        reset()
        prims, v = fn()
        allinfo.update(build_model(model_id, prims, v, seed=n + 21))
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", fname + ".blend"))
    reset()
    for n, (fname, model_id, fn) in enumerate(MODELS):
        prims, v = fn()
        build_model(model_id, prims, v, seed=n + 21)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "loot.glb"), export_format="GLB", export_yup=True)
    with open(os.path.join(ART, "glb", "loot.json"), "w") as fh:
        json.dump(allinfo, fh, indent=1)
    for k, x in allinfo.items():
        print("MAKE", k, x["center"], x["size"], x["tris"])


main()
