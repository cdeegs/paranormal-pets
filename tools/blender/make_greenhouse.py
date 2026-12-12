"""Voxel art for map 3 "Overgrown Greenhouse", its lobby portal and the Gardener, same look as make_lighthouse.py / make_carnival.py.
Run: blender --background --factory-startup --python tools/blender/make_greenhouse.py -- <projectDir> [partsCsv]
Input: greenhouse_parts.csv (next to this script unless given) = every visible, solid, non-Neon block of Workspace.Map3.Greenhouse,
       Workspace.Map3.LobbyPortal and ServerStorage.Monsters.Gardener as GreenhouseArt_module.luau built them, dumped from Studio:
       root (G map, P portal, M monster), folder, name, position, size, orientation (degrees, Roblox ToOrientation), hex colour,
       material (first two letters), and for the monster the limb the piece is welded to.
       Each art piece is voxelized IN THAT PART'S OWN FRAME, so the art sits exactly on the part it replaces. In Studio the parts
       stay as invisible collision (map, portal) or as the invisible rig (monster); glass, vines and glowing pieces stay parts.
Outputs (under <projectDir>/art):
  blender/greenhouse/greenhouse.blend, greenhouse_portal.blend, gardener.blend   edit these
  glb/greenhouse/greenhouse.glb, greenhouse_portal.glb, gardener.glb             upload these (Studio 3D Importer or Open Cloud)
  glb/greenhouse/greenhouse.json   per mesh: root, center + size in studs (relative to that root's origin), tris, limb (monster)
Style: 1-stud cells (0.5 on the Gardener), 3 tones per colour + speckle, ragged hedge tops with a few flowers, brick-and-moss stone,
       planked wood, iron with a little rust. One shared palette texture per file (32 px blocks, Closest filtering).
Coordinates: Roblox (x right, y up, z), 1 unit = 1 stud. Mesh verts are relative to the mesh center; place each MeshPart at
       CFrame.new(origin + center) * CFrame.Angles(0, math.pi, 0) in Studio (the importer turns meshes half a turn).
"""
import json
import math
import os
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROJECT = os.path.abspath(argv[0] if argv else ".")
PARTS_CSV = argv[1] if len(argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "greenhouse_parts.csv")
ART = os.path.join(PROJECT, "art")
TRI_CAP = 19000
ORIGIN = {"G": (3000.0, 0.0, 0.0), "P": (1542.0, 0.0, 84.0), "M": (0.0, 0.0, 0.0)}
FILES = {"G": "greenhouse", "P": "greenhouse_portal", "M": "gardener"}
CELL = {"G": 1.0, "P": 1.0, "M": 0.5}

FLOWERS = [(232, 122, 160), (240, 240, 224), (240, 208, 96), (176, 140, 232)]
MOSS = (70, 104, 84)
RUST = (104, 62, 44)


def hsh(*a):
    h = 2166136261
    for x in a:
        h = ((h ^ (int(x) & 0xffffffff)) * 16777619) & 0xffffffff
    h ^= h >> 13
    h = (h * 0x5bd1e995) & 0xffffffff
    return (h ^ (h >> 15)) / 0xffffffff


def tones(rgb):
    light = tuple(min(255, int(c * 1.12 + 14)) for c in rgb)
    dark = tuple(int(c * 0.74) for c in rgb)
    return [light, tuple(rgb), dark]


def read_parts():
    parts = []
    with open(PARTS_CSV, encoding="utf8") as fh:
        for i, line in enumerate(fh):
            f = line.rstrip("\n").split(",")
            if len(f) < 14:
                continue
            hx = f[12]
            parts.append({
                "seed": i + 1, "root": f[0], "folder": f[1], "name": f[2],
                "pos": tuple(float(x) for x in f[3:6]), "size": tuple(float(x) for x in f[6:9]),
                "rot": tuple(math.radians(float(x)) for x in f[9:12]),
                "rgb": (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16)), "mat": f[13], "weld": f[14] if len(f) > 14 else "",
            })
    return parts


def frame(p):
    """Roblox CFrame.fromOrientation(rx, ry, rz) = Ry * Rx * Rz. Returns world(local point) -> world point."""
    rx, ry, rz = p["rot"]
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    m = [
        [cy * cz + sy * sx * sz, -cy * sz + sy * sx * cz, sy * cx],
        [cx * sz, cx * cz, -sx],
        [-sy * cz + cy * sx * sz, sy * sz + cy * sx * cz, cy * cx],
    ]
    o = p["pos"]

    def world(q):
        return [m[r][0] * q[0] + m[r][1] * q[1] + m[r][2] * q[2] + o[r] for r in range(3)]
    return world


