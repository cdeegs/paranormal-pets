"""Voxel-style art for the Paranormal Pets lighthouse tower (phase 1: tower only), same look as make_lamplighter.py / make_creatures.py.
Run: blender --background --factory-startup --python tools/blender/make_lighthouse.py -- <projectDir> [partsJson]
Input: lighthouse_parts.json (next to this script unless given) = every BasePart of Workspace.Map.House.Lighthouse as builder 80_house made it
       (name, shape, size, CFrame components, rgb, material, transparency), dumped from Studio. Each art piece is voxelized IN THAT PART'S OWN
       FRAME, so the art sits exactly on the collision part it replaces (the builder parts stay as invisible collision).
Outputs: art/blender/lighthouse.blend, art/glb/lighthouse.glb (all meshes), art/glb/lighthouse.json (per mesh: world center in Roblox studs,
         size, tris, the parts it replaces).
Style: chunky voxel cells, 3 tones per color + a little speckle, clapboard walls with real window cutouts, plank floors and ramps,
       shingle roofs, see-through balusters on the railings, black riveted lantern room, chunky stepped (voxel) cylinders.
Coordinates: Roblox (x right, y up, z), 1 unit = 1 stud. Mesh verts are relative to the mesh center; place each MeshPart at
       CFrame.new(center) * CFrame.Angles(0, math.pi, 0) in Studio (the 3D importer turns meshes half a turn, same as the creatures).
"""
import json
import math
import os
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROJECT = os.path.abspath(argv[0] if argv else ".")
PARTS_JSON = argv[1] if len(argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "lighthouse_parts.json")
ART = os.path.join(PROJECT, "art")
TRI_CAP = 19000


def hsh(*a):
    h = 2166136261
    for x in a:
        h = ((h ^ (int(x) & 0xffffffff)) * 16777619) & 0xffffffff
    h ^= h >> 13
    h = (h * 0x5bd1e995) & 0xffffffff
    return (h ^ (h >> 15)) / 0xffffffff


def tones(rgb):
    light = tuple(min(255, int(c * 1.12 + 18)) for c in rgb)
    dark = tuple(int(c * 0.72) for c in rgb)
    return [light, tuple(rgb), dark]


def darker(rgb, f=0.55):
    return tuple(int(c * f) for c in rgb)


WHITE = (205, 200, 190)
RAILW = (232, 228, 218)
BLACK = (40, 38, 48)


