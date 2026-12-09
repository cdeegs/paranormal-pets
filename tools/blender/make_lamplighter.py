"""Voxel-style Lamplighter (old night watchman) for Paranormal Pets, same pipeline as make_creatures.py.
Run: blender --background --factory-startup --python tools/blender/make_lamplighter.py -- <projectDir>
Outputs art/blender/lamplighter.blend, art/glb/lamplighter.glb, art/glb/lamplighter.json.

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
    "COAT": (70, 62, 104), "COATDK": (44, 38, 70), "TROUSERS": (34, 30, 44), "BOOT": (24, 22, 28),
    "SKIN": (232, 200, 170), "NOSE": (222, 170, 140), "HAIR": (240, 238, 232), "BELT": (110, 76, 48),
    "BRASS": (230, 180, 70), "HATRED": (200, 70, 70), "IRON": (30, 30, 34), "EYE": (255, 230, 90), "LAMP": (255, 200, 80),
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


# ---------------------------------------------------------------- model
def lamplighter():
    """Old night watchman, ground at y = 0, root box centre y = 3.2 (as builder 90_lamplighter). Front = -Z.
    Rigged version: one mesh per limb so Studio can join them with Motor6Ds (AnimController). Joint pivots are in PIVOTS
    (Roblox coordinates, same frame as the voxels) and written to lamplighter.json."""
    P = []
    HZ = -0.25  # head pushed forward: a little stoop
    for sx, leg in ((-1, "LegL"), (1, "LegR")):
        P += [rbox(leg, (sx * 0.8, 1.4, 0), (1.1, 2.4, 1.2), 0.15, "TROUSERS"),
              rbox(leg, (sx * 0.8, 0.35, -0.3), (1.3, 0.7, 1.9), 0.2, "BOOT")]
    P += [rbox("Torso", (0, 2.3, 0), (3.4, 1.2, 2.2), 0.25, "COATDK"),
          rbox("Torso", (0, 4.1, 0), (3.2, 3.0, 2.0), 0.3, "COAT"),
          box("Torso", (0, 3.2, 0), (3.3, 0.4, 2.1), "BELT", "flat"),
          box("Torso", (0, 3.2, -1.1), (0.6, 0.5, 0.2), "BRASS", "flat")]
    for y in (3.85, 4.45, 5.05):
        P.append(box("Torso", (0, y, -1.05), (0.3, 0.3, 0.15), "BRASS", "flat"))
    P += [rbox("Torso", (0, 5.7, 0.05), (3.6, 0.8, 2.3), 0.25, "COATDK")]
    # both arms hang at the sides; the right hand holds the lantern (the code swings the arm up when he spots you)
    for sx, arm in ((-1, "ArmL"), (1, "ArmR")):
        P += [rbox(arm, (sx * 2.05, 4.3, 0), (0.9, 2.6, 1.0), 0.15, "COAT"),
              rbox(arm, (sx * 2.05, 5.45, 0), (1.0, 0.7, 1.1), 0.2, "COAT"),
              rbox(arm, (sx * 2.05, 3.0, 0), (1.0, 0.4, 1.1), 0.1, "COATDK", "flat"),
              rbox(arm, (sx * 2.05, 2.6, 0), (0.8, 0.7, 0.9), 0.15, "SKIN")]
    # head, nose, white hair, big beard, mustache, brows
    P += [rbox("Head", (0, 6.9, HZ), (2.2, 2.2, 2.2), 0.25, "SKIN"),
          rbox("Head", (0, 6.75, HZ - 1.2), (0.5, 0.6, 0.45), 0.1, "NOSE"),
          rbox("Head", (-1.15, 7.0, HZ + 0.15), (0.4, 1.3, 1.8), 0.12, "HAIR"),
          rbox("Head", (1.15, 7.0, HZ + 0.15), (0.4, 1.3, 1.8), 0.12, "HAIR"),
          rbox("Head", (0, 7.2, HZ + 1.05), (2.25, 1.2, 0.3), 0.1, "HAIR"),
          rbox("Head", (0, 6.05, HZ - 1.0), (2.1, 1.6, 0.7), 0.25, "HAIR"),
          rbox("Head", (0, 5.05, HZ - 0.95), (1.3, 0.9, 0.6), 0.2, "HAIR"),
          rbox("Head", (0, 4.5, HZ - 0.9), (0.6, 0.4, 0.45), 0.12, "HAIR"),
          rbox("Head", (0, 6.5, HZ - 1.3), (1.8, 0.4, 0.4), 0.12, "HAIR", "flat")]
    for sx in (-1, 1):
        P += [box("Head", (sx * 0.55, 7.58, HZ - 1.15), (0.8, 0.25, 0.2), "HAIR", "flat"),
              box("Glow_ffe65a", (sx * 0.55, 7.15, HZ - 1.12), (0.45, 0.5, 0.15), "EYE", "flat")]
    # tall hat with a red band (part of the head mesh)
    P += [box("Head", (0, 8.15, HZ + 0.1), (3.8, 0.3, 3.8), "COATDK"),
          box("Head", (0, 9.15, HZ + 0.1), (2.5, 1.9, 2.5), "COATDK"),
          box("Head", (0, 8.55, HZ + 0.1), (2.6, 0.4, 2.6), "HATRED", "flat")]
    # lantern hanging from the right hand: bail handle, iron caps, corner posts, glowing core
    LX, LZ = 2.2, 0.0
    P += [box("Lantern", (LX, 2.1, LZ), (0.2, 0.5, 0.2), "IRON", "flat"),
          box("Lantern", (LX, 1.85, LZ), (0.6, 0.2, 0.6), "IRON", "flat"),
          box("Lantern", (LX, 1.65, LZ), (1.3, 0.3, 1.3), "IRON", "flat"),
          box("Lantern", (LX, 0.35, LZ), (1.3, 0.3, 1.3), "IRON", "flat")]
    for ox in (-0.55, 0.55):
        for oz in (-0.55, 0.55):
            P.append(box("Lantern", (LX + ox, 1.0, LZ + oz), (0.2, 1.0, 0.2), "IRON", "flat"))
    P.append(box("Glow_ffc850", (LX, 1.0, LZ), (0.9, 1.0, 0.9), "LAMP", "flat"))
    return P, 0.1


# Joint pivots (Roblox coordinates, ground y = 0, front = -Z). Part0 of each joint in Studio:
# Torso/LegL/LegR -> HumanoidRootPart, ArmL/ArmR/Head -> Torso, Lantern/Glow_ffc850 -> ArmR, Glow_ffe65a -> Head.
PIVOTS = {
    "Torso": (0.0, 2.3, 0.0), "LegL": (-0.8, 2.3, 0.0), "LegR": (0.8, 2.3, 0.0),
    "ArmL": (-2.05, 5.4, 0.0), "ArmR": (2.05, 5.4, 0.0), "Head": (0.0, 5.9, -0.25),
    "Lantern": (2.2, 2.3, 0.0), "Glow_ffc850": (2.2, 2.3, 0.0), "Glow_ffe65a": (0.0, 5.9, -0.25),
}


MODELS = [("lamplighter", "Lamplighter", lamplighter)]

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
        info = build_model(model_id, prims, v, seed=n + 11)
        allinfo.update(info)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", fname + ".blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", fname + ".glb"), export_format="GLB", export_yup=True)
    for x in allinfo.values():
        x["pivot"] = list(PIVOTS.get(x["part"], (0, 0, 0)))
    with open(os.path.join(ART, "glb", "lamplighter.json"), "w") as fh:
        json.dump(allinfo, fh, indent=1)
    for k, x in allinfo.items():
        print("MAKE", k, x["center"], x["size"], x["tris"])


main()
