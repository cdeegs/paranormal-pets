"""The Moonlight Carnival portal for the cemetery lobby: a candy-striped carnival arch with a bulb marquee, a "MOONLIGHT CARNIVAL" sign and a
purple swirl, same voxel engine and look as make_carnival.py (imported from it).
Run: blender --background --factory-startup --python tools/blender/make_carnival_portal.py -- <projectDir>
Out: art/blender/carnival/carnival_portal.blend, art/glb/carnival/carnival_portal.glb + carnival_portal.json
Coordinates: Roblox studs relative to the portal centre (ground y 0); the arch faces -Z (toward the lobby spawn). Studio puts the centre at
lobby (46, 0, 70) = world (1546, 0, 70): east of the lighthouse gate, in the clear patch between the graves and the trees.
The gameplay parts (PortalTrigger 18 x 20 x 0.8 at (0, 11, 0), the PortalSign with the live lock text, invisible collision) are made by
make_carnival_portal_studio.py's install script, not here.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402

import make_carnival as mc  # noqa: E402  (the engine; its main() only runs as a script)

ART = mc.ART
OBJS = []


def new(name, v):
    o = mc.Obj(name, "Portal", v)
    OBJS.append(o)
    return o


def build():
    a = new("CarnivalPortal_Arch", 0.5)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 9, sx * 13))
        a.box((x0, 0, -3.5), (x1, 1, 3.5), mc.STONE, "speck")  # plinth
        p0, p1 = sorted((sx * 9, sx * 12))
        a.box((p0, 1, -2), (p1, 22, 2), mc.CREAM, mc.S_stripe(mc.RED, mc.CREAM, 2, "y"))  # candy-striped pillar
        cx = sx * 10.5
        a.cyl((cx, 0, 0), 2.2, 22, 23, mc.GOLD, "speck")
        a.cone(cx, 0, 23, 28, 2.2, 0.3, mc.RED, mc.S_ang(mc.RED, mc.CREAM, cx, 0, 8))
        a.cyl((cx, 0, 0), 2.4, 1, 2, mc.GOLD, "flat")
    a.box((-12, 21, -2), (12, 23, 2), mc.DKPURPLE, "speck")  # lintel
    a.cyl((0, 22, 0), 12, -2, 2, mc.PURPLE, "speck", axis="z", rin=10, ang=(0, 180))  # round marquee
    a.box((-10.5, 24.5, -2.6), (10.5, 32.5, -2.0), mc.DKPURPLE, "speck")  # sign board
    a.box((-10.5, 24.5, -2.0), (10.5, 25, 1.5), mc.GOLD, "flat")
    a.box((-10.5, 32.5, -2.6), (10.5, 33, 1.5), mc.GOLD, "flat")

    g = new("CarnivalPortal_Bulbs", 0.25)
    for k in range(13):
        ang = math.radians(k * 15)
        g.ell((11 * math.cos(ang), 22 + 11 * math.sin(ang), -2.3), (0.45, 0.45, 0.35), mc.G_WARM, "glow")
    for x in (-9.5, -6.5, -3.5, -0.5, 2.5, 5.5, 8.5):
        g.ell((x + 0.5, 33.3, -2.0), (0.4, 0.4, 0.4), mc.G_WARM, "glow")
    for sx in (-1, 1):
        g.ell((sx * 10.5, 28.8, 0), (0.7, 0.7, 0.7), mc.G_PURPLE, "glow")
        for y in (4, 8, 12, 16, 20):
            g.ell((sx * 10.5, y, -2.3), (0.4, 0.4, 0.35), mc.G_WARM, "glow")

    t = new("CarnivalPortal_Text", 0.25)
    mc.text(t, "MOONLIGHT", 0, 31.75, -2.9, -2.6, 0.35, mc.G_TEAL)
    mc.text(t, "CARNIVAL", 0, 28.5, -2.9, -2.6, 0.35, mc.G_PURPLE)
    for p in t.prims:  # mc.text writes for a sign read from +Z; this one is read from -Z (the spawn side): mirror x
        p["lo"], p["hi"] = [-p["hi"][0], p["lo"][1], p["lo"][2]], [-p["lo"][0], p["hi"][1], p["hi"][2]]

    sw = new("CarnivalPortal_Swirl", 0.5)
    v = 0.5
    for i in range(int(-9 / v), int(9 / v)):
        for j in range(int(1 / v), int(21 / v)):
            x, y = (i + 0.5) * v, (j + 0.5) * v
            dx, dy = x, y - 11
            r = math.hypot(dx / 9, dy / 10)
            if r > 1.0:
                continue
            ang = math.atan2(dy, dx)
            arm = ((ang + r * 5.5) % (2 * math.pi / 3)) / (2 * math.pi / 3)
            if arm < 0.28 or r > 0.93:
                sw.box((x - 0.24, y - 0.24, -0.99), (x + 0.24, y + 0.24, -0.51), mc.G_PURPLE, "glow")

    d = new("CarnivalPortal_Decor", 0.5)
    for sx in (-1, 1):  # striped barrels with a crate, either side
        bx = sx * 16
        d.cyl((bx, 0, -1), 1.6, 0, 3.5, mc.RED, mc.S_stripe(mc.RED, mc.CREAM, 1.0, "y"))
        d.box((bx - 1.5 + sx * 2.5, 0, 0.5), (bx + 1.5 + sx * 2.5, 2.5, 3.5), mc.WOOD, mc.S_crate(mc.WOOD))
    d.box((-3, 0, -6.5), (3, 0.5, -4.0), mc.RED, "speck")  # welcome mat
    d.box((-2.5, 0.5, -6.0), (2.5, 0.75, -4.5), mc.GOLD, "flat")

    for nm, (x, z) in (("Anchor_A", (-20, -8)), ("Anchor_B", (20, 8))):
        an = mc.Obj(nm, "Anchors", 1.0)
        an.box((x, 0, z), (x + 1, 1, z + 1), (255, 0, 255), "flat")
        OBJS.append(an)


def export():
    meshes = []
    for n, o in enumerate(OBJS):
        grid = mc.voxelize(o, n + 501)
        plain = {k for k, (pp, _) in grid.items() if not pp}
        by_part = {}
        for key, (part, col) in grid.items():
            by_part.setdefault(part, {})[key] = col
        for part in sorted(by_part):
            cells = by_part[part]
            quads = mc.emit(cells, set(cells) if part else plain, o.v)
            base = o.name + ("_" + part if part else "")  # glow parts: <Obj>_Glow_<hex> (Neon in Studio)
            meshes.append((base, o, part, quads))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = sorted({col for _, _, part, qs in meshes if not part for _, col in qs})
    index = {col: i for i, col in enumerate(colors)}
    cols, block = 16, 16
    rows = max(1, (len(colors) + cols - 1) // cols)
    img = bpy.data.images.new("PortalPalette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                o = (yy * cols * block + xx) * 4
                px[o:o + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("PortalPalette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    glow_mats = {}
    info = {}
    for name, o, part, quads in meshes:
        pts = [p for quad, _ in quads for p in quad]
        lo = [min(pt[a] for pt in pts) for a in range(3)]
        hi = [max(pt[a] for pt in pts) for a in range(3)]
        center = [(lo[a] + hi[a]) / 2 for a in range(3)]
        verts, faces, uvs = [], [], []
        for quad, col in quads:
            if part:
                u = (0.5, 0.5)
            else:
                i = index[col]
                u = ((i % cols + 0.5) / cols, (i // cols + 0.5) / rows)
            b = len(verts)
            for p in quad:
                verts.append((p[0] - center[0], -(p[2] - center[2]), p[1] - center[1]))
            faces.append((b, b + 1, b + 2, b + 3))
            uvs.append(u)
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        me.validate()
        uvl = me.uv_layers.new(name="UVMap")
        for f, u in zip(me.polygons, uvs):
            for li in f.loop_indices:
                uvl.data[li].uv = u
        if part:
            if part not in glow_mats:
                rgb = tuple(int(part[5:][k:k + 2], 16) / 255 for k in (0, 2, 4))
                gm = bpy.data.materials.new(part)
                gm.use_nodes = True
                bb = gm.node_tree.nodes.get("Principled BSDF")
                bb.inputs["Base Color"].default_value = (*rgb, 1)
                bb.inputs["Emission Color"].default_value = (*rgb, 1)
                bb.inputs["Emission Strength"].default_value = 2.0
                glow_mats[part] = gm
            me.materials.append(glow_mats[part])
        else:
            me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        ob.location = (center[0], -center[2], center[1])
        bpy.context.scene.collection.objects.link(ob)
        ent = {"center": [round(c, 4) for c in center], "size": [round(hi[a] - lo[a], 4) for a in range(3)], "tris": len(faces) * 2}
        if part:
            ent["glow"] = part[5:]
        info[name] = ent
    outb = os.path.join(ART, "blender", "carnival")
    outg = os.path.join(ART, "glb", "carnival")
    os.makedirs(outb, exist_ok=True)
    os.makedirs(outg, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(outb, "carnival_portal.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(outg, "carnival_portal.glb"), export_format="GLB", export_yup=True)
    json.dump({"meshes": info}, open(os.path.join(outg, "carnival_portal.json"), "w"), indent=1)
    for k, x in info.items():
        print("MAKE", k, x["center"], x["size"], x["tris"])
    print("MAKE total tris", sum(x["tris"] for x in info.values()), "meshes", len(info))


build()
export()