# ---------------------------------------------------------------- what each part becomes
# Returns (group, style, voxel target size per local axis) or None to keep the original part visible (lights, glass, hidden zones).
def classify_tower(p):
    n, y = p["name"], p["cf"][1]
    if p["material"] == "Neon" or p["transparency"] >= 0.99:
        return None
    if n.startswith(("LanternGlass", "S1Window", "S2Window", "Foundation", "HideZone")):
        return None
    if n.startswith(("Wall1", "DoorHeader1")):
        return "S1_Shell", "clap", (1.0, 0.25, 9)
    if n.startswith(("Wall2", "DoorHeader2")):
        return "S2_Shell", "clap", (1.0, 0.25, 9)
    if n.startswith("Balcony"):
        return "S1_Shell", "baluster", (0.4, 0.33, 9)
    if n.startswith("TerraceRail"):
        return "S2_Shell", "baluster", (0.4, 0.33, 9)
    if n.startswith("S1Frame"):
        return "S1_Shell", "frame", (0.2, 0.2, 9)
    if n.startswith("S2Frame"):
        return "S2_Shell", "frame", (0.2, 0.2, 9)
    if n.startswith("Slab2"):
        return "S2_Floor", "plank", (1.0, 1.0, 0.25)
    if n.startswith("Slab3"):
        return "S3_Floor", "plank", (1.0, 1.0, 0.25)
    if n.startswith(("Roof1", "DoorLintel")):
        return "Roof1", "shingle", (0.5, 0.5, 0.5)
    if n.startswith("Fascia3"):
        return "Roof2", "shingle", (0.5, 0.5, 0.5)
    if n.startswith("GalleryRail"):
        return "Lantern", "baluster", (0.4, 0.33, 9)
    if n.startswith(("LanternRoof", "LanternCap")):
        return "LanternRoof", "ringmetal", (0.5, 0.5, 0.5)
    if n.startswith(("Lantern", "Gallery", "Antenna", "LampPedestal")):
        return "Lantern", "metal", (0.5, 0.5, 0.5)
    if n.startswith("Ramp") and "Rail" in n:
        return "Ramps", "wood", (1.0, 0.3, 0.2)
    if n.startswith("Ramp"):
        return "Ramps", "rampplank", (0.5, 1.0, 0.25)
    story = 1 if y < 29.5 else (2 if y < 43.5 else 3)
    g = f"Props{story}"
    if n.startswith(("Barrel", "Oil")) and "Band" not in n:
        return g, "barrel", (0.33, 0.33, 0.33)
    if "Band" in n or n.startswith(("Stove", "Telescope3_Stand")):
        return g, "metal", (0.33, 0.25, 0.25)
    if n.startswith("Rug") or n.startswith("Coil"):
        return g, "rug", (1, 0.5, 0.5)
    if n.startswith("Crate"):
        return g, "crate", (0.4, 0.4, 0.4)
    if n.endswith("_Back"):
        return g, "panel", (0.25, 0.25, 0.3)  # bookshelf and closet backs: framed board panels, finished on both sides
    if n.startswith("Closet"):
        return g, "wood", (0.5, 0.5, 0.5)
    if "Canvas" in n:
        return g, "canvas", (0.25, 0.25, 9)
    if n.startswith("Bunk_Bed"):
        return g, "quilt", (0.5, 0.3, 0.5)
    return g, "wood", (0.25, 0.25, 0.25)


STORY2_DARK = {"H_S2_Shell", "H_S2_Floor", "H_Props2"}
WOOD_OLD = (128, 102, 76)    # weathered stilts, braces, pilings
WOOD_DECK = (150, 112, 74)   # docks, stairs, platform deck
# The rowboat: clinker-built blue hull with a white stripe, plank floor, wooden benches, oars in their oarlocks, a lantern post at the bow.
VAN_PARTS = {"Hull": "clinker", "Bow": "clinker", "Stripe": "flat", "Deck": "plank", "BowDeck": "plank", "Mast": "wood",
             "Bench_1": "wood", "Bench_2": "wood", "Oarlock_-1": "metal", "Oarlock_1": "metal", "Oar_-1": "wood", "Oar_1": "wood",
             "OarBlade_-1": "wood", "OarBlade_1": "wood"}


