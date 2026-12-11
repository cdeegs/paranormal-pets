"""Voxel-style dog + creatures for Paranormal Pets, built in Blender from code (Blender 5.x).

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
def dog():
    P = []
    # Body: golden, cream chest and belly, red collar with a gold tag
    P += [rbox("Body", (0, 2.0, 0), (2.0, 1.6, 3.2), 0.35, "GOLD"),
          rbox("Body", (0, 1.62, -0.2), (1.5, 0.7, 2.6), 0.3, "CREAM"),
          rbox("Body", (0, 1.85, -1.3), (1.3, 1.0, 0.7), 0.3, "CREAM"),
          rbox("Body", (0, 2.0, -1.3), (2.12, 1.72, 0.3), 0.38, "RED", "flat"),
          rbox("Body", (0, 1.4, -1.5), (0.36, 0.4, 0.3), 0.08, "TAG", "flat"),
          box("Body", (0, 1.42, -1.62), (0.14, 0.14, 0.12), "WHITE", "flat")]
    # Head: big and round, cream muzzle, big shiny eyes, rosy cheeks, cream blaze
    P += [rbox("Head", (0, 2.95, -1.95), (1.75, 1.6, 1.6), 0.4, "GOLD"),
          rbox("Head", (0, 2.6, -2.85), (1.05, 0.7, 0.62), 0.2, "CREAM", "flat"),
          rbox("Head", (0, 2.85, -3.18), (0.45, 0.32, 0.22), 0.1, "INK", "flat"),
          box("Head", (0.08, 2.92, -3.28), (0.12, 0.1, 0.06), "WHITE", "flat"),
          box("Head", (0, 3.35, -2.72), (0.26, 0.5, 0.12), "CREAM", "flat")]
    for sx in (-1, 1):
        P += [box("Head", (sx * 0.45, 3.12, -2.74), (0.38, 0.52, 0.14), "INK", "flat"),
              box("Head", (sx * 0.45 - 0.08, 3.25, -2.8), (0.13, 0.13, 0.08), "WHITE", "flat"),
              box("Head", (sx * 0.45 + 0.08, 2.98, -2.8), (0.06, 0.06, 0.06), "WHITE", "flat"),
              box("Head", (sx * 0.7, 2.72, -2.74), (0.26, 0.14, 0.1), "PINK", "flat")]
    # Floppy ears hanging at the sides of the head
    for name, sx in (("Ear_L", -1), ("Ear_R", 1)):
        P += [rbox(name, (sx * 0.78, 3.72, -1.85), (0.5, 0.25, 0.62), 0.08, "BROWN"),
              rbox(name, (sx * 0.98, 3.2, -1.85), (0.26, 1.05, 0.62), 0.1, "BROWN")]
    # Jaw with tongue (shows when the mouth opens)
    P += [rbox("Jaw", (0, 2.0, -2.25), (1.1, 0.4, 1.0), 0.12, "CREAM", "flat"),
          box("Jaw", (0, 2.2, -2.55), (0.45, 0.06, 0.5), "PINK", "flat")]
    # Wagging tail, curled up, cream tip
    P += [rbox("Tail", (0, 2.55, 1.8), (0.38, 0.38, 0.55), 0.1, "GOLD"),
          rbox("Tail", (0, 2.85, 2.1), (0.36, 0.5, 0.36), 0.1, "GOLD"),
          rbox("Tail", (0, 3.15, 2.2), (0.34, 0.34, 0.34), 0.1, "CREAM", "flat")]
    for name, (x, z) in {"Leg_FL": (-0.7, -1.2), "Leg_FR": (0.7, -1.2), "Leg_BL": (-0.7, 1.2), "Leg_BR": (0.7, 1.2)}.items():
        P += [rbox(name, (x, 0.68, z), (0.56, 1.06, 0.56), 0.12, "GOLD"),
              rbox(name, (x, 0.14, z - 0.04), (0.62, 0.28, 0.68), 0.1, "CREAM", "flat")]
    return P, 0.125


def sheet_pup():
    P = []
    P += [ell("Body", (0, 0.55, 0), (0.46, 0.5, 0.46), "SHEET"),
          rbox("Body", (0, 0.3, 0), (0.92, 0.5, 0.92), 0.25, "SHEET")]
    for a in range(10):  # scalloped hem
        ang = a / 10 * 2 * math.pi
        dip = 0.05 if a % 2 == 0 else 0.0
        P.append(rbox("Body", (math.sin(ang) * 0.42, 0.1 - dip, math.cos(ang) * 0.42), (0.24, 0.2, 0.24), 0.06, "SHEET"))
    P += [box("Body", (sx * 0.17, 0.62, -0.42), (0.18, 0.24, 0.12), "INK", "flat") for sx in (-1, 1)]
    P += [box("Body", (sx * 0.17 - 0.04, 0.68, -0.47), (0.07, 0.07, 0.05), "WHITE", "flat") for sx in (-1, 1)]
    P += [box("Body", (sx * 0.3, 0.48, -0.38), (0.12, 0.06, 0.06), "PINK", "flat") for sx in (-1, 1)]
    P += [box("Body", (0, 0.47, -0.45), (0.1, 0.05, 0.05), "INK", "flat")]
    # floppy ear tips poking through the sheet
    P += [rbox("Body", (sx * 0.33, 0.95, -0.02), (0.16, 0.28, 0.22), 0.05, "TAN") for sx in (-1, 1)]
    P += [rbox("Body", (sx * 0.42, 0.85, -0.02), (0.14, 0.18, 0.2), 0.04, "TAN") for sx in (-1, 1)]
    # tiny paws under the hem, wiggly tail out the back
    P += [rbox("Body", (sx * 0.2, 0.05, -0.35), (0.18, 0.1, 0.2), 0.04, "TAN", "flat") for sx in (-1, 1)]
    P += [box("Body", (0, 0.2, 0.5), (0.1, 0.1, 0.12), "TAN"), box("Body", (0.07, 0.28, 0.58), (0.1, 0.1, 0.1), "TAN"),
          box("Body", (0, 0.37, 0.63), (0.1, 0.1, 0.1), "TAN")]
    return P, 0.06


def moth_bunny():
    P = []
    P += [ell("Body", (0, 0.36, 0.06), (0.36, 0.34, 0.4), "LAV"),
          ell("Body", (0, 0.82, -0.14), (0.32, 0.29, 0.29), "LAV"),
          ell("Body", (0, 0.6, -0.2), (0.3, 0.12, 0.22), "FLUFF", "flat"),
          ell("Body", (0, 0.3, 0.45), (0.12, 0.12, 0.1), "FLUFF", "flat")]
    for sx in (-1, 1):
        P += [rbox("Body", (sx * 0.14, 1.32, -0.12), (0.14, 0.68, 0.12), 0.06, "LAV"),
              box("Body", (sx * 0.14, 1.3, -0.18), (0.07, 0.48, 0.04), "PINK", "flat"),
              # big fuzzy moth wings: two lobes, plum eye spots
              ell("Body", (sx * 0.52, 0.82, 0.3), (0.36, 0.32, 0.05), "LILAC"),
              ell("Body", (sx * 0.42, 0.42, 0.3), (0.26, 0.22, 0.05), "LILAC"),
              ell("Body", (sx * 0.58, 0.86, 0.28), (0.1, 0.1, 0.05), "PLUM", "flat"),
              ell("Body", (sx * 0.44, 0.4, 0.28), (0.07, 0.07, 0.05), "PLUM", "flat"),
              # feathery antennae
              box("Body", (sx * 0.08, 1.12, -0.34), (0.04, 0.2, 0.04), "BROWN", "flat"),
              ell("Body", (sx * 0.13, 1.24, -0.4), (0.09, 0.06, 0.03), "BROWN", "flat"),
              # feet, cheeks
              rbox("Body", (sx * 0.16, 0.05, -0.18), (0.16, 0.1, 0.22), 0.04, "FLUFF", "flat"),
              box("Body", (sx * 0.22, 0.74, -0.4), (0.1, 0.05, 0.05), "PINK", "flat")]
        P.append(box("Glow_fff080", (sx * 0.13, 0.86, -0.41), (0.14, 0.16, 0.06), "TAG", "flat"))
    P += [box("Body", (0, 0.77, -0.44), (0.08, 0.06, 0.05), "PINK", "flat")]
    return P, 0.06


def pumpkin_hound():
    P = []
    P += [ell("Body", (0, 0.72, 0.15), (0.84, 0.6, 0.8), "ORANGE", "ridge"),
          ell("Body", (0, 1.02, -0.68), (0.52, 0.44, 0.44), "ORANGE", "ridge"),
          rbox("Body", (0, 0.86, -1.1), (0.52, 0.36, 0.32), 0.08, "DKORANGE"),
          rbox("Body", (0, 0.98, -1.27), (0.22, 0.14, 0.08), 0.03, "INK", "flat"),
          box("Body", (0, 1.37, 0.2), (0.18, 0.32, 0.18), "STEM"),
          ell("Body", (0.18, 1.36, 0.25), (0.16, 0.04, 0.1), "GREEN", "flat")]
    for sx in (-1, 1):
        P += [rbox("Body", (sx * 0.5, 1.25, -0.62), (0.22, 0.34, 0.3), 0.06, "DKORANGE"),  # ears
              rbox("Body", (sx * 0.5, 0.18, -0.45), (0.42, 0.36, 0.48), 0.1, "DKORANGE"),  # thick paws
              rbox("Body", (sx * 0.52, 0.18, 0.7), (0.42, 0.36, 0.46), 0.1, "DKORANGE")]
        # carved triangle eyes (glowing)
        P += [box("Glow_ffd23c", (sx * 0.2, 1.1, -1.06), (0.26, 0.08, 0.12), "TAG", "flat"),
              box("Glow_ffd23c", (sx * 0.2, 1.17, -1.05), (0.16, 0.08, 0.12), "TAG", "flat"),
              box("Glow_ffd23c", (sx * 0.2, 1.23, -1.04), (0.06, 0.06, 0.12), "TAG", "flat")]
    # jack-o-lantern grin across the muzzle, teeth gaps
    for gx in (-0.18, -0.06, 0.06, 0.18):
        P.append(box("Glow_ffd23c", (gx, 0.78, -1.25), (0.09, 0.08, 0.06), "TAG", "flat"))
    P += [box("Glow_ffd23c", (sx * 0.24, 0.83, -1.24), (0.06, 0.06, 0.06), "TAG", "flat") for sx in (-1, 1)]
    # green vine tail with a curl and a leaf
    for i, (y, z) in enumerate(((0.82, 0.95), (0.96, 1.05), (1.12, 1.08), (1.26, 1.0), (1.32, 0.88))):
        P.append(box("Body", (0, y, z), (0.12, 0.14, 0.14), "GREEN" if i % 2 else "DKGREEN", "flat"))
    P.append(ell("Body", (0.12, 1.36, 0.82), (0.12, 0.04, 0.08), "GREEN", "flat"))
    return P, 0.08


def glitch_kitten():
    P = []
    P += [ell("Body", (0, 0.36, 0.12), (0.4, 0.34, 0.44), "BLACK"),
          ell("Body", (0, 0.84, -0.2), (0.4, 0.34, 0.34), "BLACK"),
          box("Body", (0, 0.36, 0.12), (0.84, 0.06, 0.4), "MAGENTA", "flat")]  # glitch scanline
    for sx in (-1, 1):
        P += [box("Body", (sx * 0.25, 1.18, -0.2), (0.22, 0.12, 0.16), "BLACK"),
              box("Body", (sx * 0.27, 1.28, -0.2), (0.14, 0.1, 0.12), "BLACK"),
              box("Body", (sx * 0.25, 1.18, -0.28), (0.1, 0.08, 0.04), "MAGENTA", "flat"),
              rbox("Body", (sx * 0.2, 0.05, -0.22), (0.16, 0.1, 0.2), 0.04, "BLACK", "flat"),
              rbox("Body", (sx * 0.2, 0.05, 0.45), (0.16, 0.1, 0.2), 0.04, "BLACK", "flat")]
        P.append(box("Glow_28f0e6", (sx * 0.15, 0.88, -0.52), (0.18, 0.22, 0.08), "CYAN", "flat"))
        P.append(box("Body", (sx * 0.15 + 0.03, 0.86, -0.56), (0.05, 0.12, 0.04), "INK", "flat"))
    P += [box("Body", (0, 0.76, -0.54), (0.08, 0.05, 0.04), "MAGENTA", "flat")]
    # tail curling up, cyan tip
    for i, (y, z) in enumerate(((0.35, 0.58), (0.5, 0.66), (0.66, 0.7), (0.8, 0.66))):
        P.append(box("Body", (0, y, z), (0.1, 0.16, 0.1), "BLACK"))
    P.append(box("Glow_28f0e6", (0, 0.92, 0.62), (0.1, 0.1, 0.1), "CYAN", "flat"))
    # glitch cubes stuck offset from the body, and stray floating ones
    for c, s in (((-0.42, 0.5, 0.0), (0.12, 0.12, 0.3)), ((0.4, 0.95, -0.1), (0.1, 0.14, 0.2)),
                 ((-0.3, 1.0, -0.45), (0.14, 0.08, 0.08)), ((0.62, 1.25, 0.1), (0.1, 0.1, 0.1)),
                 ((-0.6, 0.15, -0.4), (0.08, 0.08, 0.08))):
        P.append(box("Glow_28f0e6", c, s, "CYAN", "flat"))
    for c, s in (((0.45, 0.3, 0.22), (0.12, 0.2, 0.2)), ((-0.12, 1.12, 0.05), (0.2, 0.08, 0.1)),
                 ((-0.62, 0.9, 0.2), (0.1, 0.1, 0.1)), ((0.5, 0.65, -0.55), (0.08, 0.08, 0.08))):
        P.append(box("Glow_ff3cc8", c, s, "MAGENTA", "flat"))
    return P, 0.06


MODELS = [("dog", "Dog", dog), ("sheet_pup", "SheetPup", sheet_pup), ("moth_bunny", "MothBunny", moth_bunny),
          ("pumpkin_hound", "PumpkinHound", pumpkin_hound), ("glitch_kitten", "GlitchKitten", glitch_kitten)]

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
        info = build_model(model_id, prims, v, seed=n + 1)
        allinfo.update(info)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", fname + ".blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", fname + ".glb"), export_format="GLB", export_yup=True)
    reset()
    for n, (fname, model_id, fn) in enumerate(MODELS):
        prims, v = fn()
        build_model(model_id, prims, v, seed=n + 1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "all_models.glb"), export_format="GLB", export_yup=True)
    with open(os.path.join(ART, "glb", "all_models.json"), "w") as fh:
        json.dump(allinfo, fh, indent=1)
    for k, x in allinfo.items():
        print("MAKE", k, x["size"], x["tris"])


if __name__ == "__main__":
    main()
