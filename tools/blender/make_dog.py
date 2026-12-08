"""Blocky voxel dog for Paranormal Pets, built in Blender from code.

Run:  blender --background --factory-startup --python tools/blender/make_dog.py -- <out.glb>
Writes <out.glb> (one mesh object per rig part, named like the Dog rig contract in README.md) and
<out>.json (each part's box in Roblox studs: center and size, dog at the origin, ground y = 0, facing -Z).

All layout numbers below are ROBLOX coordinates (x right, y up, dog faces -Z, 1 unit = 1 stud).
They are converted to Blender (Z up) when the cubes are made, and the glTF exporter turns them back to Y up.
Colors come from a tiny palette texture (one pixel per color) so Studio's 3D Importer keeps them.
"""
import json
import os
import sys

import bmesh
import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else "dog.glb")

PALETTE = {
    "TAN": (214, 164, 104),
    "DARK": (122, 82, 52),
    "CREAM": (250, 238, 214),
    "INK": (28, 24, 30),
    "PINK": (255, 150, 170),
    "RED": (230, 70, 70),
    "GOLD": (255, 216, 74),
    "WHITE": (255, 255, 255),
}
NAMES = list(PALETTE)

# Part -> list of pieces: ("box" | "stud", center (x, y, z), size (x, y, z), color). Roblox coordinates.
def studs(xs, zs, y, color):
    return [("stud", (x, y + 0.05, z), (0.3, 0.1, 0.3), color) for x in xs for z in zs]

PARTS = {
    "Body": [
        ("box", (0, 2.0, 0), (2.0, 1.6, 3.2), "TAN"),
        ("box", (0, 1.8, -1.63), (1.2, 0.9, 0.06), "CREAM"),   # chest
        ("box", (0, 2.45, -0.9), (2.1, 0.35, 0.4), "RED"),       # collar (just behind the head)
        ("box", (0, 2.0, -1.68), (0.3, 0.3, 0.1), "GOLD"),      # tag (on the chest, under the chin)
        ("box", (0, 2.81, 0.6), (0.8, 0.02, 1.2), "DARK"),      # saddle patch
    ] + studs((-0.5, 0.5), (-0.8, 0.8), 2.8, "TAN"),
    "Head": [
        ("box", (0, 2.9, -1.9), (1.6, 1.5, 1.6), "TAN"),
        ("box", (0, 2.6, -2.85), (0.9, 0.7, 0.5), "CREAM"),     # snout
        ("box", (0, 2.85, -3.15), (0.4, 0.3, 0.2), "INK"),      # nose
        ("box", (-0.45, 3.2, -2.72), (0.25, 0.3, 0.06), "INK"),  # eyes
        ("box", (0.45, 3.2, -2.72), (0.25, 0.3, 0.06), "INK"),
        ("box", (-0.4, 3.28, -2.76), (0.08, 0.08, 0.02), "WHITE"),  # eye shine
        ("box", (0.5, 3.28, -2.76), (0.08, 0.08, 0.02), "WHITE"),
        ("box", (-0.62, 2.8, -2.72), (0.3, 0.2, 0.04), "PINK"),  # cheeks
        ("box", (0.62, 2.8, -2.72), (0.3, 0.2, 0.04), "PINK"),
    ] + studs((-0.4, 0.4), (-1.9,), 3.65, "TAN"),
    "Ear_L": [("box", (-0.55, 3.9, -1.8), (0.4, 0.8, 0.5), "DARK")],
    "Ear_R": [("box", (0.55, 3.9, -1.8), (0.4, 0.8, 0.5), "DARK")],
    "Jaw": [
        ("box", (0, 1.95, -2.2), (1.2, 0.4, 1.0), "CREAM"),
        ("box", (0, 2.16, -2.45), (0.45, 0.04, 0.45), "PINK"),   # tongue
    ],
    "Tail": [
        ("box", (0, 2.5, 2.1), (0.3, 0.3, 1.0), "TAN"),
        ("box", (0, 2.5, 2.55), (0.34, 0.34, 0.35), "DARK"),     # tail tip
    ],
}
for leg, (x, z) in {"Leg_FL": (-0.7, -1.2), "Leg_FR": (0.7, -1.2), "Leg_BL": (-0.7, 1.2), "Leg_BR": (0.7, 1.2)}.items():
    PARTS[leg] = [
        ("box", (x, 0.6, z), (0.5, 1.2, 0.5), "TAN"),
        ("box", (x, 0.15, z - 0.03), (0.56, 0.3, 0.6), "CREAM"),  # paw
    ]


def to_blender(v):
    x, y, z = v
    return (x, -z, y)


def palette_material():
    img = bpy.data.images.new("DogPalette", width=len(NAMES), height=1, alpha=False)
    px = []
    for n in NAMES:
        r, g, b = PALETTE[n]
        px += [r / 255, g / 255, b / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("DogPalette")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 1.0
    return mat


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = palette_material()
    boxes = {}
    for name, pieces in PARTS.items():
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        lo = [1e9] * 3
        hi = [-1e9] * 3
        for kind, c, s, color in pieces:
            u = (NAMES.index(color) + 0.5) / len(NAMES)
            before = set(bm.faces)
            if kind == "box":
                geom = bmesh.ops.create_cube(bm, size=1.0)
                verts = geom["verts"]
                bs = (s[0], s[2], s[1])
                for v in verts:
                    v.co.x *= bs[0]
                    v.co.y *= bs[1]
                    v.co.z *= bs[2]
            else:
                geom = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=s[0] / 2, radius2=s[0] / 2, depth=s[1])
                verts = geom["verts"]
            bc = to_blender(c)
            for v in verts:
                v.co.x += bc[0]
                v.co.y += bc[1]
                v.co.z += bc[2]
            for f in set(bm.faces) - before:
                for loop in f.loops:
                    loop[uv].uv = (u, 0.5)
            for i in range(3):
                lo[i] = min(lo[i], c[i] - s[i] / 2)
                hi[i] = max(hi[i], c[i] + s[i] / 2)
        center = [(lo[i] + hi[i]) / 2 for i in range(3)]
        size = [hi[i] - lo[i] for i in range(3)]
        # Move the mesh so the object origin is the box center (Studio pivots MeshParts at their box center).
        bcen = to_blender(center)
        for v in bm.verts:
            v.co.x -= bcen[0]
            v.co.y -= bcen[1]
            v.co.z -= bcen[2]
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        ob.location = bcen
        bpy.context.scene.collection.objects.link(ob)
        boxes[name] = {"center": [round(x, 4) for x in center], "size": [round(x, 4) for x in size]}
    return boxes


boxes = build()
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True)
with open(os.path.splitext(OUT)[0] + ".json", "w") as fh:
    json.dump(boxes, fh, indent=1)
print("MAKE_DOG wrote", OUT, "parts:", ", ".join(boxes))