def classify(p):
    """(mesh group, style, voxel size per local axis, rgb override or None). Group prefix: H_ tower (Map.House.Lighthouse.Art),
    Y_ yard (Map.Yard.Art), V_ boat (Map.Yard.Van.Art, welded to the Hull). None keeps the original part visible."""
    path, n = p["path"], p["name"]
    if path.startswith("House.Lighthouse.LampRotor."):
        return None  # the spinning lamp stays the builder's own parts
    if path.startswith("House.Lighthouse."):
        c = classify_tower(p)
        return None if c is None else ("H_" + c[0], c[1], c[2], None)
    if path.startswith("Yard.Van."):
        if n.startswith(("RailA", "RailB", "RailStern")):
            return "V_Boat", "wood", (0.25, 0.3, 0.5), None  # low painted gunwale rails
        st = VAN_PARTS.get(n)
        if not st:
            return None
        vt = {"hullplank": (0.5, 0.25, 1.0), "plank": (1.0, 1.0, 0.25), "clinker": (0.5, 0.15, 0.5), "metal": (0.25, 0.25, 0.25)}.get(st, (0.25, 0.25, 0.25))
        return "V_Boat", st, vt, None
    if not path.startswith("Yard."):
        return None
    if p["transparency"] >= 0.99 or p["material"] == "Neon":
        return None
    if n == "Platform":
        return "Y_Platform", "plank", (0.4, 1.0, 0.25), WOOD_DECK
    if n.startswith("PlatformRail"):
        return "Y_PlatformRail", "baluster", (0.4, 0.33, 9), None
    if n.startswith(("Stilt", "InnerStilt")):
        return "Y_Stilts", "pile", (1.0, 0.5, 0.5), WOOD_OLD
    if n.startswith(("BeamHigh", "BeamLow", "BraceA", "BraceB")):
        return "Y_Braces", "wood", (0.3, 0.3, 1.0), darker(WOOD_OLD, 0.85)
    if n.startswith("Step"):
        return "Y_Stairs", "plank", (1.0, 0.5, 0.25), WOOD_DECK
    if n.startswith("StairRail"):
        return "Y_Stairs", "wood", (0.25, 0.3, 1.0), darker(WOOD_DECK, 0.8)
    if n.startswith("LampPole"):
        return "Y_Stairs", "metal", (0.25, 0.5, 0.25), None
    if n in ("Dock", "Bollard_D", "Coil_D") or n.startswith("DockPile"):
        g = "Y_Dock"
    elif n in ("StartDock", "StartPole", "Bollard_S", "Coil_S") or n.startswith("StartPile"):
        g = "Y_StartDock"
    else:
        return None
    if n in ("Dock", "StartDock"):
        return g, "plank", (1.0, 0.4, 0.25), WOOD_DECK
    if "Pile" in n:
        return g, "pile", (1.0, 0.4, 0.4), WOOD_OLD
    if n.startswith("Bollard"):
        return g, "metal", (0.25, 0.25, 0.25), None
    if n.startswith("Coil"):
        return g, "rug", (1, 0.25, 0.25), None
    return g, "metal", (0.25, 0.5, 0.25), None


def vertical(cx, cy, cz, height, dia):
    """A standing cylinder as a fake part (Roblox cylinders run along local X)."""
    return {"cf": [cx, cy, cz, 0, -1, 0, 1, 0, 0, 0, 0, 1], "size": [height, dia, dia], "shape": "Cylinder"}


def extras(parts):
    """Art-only dock dressing (no builder part behind it): mooring bollards and rope coils on the west side of each dock."""
    out = []
    for p in parts:
        if p["path"] in ("Yard.Dock", "Yard.StartDock"):
            x, y, z = p["cf"][0], p["cf"][1], p["cf"][2]
            top = y + p["size"][1] / 2
            tag = "D" if p["name"] == "Dock" else "S"
            for dz in (-6.2, 6.2):
                b = vertical(x - 5.6, top + 0.7, z + dz, 1.4, 1.1)
                b.update(name=f"Bollard_{tag}", path=f"Yard.Bollard_{tag}", rgb=[46, 44, 52], material="Metal", transparency=0)
                out.append(b)
            c = vertical(x - 5.2, top + 0.15, z + 1.5, 0.3, 2.4)
            c.update(name=f"Coil_{tag}", path=f"Yard.Coil_{tag}", rgb=[196, 166, 112], material="Fabric", transparency=0)
            out.append(c)
    return out


def trimmed(p):
    """The hull's and bow's tops sit just below the deck boards' tops: lower the art top 0.1 so the deck shows and never z-fights."""
    if p["path"] in ("Yard.Van.Hull", "Yard.Van.Bow"):
        q = dict(p)
        q["size"] = [p["size"][0], p["size"][1] - 0.1, p["size"][2]]
        cf = list(p["cf"])
        cf[0] -= cf[4] * 0.05
        cf[1] -= cf[7] * 0.05
        cf[2] -= cf[10] * 0.05
        q["cf"] = cf
        return q
    return p


