"""Hiding barrel for Paranormal Pets (fun pass, 2026-12-11): a big old barrel lying on its side with the lid knocked out, in the same chunky
voxel style as make_carnival.py. A dog crawls inside and the Lamplighter can't see it (unless he is right next to it).
Run: blender --background --factory-startup --python tools/blender/make_hide_barrel.py -- <projectDir>
Outputs (under <projectDir>/art): blender/hide_barrel.blend (edit freely), glb/hide_barrel.glb (import with Studio's 3D Importer as
  "HideBarrelArt" into ServerStorage). Then tools/blender/hide_spots_template.lua places copies with their colliders and HideZone.
Local studs: the barrel lies along X on the floor (y = 0), centre (0, 0, 0) on the floor, open end at +X, closed end at -X.
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_carnival as mc  # noqa: E402  (voxel engine + palette; its main() does not run on import)
from make_carnival import IRON, WOOD, WOOD_DK, S_stripe, new  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROJECT = os.path.abspath(argv[0] if argv else ".")
ART = os.path.join(PROJECT, "art")

R, RIN, HALF, CY = 3.0, 2.4, 3.75, 2.4  # outer radius, inner radius, half length, axis height (inner floor = the ground: no step in)


def build():
    b = new("HideBarrel", "HideBarrel", 0.5)
    b.cyl((0, CY, 0), R, -HALF, HALF, WOOD_DK, S_stripe(WOOD_DK, WOOD, 0.5, "z"), axis="x", rin=RIN)  # staves
    b.cyl((0, CY, 0), RIN, -HALF, -HALF + 0.5, WOOD, S_stripe(WOOD, WOOD_DK, 0.5, "z"), axis="x")  # the closed end
    for x in (-HALF + 0.6, -0.6, 0.6, HALF - 0.6):  # iron hoops
        b.cyl((0, CY, 0), R + 0.5, x - 0.25, x + 0.25, IRON, "flat", axis="x", rin=R - 0.3)
    b.carve((-HALF - 1, -2, -4), (HALF + 1, 0, 4))  # flat bottom: it sits on the floor, it doesn't roll
    lid = new("HideBarrelLid", "HideBarrel", 0.5)  # the knocked-out lid leaning on the open end
    lid.obox((HALF - 0.8, 1.6, -(R + 1.0)), (0.25, 1.6, 1.6), 75, WOOD, S_stripe(WOOD, WOOD_DK, 0.5, "z"))


def export():
    meshes = []
    for n, o in enumerate(mc.OBJS):
        grid = mc.voxelize(o, n + 901)
        plain = {k for k, (pp, _) in grid.items() if not pp}
        cells = {k: col for k, (_, col) in grid.items()}
        meshes.append((o.name, mc.emit(cells, plain, o.v, o.skip_down)))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = sorted({col for _, qs in meshes for _, col in qs})
    index = {col: i for i, col in enumerate(colors)}
    cols, block = 16, 16
    rows = (len(colors) + cols - 1) // cols
    img = bpy.data.images.new("HideBarrelPalette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                q = (yy * cols * block + xx) * 4
                px[q:q + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("HideBarrelPalette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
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
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "hide_barrel.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "hide_barrel.glb"), export_format="GLB", export_yup=True)


if __name__ == "__main__":
    build()
    export()
