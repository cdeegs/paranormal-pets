"""Spook cage for Paranormal Pets (cages pass, 2026-12-11): an old iron cage on a wooden plinth with a barred door and a big brass vault
padlock with a spinning dial. Every spook (creature) waits in one of these; dogs hold E to crack the lock (it clicks, and the Lamplighter
hears it). Same chunky voxel style as make_carnival.py / make_hide_barrel.py.
Run: blender --background --factory-startup --python tools/blender/make_cage.py -- <projectDir>
Outputs (under <projectDir>/art): blender/cage.blend (edit freely), glb/cage.glb (import with Studio's 3D Importer as "CageArt" into
  ServerStorage). Then tools/blender/cage_template.lua turns it into ReplicatedStorage.Models.Cage (door hinge, lock, prompt, colliders).
Meshes (names matter, cage_template.lua finds them):
  CageFrame  plinth, corner posts, roof and the barred back/left/right walls
  CageDoor   the barred front door (hinge on its left edge, x = -W)
  CageLock   the brass padlock body + shackle, on the door
  CageDial   the round dial on the lock face (spins while you unlock)
  CageGem    a small ghost-teal gem on the lock (Neon in Studio; it blinks while unlocking)
Local studs: floor centre (0, 0, 0), inside is 5 x 5 wide and 5 tall, door on the FRONT (-Z). The template script scales the cage to fit
each spook, so only the proportions matter here.
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_carnival as mc  # noqa: E402  (voxel engine + palette; its main() does not run on import)
from make_carnival import CREAM, IRON, RED, RUST, WOOD, WOOD_DK, S_stripe, new  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROJECT = os.path.abspath(argv[0] if argv else ".")
ART = os.path.join(PROJECT, "art")

W, H, BASE = 2.5, 5.0, 0.5  # inner half width, inner height, plinth height
V = 0.25  # cell size: bars are one cell thick (anything thinner than a cell vanishes)
BRASS = (196, 150, 70)
BRASS_DK = (130, 96, 46)
GEM = (90, 255, 210)


def snap(a):
    """Lines a bar up with the cell grid, so it is exactly one cell thick (not two half cells)."""
    return round(a / V) * V


def bars_x(o, z0, z1, x0, x1, y0, y1):
    """Vertical bars along x (a wall facing z), one cell thick, a bar every 0.75 studs."""
    x = x0 + 0.5
    while x < x1 - 0.3:
        lo = snap(x)
        o.box((lo + 0.01, y0, z0), (lo + V - 0.01, y1, z1), IRON, "speck")
        x += 0.75


def bars_z(o, x0, x1, z0, z1, y0, y1):
    z = z0 + 0.5
    while z < z1 - 0.3:
        lo = snap(z)
        o.box((x0, y0, lo + 0.01), (x1, y1, lo + V - 0.01), IRON, "speck")
        z += 0.75


def build():
    f = new("CageFrame", "Cage", V)
    top = BASE + H
    # wooden plinth with an iron rim
    f.box((-W - 0.5, 0, -W - 0.5), (W + 0.5, BASE, W + 0.5), WOOD, S_stripe(WOOD, WOOD_DK, 0.5, "x"))
    f.box((-W - 0.5, BASE - 0.25, -W - 0.5), (W + 0.5, BASE, -W), IRON, "speck")
    f.box((-W - 0.5, BASE - 0.25, W), (W + 0.5, BASE, W + 0.5), IRON, "speck")
    # corner posts
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * (W + 0.25), sz * (W + 0.25)
            f.box((cx - 0.25, BASE, cz - 0.25), (cx + 0.25, top + 0.5, cz + 0.25), IRON, "speck")
            f.box((cx - 0.35, top + 0.5, cz - 0.35), (cx + 0.35, top + 0.85, cz + 0.35), RUST, "speck")  # knob
    # roof: iron slab with a rim and a ring handle
    f.box((-W - 0.5, top, -W - 0.5), (W + 0.5, top + 0.5, W + 0.5), IRON, "speck")
    f.box((-W + 0.25, top + 0.5, -W + 0.25), (W - 0.25, top + 0.75, W - 0.25), RUST, "speck")
    f.cyl((0, top + 1.6, 0), 1.0, -0.13, 0.13, IRON, "flat", axis="z", rin=0.62)
    # three barred walls (back +Z, left -X, right +X) with cross bands
    bars_x(f, W, W + 0.25, -W, W, BASE, top)
    bars_z(f, -W - 0.25, -W, -W, W, BASE, top)
    bars_z(f, W, W + 0.25, -W, W, BASE, top)
    for y in (BASE + 1.2, top - 1.0):
        f.box((-W, y, W), (W, y + 0.25, W + 0.25), IRON, "speck")
        f.box((-W - 0.25, y, -W), (-W, y + 0.25, W), IRON, "speck")
        f.box((W, y, -W), (W + 0.25, y + 0.25, W), IRON, "speck")
    # front frame lintel (the door sits under it)
    f.box((-W, top - 0.25, -W - 0.25), (W, top, -W), IRON, "speck")

    d = new("CageDoor", "Cage", V)  # front door, hinge on the left edge (x = -W)
    z0, z1 = -W - 0.25, -W
    d.box((-W, BASE, z0), (-W + 0.5, top - 0.25, z1), IRON, "speck")  # hinge stile
    d.box((W - 0.5, BASE, z0), (W, top - 0.25, z1), IRON, "speck")  # lock stile
    d.box((-W, BASE, z0), (W, BASE + 0.5, z1), IRON, "speck")
    d.box((-W, top - 0.75, z0), (W, top - 0.25, z1), IRON, "speck")
    bars_x(d, z0, z1, -W + 0.25, W - 0.25, BASE + 0.5, top - 0.75)
    d.box((-W, BASE + 2.2, z0), (W, BASE + 2.45, z1), IRON, "speck")
    for y in (BASE + 0.8, top - 1.4):  # hinge knuckles
        d.box((-W - 0.25, y, z0 - 0.1), (-W + 0.25, y + 0.5, z1 + 0.1), RUST, "speck")

    lk = new("CageLock", "Cage", V)  # big brass padlock hanging on the lock stile, out in front of the door
    lx, ly, lz = W - 1.0, BASE + 2.0, -W - 0.25
    lk.box((lx - 1.1, ly - 1.1, lz - 0.75), (lx + 1.1, ly + 0.9, lz), BRASS, "speck")
    lk.box((lx - 1.1, ly - 1.1, lz - 0.75), (lx + 1.1, ly - 0.85, lz), BRASS_DK, "flat")
    lk.cyl((lx, ly + 0.9, lz - 0.375), 0.9, lz - 0.5, lz - 0.25, IRON, "flat", axis="z", rin=0.55, ang=(0, 180))  # shackle

    dial = new("CageDial", "Cage", V)  # dial on the lock face (its own mesh so it can spin around Z)
    dial.cyl((lx, ly - 0.1, 0), 0.75, lz - 1.0, lz - 0.75, CREAM, "flat", axis="z", rin=0.5)
    dial.cyl((lx, ly - 0.1, 0), 0.5, lz - 1.0, lz - 0.75, IRON, "flat", axis="z")
    dial.box((lx, ly + 0.15, lz - 1.25), (lx + 0.25, ly + 0.6, lz - 1.0), RED, "flat")  # the notch you turn

    gem = new("CageGem", "Cage", V)
    gem.box((lx - 0.25, ly + 0.5, lz - 1.0), (lx + 0.25, ly + 0.75, lz - 0.75), GEM, "flat")


def export():
    meshes = []
    for n, o in enumerate(mc.OBJS):
        grid = mc.voxelize(o, n + 951)
        plain = {k for k, (pp, _) in grid.items() if not pp}
        cells = {k: col for k, (_, col) in grid.items()}
        meshes.append((o.name, mc.emit(cells, plain, o.v, o.skip_down)))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = sorted({col for _, qs in meshes for _, col in qs})
    index = {col: i for i, col in enumerate(colors)}
    cols, block = 16, 16
    rows = (len(colors) + cols - 1) // cols
    img = bpy.data.images.new("CagePalette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                q = (yy * cols * block + xx) * 4
                px[q:q + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("CagePalette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    for name, quads in meshes:
        verts, faces, uvs = [], [], []
        for quad, col in quads:
            u = ((index[col] % cols + 0.5) / cols, (index[col] // cols + 0.5) / rows)
            base = len(verts)
            for v in quad:
                verts.append((v[0], -v[2], v[1]))  # Roblox (x, y up, z) -> Blender (x, -z, y)
            faces.append((base, base + 1, base + 2, base + 3))
            uvs.append(u)
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        me.validate()
        uvl = me.uv_layers.new(name="UVMap")
        for f, u in zip(me.polygons, uvs):
            for li in f.loop_indices:
                uvl.data[li].uv = u
        me.materials.append(mat)
        me.update()
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
        print("MAKE", name, len(faces) * 2, "tris")
    os.makedirs(os.path.join(ART, "blender"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "cage.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "cage.glb"), export_format="GLB", export_yup=True)


if __name__ == "__main__":
    build()
    export()