# ---------------------------------------------------------------- voxelize one part in its own frame
def part_frame(p):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = p["cf"]

    def world(l):
        return (x + r00 * l[0] + r01 * l[1] + r02 * l[2], y + r10 * l[0] + r11 * l[1] + r12 * l[2], z + r20 * l[0] + r21 * l[1] + r22 * l[2])

    def local(w):
        d = (w[0] - x, w[1] - y, w[2] - z)
        return (r00 * d[0] + r10 * d[1] + r20 * d[2], r01 * d[0] + r11 * d[1] + r21 * d[2], r02 * d[0] + r12 * d[1] + r22 * d[2])

    return world, local


WINDOWS = []  # (local fn, half sizes) of every window pane: walls are cut where a pane is


def in_window(w):
    for local, hx, hy in WINDOWS:
        l = local(w)
        if abs(l[0]) < hx and abs(l[1]) < hy and abs(l[2]) < 2.5:
            return True
    return False


def voxel_part(p, style, vt, seed, rgb=None):
    s = p["size"]
    world, _ = part_frame(p)
    R = p["cf"][3:]
    up = max(range(3), key=lambda a: abs(R[3 + a]))  # the local axis that points (most) up in the world
    upsign = 1 if R[3 + up] > 0 else -1
    n = [max(1, round(s[a] / vt[a])) for a in range(3)]
    c = [s[a] / n[a] for a in range(3)]
    base = tuple(rgb or p["rgb"])
    if style in ("clap", "baluster", "frame") and sum(base) > 600:
        base = darker(base, 0.84)  # white paint: keep the light tone near the old wall color so lit rooms don't blow out
    T = tones(base)
    cells = {}
    cyl = p["shape"] == "Cylinder"
    for i in range(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                l = (-s[0] / 2 + (i + 0.5) * c[0], -s[1] / 2 + (j + 0.5) * c[1], -s[2] / 2 + (k + 0.5) * c[2])
                if cyl and (l[1] / (s[1] / 2)) ** 2 + (l[2] / (s[2] / 2)) ** 2 > 1.0:
                    continue
                w = world(l)
                col = None
                r = hsh(seed, i, j, k)
                if style == "clap":
                    if in_window(w):
                        continue
                    board = math.floor((w[1] + 0.001) / 1.0)
                    if (w[1] - board) < 0.25:
                        col = darker(base, 0.78)
                    else:
                        piece = math.floor((l[0] + s[0] / 2 + hsh(seed, board) * 4) / 4.0)
                        col = T[0] if hsh(seed, board, piece) < 0.5 else T[1]
                        if r < 0.04:
                            col = T[2]
                elif style == "baluster":
                    top = l[1] > s[1] / 2 - c[1]
                    bot = l[1] < -s[1] / 2 + c[1]
                    post = (i if s[0] >= s[2] else k) % 3 == 0  # posts along the rail's long side
                    if not (top or bot or post):
                        continue
                    col = T[0] if top else (T[1] if r > 0.1 else T[2])
                elif style == "frame":
                    inner = abs(l[0]) < s[0] / 2 - 0.5 and abs(l[1]) < s[1] / 2 - 0.5
                    mull = abs(l[0]) < 0.12 or abs(l[1]) < 0.12
                    if inner and not mull:
                        continue
                    col = T[0] if r > 0.08 else T[1]
                elif style in ("plank", "rampplank"):
                    # planks 1 stud wide: along world X for floors, across the ramp for ramps
                    if style == "plank":
                        across, along = w[2], w[0]
                    else:
                        across, along = l[2] + s[2] / 2, l[0] + 10
                    pl = math.floor(across / 1.0)
                    frac = across - pl
                    if upsign * l[up] < s[up] / 2 - c[up] * 0.99 and style == "plank":
                        # ceiling seen from the story below: dark beams every 4 studs across plain boards
                        col = darker(base, 0.5) if (w[0] % 4.0) < 0.8 else (T[1] if pl % 2 == 0 else T[2])
                    elif frac < 0.25:
                        col = darker(base, 0.6)
                    else:
                        piece = math.floor((along + hsh(seed, pl) * 6) / 6.0)
                        t = hsh(seed, pl, piece)
                        col = T[0] if t < 0.33 else (T[1] if t < 0.75 else T[2])
                elif style == "shingle":
                    row = math.floor((w[1] * 2 + math.hypot(w[0], w[2] - 215) * 2))
                    tile = math.floor((l[0] + (row % 2) * 0.5) / 1.0)
                    t = hsh(seed, row, tile)
                    col = T[0] if t < 0.2 else (T[1] if t < 0.9 else T[2])
                elif style == "pile":
                    ang = math.atan2(l[1], l[2])
                    stave = math.floor((ang / (2 * math.pi) + 0.5) * 8)
                    col = T[0] if stave % 2 == 0 else T[1]
                    if w[1] < -2.0:
                        col = (58, 74, 62) if stave % 2 == 0 else (46, 60, 52)  # wet, weedy below the waterline
                    elif r < 0.06:
                        col = T[2]
                elif style == "clinker":
                    # overlapping strakes: each 0.45-stud board has a dark shadow line along its lower edge; red antifouling below the waterline
                    board = math.floor((w[1] + 10) / 0.45)
                    lap = ((w[1] + 10) / 0.45) % 1.0 < 0.34
                    piece = math.floor((l[2] + s[2] / 2 + hsh(seed, board) * 6) / 6.0)
                    if w[1] < -2.05:
                        col = (128, 46, 40) if not lap else (92, 32, 28)
                    elif lap:
                        col = T[2]
                    else:
                        col = T[0] if hsh(seed, board, piece) < 0.5 else T[1]
                elif style == "hullplank":
                    board = math.floor((w[1] + 10) / 0.5)
                    piece = math.floor((l[2] + s[2] / 2 + hsh(seed, board) * 5) / 5.0)
                    col = T[0] if hsh(seed, board, piece) < 0.4 else T[1]
                    if board % 2 == 0 and hsh(seed, board, piece, 7) < 0.3:
                        col = T[2]
                elif style == "flat":
                    col = T[1] if r > 0.06 else T[0]
                elif style == "panel":
                    edge = abs(l[0]) > s[0] / 2 - 0.35 or abs(l[1]) > s[1] / 2 - 0.35
                    col = darker(base, 0.7) if edge else (T[0] if math.floor((l[0] + s[0] / 2) / 0.75) % 2 == 0 else T[1])
                elif style == "metal":
                    col = T[1] if r > 0.1 else (T[0] if r > 0.04 else T[2])
                elif style == "ringmetal":
                    rad = math.hypot(l[1], l[2])
                    col = T[1] if math.floor(rad / 1.0) % 2 == 0 else T[2]
                    if r < 0.03:
                        col = T[0]
                elif style == "barrel":
                    ang = math.atan2(l[1], l[2])
                    stave = math.floor((ang / (2 * math.pi) + 0.5) * 12)
                    col = T[0] if stave % 2 == 0 else T[1]
                    if r < 0.08:
                        col = T[2]
                elif style == "rug":
                    rad = math.hypot(l[1], l[2]) / (s[1] / 2)
                    col = T[0] if rad > 0.85 else (T[2] if 0.7 < rad <= 0.85 else T[1])
                elif style == "crate":
                    edges = sum(1 for a in range(3) if abs(l[a]) > s[a] / 2 - 0.45)
                    col = darker(base, 0.6) if edges >= 2 else (T[0] if math.floor((l[1] + s[1] / 2) / 0.8) % 2 == 0 else T[1])
                elif style == "canvas":
                    fy = (l[1] + s[1] / 2) / s[1]
                    hill = 0.35 + 0.12 * math.sin(l[0] * 1.3 + seed)
                    col = T[2] if fy < hill else (T[0] if fy > 0.7 else T[1])
                    if r < 0.05:
                        col = (255, 236, 170)
                elif style == "quilt":
                    col = T[0] if (i + k) % 2 == 0 else T[1]
                else:  # wood grain along the longest axis
                    long_axis = max(range(3), key=lambda a: s[a])
                    other = [a for a in range(3) if a != long_axis]
                    stripe = math.floor((l[other[0]] + l[other[1]] + 10) / 0.5)
                    col = T[1] if stripe % 3 else T[2]
                    if r < 0.08:
                        col = T[0]
                cells[(i, j, k)] = col
    return cells, n, c, world


DIRS = [((1, 0, 0), 0, 1), ((-1, 0, 0), 0, -1), ((0, 1, 0), 1, 1), ((0, -1, 0), 1, -1), ((0, 0, 1), 2, 1), ((0, 0, -1), 2, -1)]


def emit(cells, n, c, size, world, out):
    """Exposed faces, merged into runs of the same color along one tangent axis. Appends (4 world corners, rgb) to out."""
    for d, axis, sign in DIRS:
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


def to_blender(p):
    return (p[0], -p[2], p[1])


def main():
    parts = json.load(open(PARTS_JSON, encoding="utf8"))
    parts += extras(parts)
    for p in parts:
        if p["name"].startswith(("S1Window", "S2Window")):
            _, local = part_frame(p)
            WINDOWS.append((local, p["size"][0] / 2, p["size"][1] / 2))
    groups = {}
    for seed, p in enumerate(parts):
        cl = classify(p)
        if not cl:
            continue
        g, style, vt, rgb = cl
        if g in STORY2_DARK:
            rgb = darker(tuple(rgb or p["rgb"]), 0.82)  # story 2 sits right under the lantern and read washed out
        q = trimmed(p)
        cells, n, c, world = voxel_part(q, style, vt, seed + 101, rgb)
        quads = []
        emit(cells, n, c, q["size"], world, quads)
        groups.setdefault(g, []).append((p["path"], quads))
    # split groups over the triangle cap (whole parts stay together)
    meshes = []
    for g in sorted(groups):
        cur, tris, k = [], 0, 1
        for name, quads in groups[g]:
            if cur and tris + len(quads) * 2 > TRI_CAP:
                meshes.append((f"{g}_{k}", cur))
                cur, tris, k = [], 0, k + 1
            cur.append((name, quads))
            tris += len(quads) * 2
        meshes.append((f"{g}_{k}" if k > 1 else g, cur))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = sorted({col for _, plist in meshes for _, qs in plist for _, col in qs})
    index = {col: i for i, col in enumerate(colors)}
    cols, block = 8, 32
    rows = (len(colors) + cols - 1) // cols
    img = bpy.data.images.new("LighthousePalette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                o = (yy * cols * block + xx) * 4
                px[o:o + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("LighthousePalette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9

    info = {}
    for mname, plist in meshes:
        allq = [q for _, qs in plist for q in qs]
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
        name = mname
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
        ob.location = to_blender(center)
        bpy.context.scene.collection.objects.link(ob)
        info[name] = {"center": [round(x, 4) for x in center], "size": [round(hi[a] - lo[a], 4) for a in range(3)],
                      "tris": len(faces) * 2, "parts": [nm for nm, _ in plist],
                      "parent": {"H": "House.Lighthouse", "Y": "Yard", "V": "Yard.Van"}[mname[0]]}
    os.makedirs(os.path.join(ART, "blender"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "lighthouse.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "lighthouse.glb"), export_format="GLB", export_yup=True)
    with open(os.path.join(ART, "glb", "lighthouse.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    tot = 0
    for k, x in info.items():
        tot += x["tris"]
        print("MAKE", k, x["center"], x["size"], x["tris"], len(x["parts"]))
    print("MAKE total tris", tot, "meshes", len(info), "colors", len(colors))


main()