def kind(p):
    n, mat = p["name"], p["mat"]
    if mat == "Gr":
        return "leaf"
    if mat == "Me":
        return "iron"
    if n.startswith(("Trunk", "Root", "Cart", "Soil")):
        return "wood"
    if p["root"] == "M":
        return "cloth"
    if n in ("Floor", "Tile", "Path", "Step"):
        return "floor"
    if n == "LilyPad":
        return "leaf"
    return "stone"


def voxel_part(p):
    """Returns (cells {(i, j, k): rgb}, n, cell size per axis)."""
    cell = CELL[p["root"]]
    size = p["size"]
    n = [max(1, int(round(s / cell))) for s in size]
    c = [size[a] / n[a] for a in range(3)]
    k = kind(p)
    t = tones(p["rgb"])
    seed = p["seed"]
    name = p["name"]
    ragged = k == "leaf" and name in ("Hedge", "Canopy", "Bush") and n[1] >= 2
    long_axis = 0 if size[0] >= size[2] else 2
    cells = {}
    for i in range(n[0]):
        for j in range(n[1]):
            for kk in range(n[2]):
                h = hsh(seed, i, j, kk)
                h2 = hsh(seed + 7919, i, j, kk)
                edge = (i in (0, n[0] - 1)) + (kk in (0, n[2] - 1)) + (j in (0, n[1] - 1))
                if ragged and j == n[1] - 1 and h2 < 0.28:
                    continue  # a ragged top
                if name == "Canopy" and edge >= 3:
                    continue  # knock the corners off the tree's leaf clumps
                if k == "leaf":
                    col = t[0] if h < 0.22 else (t[2] if h > 0.72 else t[1])
                    if name in ("Hedge", "Bush") and edge >= 1 and h2 > 0.965:
                        col = FLOWERS[int(h * 1000) % len(FLOWERS)]
                elif k == "iron":
                    col = t[2] if h < 0.14 else (RUST if h > 0.955 else t[1])
                elif k == "wood":
                    plank = (i if long_axis == 2 else kk) + (j if name in ("Trunk", "CartSide") else 0)
                    base = t[1] if plank % 2 == 0 else t[2]
                    col = t[0] if h < 0.1 else base
                elif k == "floor":
                    col = t[0] if h < 0.16 else (t[2] if h > 0.8 else t[1])
                elif k == "cloth":
                    col = t[0] if h < 0.1 else (t[2] if h > 0.88 else t[1])
                else:  # stone: bricks with dark joints, a little moss low down and on top
                    joint = (j % 2 == 0 and (i + kk) % 4 == 0) or (j % 2 == 1 and (i + kk) % 4 == 2)
                    col = t[2] if (joint or h > 0.86) else (t[0] if h < 0.14 else t[1])
                    if p["root"] != "M" and h2 > 0.93 and (j == n[1] - 1 or j == 0):
                        col = MOSS
                cells[(i, j, kk)] = col
    return cells, n, c


DIRS = [((1, 0, 0), 0, 1), ((-1, 0, 0), 0, -1), ((0, 1, 0), 1, 1), ((0, -1, 0), 1, -1), ((0, 0, 1), 2, 1), ((0, 0, -1), 2, -1)]


def emit(cells, c, size, world, out, skip_down):
    """Exposed faces, merged into runs of the same colour along one tangent axis. Appends (4 world corners, rgb) to out."""
    for d, axis, sign in DIRS:
        if skip_down and axis == 1 and sign < 0:
            continue  # nobody sees under a thing that lies on the floor
        t1, t2 = (axis + 1) % 3, (axis + 2) % 3
        exposed = [(key, col) for key, col in cells.items() if (key[0] + d[0], key[1] + d[1], key[2] + d[2]) not in cells]
        best = None
        for ma, oa in ((t1, t2), (t2, t1)):
            rows = {}
            for key, col in exposed:
                rows.setdefault((key[axis], key[oa], col), []).append(key[ma])
            cnt = 0
            for idx in rows.values():
                idx.sort()
                cnt += 1 + sum(1 for a, b in zip(idx, idx[1:]) if b != a + 1)
            if best is None or cnt < best[0]:
                best = (cnt, ma, oa, rows)
        _, ma, oa, rows = best
        for (ai, oi, col), idx in rows.items():
            idx.sort()
            start = prev = idx[0]
            runs = []
            for x in idx[1:]:
                if x == prev + 1:
                    prev = x
                    continue
                runs.append((start, prev))
                start = prev = x
            runs.append((start, prev))
            for a0, a1 in runs:
                lo = [0.0, 0.0, 0.0]
                hi = [0.0, 0.0, 0.0]
                lo[axis] = hi[axis] = -size[axis] / 2 + (ai + (1 if sign > 0 else 0)) * c[axis]
                lo[ma], hi[ma] = -size[ma] / 2 + a0 * c[ma], -size[ma] / 2 + (a1 + 1) * c[ma]
                lo[oa], hi[oa] = -size[oa] / 2 + oi * c[oa], -size[oa] / 2 + (oi + 1) * c[oa]
                quad = []
                for du, dw in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    q = [0.0, 0.0, 0.0]
                    q[axis] = lo[axis]
                    q[t1] = (lo[t1], hi[t1])[du]
                    q[t2] = (lo[t2], hi[t2])[dw]
                    quad.append(world(q))
                if sign < 0:
                    quad.reverse()
                out.append((quad, col))


