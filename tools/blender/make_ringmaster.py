"""Voxel-style Ringmaster (Moonlight Carnival monster) for Paranormal Pets, same pipeline as make_lamplighter.py.
Run: blender --background --factory-startup --python tools/blender/make_ringmaster.py -- <projectDir>
Outputs art/blender/ringmaster.blend, art/glb/ringmaster.glb, art/glb/ringmaster.json.
Lanky showman: tall black top hat with a red band, red tailcoat with gold buttons/epaulettes, white shirt + black bow tie, pale
grinning face with a curled mustache and glowing red eyes, white gloves, whip in the right hand (lash curls on the ground).
Ground y = 0, front = -Z, top of hat 10.3 studs (fits the map's >= 10.5 stud headroom). One mesh per limb (Art_ pieces to rig
with Motor6Ds like the Lamplighter); joint pivots in PIVOTS and in ringmaster.json.
Meshes named Ringmaster_Glow_<hex> are meant to be Neon in Studio.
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
    "REDCOAT": (176, 30, 40), "REDCOATDK": (120, 20, 30), "GOLDTRIM": (226, 176, 64), "SHIRT": (236, 232, 220),
    "HAT": (26, 24, 32), "PALE": (206, 212, 196), "SOCKET": (60, 52, 66), "MOUTH": (40, 16, 24), "TOOTH": (240, 236, 210),
    "GLOVE": (240, 238, 232), "WHIP": (70, 44, 30), "WHIPDK": (44, 28, 22), "REDEYE": (255, 48, 48), "PANTS": (36, 30, 44),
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


def seg(part, a, b, r, color, shade="flat"):
    """Capsule from a to b (radius r). Stored as kind 'seg': c = a, s = (b, r)."""
    return ("seg", part, a, (b, r), color, shade)


def inside(kind, c, s, p):
    if kind == "seg":
        b, r = s
        ab = [b[i] - c[i] for i in range(3)]
        ap = [p[i] - c[i] for i in range(3)]
        L = sum(q * q for q in ab)
        t = 0.0 if L == 0 else max(0.0, min(1.0, sum(ap[i] * ab[i] for i in range(3)) / L))
        return sum((ap[i] - ab[i] * t) ** 2 for i in range(3)) <= r * r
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
    if kind == "seg":
        b, r = s
        return [min(c[i], b[i]) - r for i in range(3)], [max(c[i], b[i]) + r for i in range(3)]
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
def ringmaster():
    """Ground at y = 0, front = -Z. Parts: LegL, LegR, Torso, ArmL, ArmR, Head, Whip, Glow_ff3030 (eyes)."""
    P = []
    for sx, leg in ((-1, "LegL"), (1, "LegR")):
        P += [rbox(leg, (sx * 0.6, 1.9, 0), (0.85, 2.4, 0.95), 0.12, "PANTS"),
              rbox(leg, (sx * 0.6, 0.4, -0.25), (1.0, 0.8, 1.6), 0.15, "HAT"),
              box(leg, (sx * 0.6, 0.85, -0.25), (1.05, 0.15, 1.05), "GOLDTRIM", "flat")]
    # tailcoat: fitted body, gold hem, tails hanging behind, shirt front, bow tie, buttons, epaulettes
    P += [rbox("Torso", (0, 4.65, 0), (2.6, 3.3, 1.7), 0.25, "REDCOAT"),
          rbox("Torso", (0, 3.15, 0), (2.8, 0.5, 1.8), 0.15, "REDCOATDK"),
          box("Torso", (0, 2.9, 0), (2.85, 0.15, 1.85), "GOLDTRIM", "flat"),
          rbox("Torso", (-0.55, 1.95, 0.8), (0.9, 2.3, 0.3), 0.1, "REDCOATDK"),
          rbox("Torso", (0.55, 1.95, 0.8), (0.9, 2.3, 0.3), 0.1, "REDCOATDK"),
          box("Torso", (0, 5.35, -0.86), (0.9, 1.9, 0.1), "SHIRT", "flat"),
          box("Torso", (-0.28, 6.15, -0.94), (0.45, 0.35, 0.15), "HAT", "flat"),
          box("Torso", (0.28, 6.15, -0.94), (0.45, 0.35, 0.15), "HAT", "flat"),
          box("Torso", (0, 6.15, -0.96), (0.2, 0.22, 0.17), "HAT", "flat"),
          rbox("Torso", (0, 6.35, 0), (3.2, 0.5, 1.8), 0.2, "REDCOAT"),
          rbox("Torso", (0, 6.75, 0), (1.0, 0.4, 1.0), 0.1, "PALE")]
    for y in (3.6, 4.3, 5.0):
        for sx in (-1, 1):
            P.append(box("Torso", (sx * 0.72, y, -0.88), (0.25, 0.25, 0.12), "GOLDTRIM", "flat"))
    for sx in (-1, 1):
        P += [box("Torso", (sx * 1.45, 6.68, 0), (0.85, 0.2, 1.3), "GOLDTRIM", "flat")]
        for k in range(4):
            P.append(box("Torso", (sx * (1.15 + k * 0.2), 6.45, -0.55 + 0.0), (0.08, 0.3, 0.08), "GOLDTRIM", "flat"))
    # long arms: sleeves, gold cuffs, white gloves
    for sx, arm in ((-1, "ArmL"), (1, "ArmR")):
        P += [rbox(arm, (sx * 1.75, 4.75, 0), (0.75, 2.9, 0.85), 0.15, "REDCOAT"),
              rbox(arm, (sx * 1.75, 6.15, 0), (0.95, 0.6, 1.0), 0.2, "REDCOAT"),
              box(arm, (sx * 1.75, 3.35, 0), (0.85, 0.3, 0.95), "GOLDTRIM", "flat"),
              rbox(arm, (sx * 1.75, 2.9, -0.05), (0.75, 0.7, 0.85), 0.15, "GLOVE")]
    # head: long pale face, pointed chin, sunken eye sockets, red eyes, wide grin, curled mustache, angled brows
    P += [rbox("Head", (0, 7.75, 0), (1.8, 1.9, 1.75), 0.3, "PALE"),
          rbox("Head", (0, 6.95, -0.1), (1.0, 0.5, 1.3), 0.15, "PALE"),
          rbox("Head", (0, 7.75, -0.95), (0.35, 0.55, 0.35), 0.08, "PALE")]
    for sx in (-1, 1):
        P += [box("Head", (sx * 0.45, 8.15, -0.86), (0.55, 0.45, 0.1), "SOCKET", "flat"),
              box("Glow_ff3030", (sx * 0.45, 8.12, -0.92), (0.25, 0.25, 0.08), "REDEYE", "flat"),
              box("Head", (sx * 0.5, 8.55, -0.88), (0.6, 0.12, 0.1), "HAT", "flat"),
              box("Head", (sx * 0.75, 8.65, -0.88), (0.25, 0.12, 0.1), "HAT", "flat"),
              box("Head", (sx * 0.45, 7.35, -0.92), (0.75, 0.18, 0.12), "HAT", "flat"),
              box("Head", (sx * 0.9, 7.48, -0.92), (0.2, 0.3, 0.12), "HAT", "flat"),
              box("Head", (sx * 1.0, 7.65, -0.92), (0.15, 0.15, 0.12), "HAT", "flat")]
    P += [box("Head", (0, 7.0, -0.87), (1.1, 0.25, 0.1), "MOUTH", "flat"),
          box("Head", (-0.6, 7.12, -0.87), (0.15, 0.2, 0.1), "MOUTH", "flat"),
          box("Head", (0.6, 7.12, -0.87), (0.15, 0.2, 0.1), "MOUTH", "flat")]
    for x in (-0.35, -0.1, 0.15, 0.4):
        P.append(box("Head", (x, 7.06, -0.9), (0.12, 0.12, 0.08), "TOOTH", "flat"))
    # top hat (part of the head)
    P += [box("Head", (0, 8.75, 0), (2.7, 0.2, 2.6), "HAT", "flat"),
          box("Head", (0, 9.55, 0), (1.75, 1.45, 1.7), "HAT", "auto"),
          box("Head", (0, 9.05, 0), (1.8, 0.35, 1.75), "HATRED", "flat"),
          box("Head", (0, 10.25, 0), (1.8, 0.1, 1.75), "HAT", "flat")]
    # whip: handle in the right glove, lash hanging forward and curling on the ground
    hx = 1.75
    P += [seg("Whip", (hx, 3.1, -0.1), (hx + 0.1, 2.2, -0.8), 0.16, "WHIPDK"),
          box("Whip", (hx + 0.1, 2.15, -0.85), (0.3, 0.15, 0.3), "GOLDTRIM", "flat")]
    pts = [(hx + 0.1, 2.1, -0.85), (hx + 0.4, 1.2, -1.3), (hx + 0.6, 0.3, -1.8), (hx + 0.3, 0.12, -2.6), (hx - 0.6, 0.12, -3.0),
           (hx - 1.4, 0.12, -2.6), (hx - 1.3, 0.12, -2.0), (hx - 0.7, 0.12, -2.1)]
    for a, b in zip(pts, pts[1:]):
        P.append(seg("Whip", a, b, 0.1, "WHIP"))
    return P, 0.1


# Joint pivots (Roblox coordinates, ground y = 0, front = -Z). Part0 in Studio:
# Torso/LegL/LegR -> HumanoidRootPart, ArmL/ArmR/Head -> Torso, Whip -> ArmR, Glow_ff3030 -> Head.
PIVOTS = {
    "Torso": (0.0, 3.0, 0.0), "LegL": (-0.6, 3.0, 0.0), "LegR": (0.6, 3.0, 0.0),
    "ArmL": (-1.75, 6.1, 0.0), "ArmR": (1.75, 6.1, 0.0), "Head": (0.0, 6.8, 0.0),
    "Whip": (1.75, 6.1, 0.0), "Glow_ff3030": (0.0, 6.8, 0.0),
}


MODELS = [("ringmaster", "Ringmaster", ringmaster)]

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
    with open(os.path.join(ART, "glb", "ringmaster.json"), "w") as fh:
        json.dump(allinfo, fh, indent=1)
    for k, x in allinfo.items():
        print("MAKE", k, x["center"], x["size"], x["tris"])


main()