def group_of(p):
    n = p["name"]
    if p["root"] == "M":
        return p["weld"] or n  # one mesh per limb of the rig
    if p["root"] == "P":
        return "Portal"
    if n in ("Trunk", "Root", "Canopy"):
        return "Tree"
    if n.startswith(("Fence", "Gate")):
        return "Fence"
    if n.startswith("Cart"):
        return "Cart"
    return p["folder"]


def to_blender(p):
    return (p[0], -p[2], p[1])


def build_file(root, parts, info):
    groups = {}
    for p in parts:
        if p["root"] != root or p["name"] == "PortalSign":
            continue
        cells, n, c = voxel_part(p)
        if not cells:
            continue
        quads = []
        on_floor = root != "M" and p["rot"] == (0.0, 0.0, 0.0) and p["pos"][1] - p["size"][1] / 2 < 0.35
        emit(cells, c, p["size"], frame(p), quads, on_floor)
        groups.setdefault(group_of(p), []).append((p["pos"][0], quads))
    meshes = []
    for g in sorted(groups):
        plist = sorted(groups[g], key=lambda e: e[0]) if root == "G" else groups[g]  # west to east, so a split is two neat halves
        cur, tris, k = [], 0, 1
        for _, quads in plist:
            if cur and tris + len(quads) * 2 > TRI_CAP:
                meshes.append((f"{g}_{k}", cur))
                cur, tris, k = [], 0, k + 1
            cur.extend(quads)
            tris += len(quads) * 2
        meshes.append((f"{g}_{k}" if k > 1 else g, cur))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = sorted({col for _, qs in meshes for _, col in qs})
    index = {col: i for i, col in enumerate(colors)}
    cols, block = 8, 32
    rows = (len(colors) + cols - 1) // cols
    pal = f"{FILES[root].title().replace('_', '')}Palette"
    img = bpy.data.images.new(pal, width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                o = (yy * cols * block + xx) * 4
                px[o:o + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new(pal)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9

    origin = ORIGIN[root]
    prefix = {"G": "GH_", "P": "GHPortal_", "M": "Gardener_"}[root]
    for mname, allq in meshes:
        pts = [v for quad, _ in allq for v in quad]
        lo = [min(pt[a] for pt in pts) for a in range(3)]
        hi = [max(pt[a] for pt in pts) for a in range(3)]
        center = [(lo[a] + hi[a]) / 2 for a in range(3)]
        verts, faces, uvs = [], [], []
        for quad, col in allq:
            i = index[col]
            u = ((i % cols + 0.5) / cols, (i // cols + 0.5) / rows)
            b = len(verts)
            for v in quad:
                verts.append(to_blender([v[a] - center[a] for a in range(3)]))
            faces.append((b, b + 1, b + 2, b + 3))
            uvs.append(u)
        name = prefix + mname
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        me.validate()
        uvl = me.uv_layers.new(name="UVMap")
        for f, u in zip(me.polygons, uvs):
            for li in f.loop_indices:
                uvl.data[li].uv = u
        me.materials.append(mat)
        me.update()
        ob = bpy.data.objects.new(name, me)
        ob.location = to_blender([center[a] - origin[a] for a in range(3)])
        bpy.context.scene.collection.objects.link(ob)
        info[name] = {"root": root, "center": [round(center[a] - origin[a], 4) for a in range(3)],
                      "size": [round(hi[a] - lo[a], 4) for a in range(3)], "tris": len(faces) * 2}
        if root == "M":
            info[name]["limb"] = mname
    os.makedirs(os.path.join(ART, "blender", "greenhouse"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb", "greenhouse"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "greenhouse", FILES[root] + ".blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "greenhouse", FILES[root] + ".glb"), export_format="GLB", export_yup=True)
    return len(colors)


def main():
    parts = read_parts()
    info = {}
    for root in ("G", "P", "M"):
        ncol = build_file(root, parts, info)
        print("MAKE file", FILES[root], "colors", ncol)
    with open(os.path.join(ART, "glb", "greenhouse", "greenhouse.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    tot = 0
    for k, x in info.items():
        tot += x["tris"]
        print("MAKE", k, x["center"], x["size"], x["tris"])
    print("MAKE total tris", tot, "meshes", len(info))


main()
