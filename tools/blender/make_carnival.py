"""Map 2 "Moonlight Carnival" for Paranormal Pets: a closed-down night carnival, chunky voxel art, same look as make_lighthouse.py.
Run: blender --background --factory-startup --python tools/blender/make_carnival.py -- <projectDir>
Outputs (under <projectDir>/art):
  blender/carnival/carnival.blend   every mesh, one collection per area (Grounds, Station, Train, Gate, Fence, Midway, Lights,
                                    Carousel, FerrisWheel, BigTop, Funhouse, Props) so each piece can be edited on its own
  glb/carnival/carnival.glb         everything, for Studio's 3D Importer
  glb/carnival/<area>.glb           one file per area
  glb/carnival/carnival.json        per mesh: area, center + size in Roblox studs, tris, and for moving pieces the pivot/axis
Unlike the lighthouse (voxelized from builder parts) this map is authored here: each object is a list of primitives (box, cylinder or
tube with optional angle range, cone, capsule segment, ramp, ellipsoid) voxelized at the object's cell size. Later primitives win;
a primitive with color None carves cells away (doors, windows, maze gaps).
Style: chunky voxel cells, 3 tones per color + a little speckle, stripes/planks/checkers painted per cell, one shared palette texture
(16 x 16 px blocks, Closest filtering). Meshes named <Object>_Glow_<hex> are meant to be Neon in Studio (one color each).
Coordinates: Roblox (x right, y up, z), 1 unit = 1 stud, ground top y = 0, map spans x,z in -150..150. North (back) = -Z.
  Station + train (spawn / bank) south at z ~ +120, gate arch z = 88, midway z 16..88, carousel plaza at 0,0,
  Ferris wheel west (-85, -15), big top east (85, -20), funhouse north (0, -95), loop path around the edge.
Mesh verts are relative to the mesh center; place each MeshPart at CFrame.new(center) * CFrame.Angles(0, math.pi, 0) in Studio
(the importer turns meshes half a turn, same as the lighthouse and creatures).
Scale notes: dog ~3-4 studs; every doorway the Ringmaster (10.3 tall) uses is >= 12 high; tent ring catwalk has >= 12.5 headroom;
the upper tent catwalks and the gondolas are dog-only (too low for him on purpose).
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


def vary(rgb, r, lo=0.05, hi=0.12):
    T = tones(rgb)
    return T[0] if r < lo else (T[2] if r < hi else T[1])


def hexof(rgb):
    return "%02x%02x%02x" % rgb


# ---------------------------------------------------------------- palette
IRON = (42, 40, 50)
RUST = (112, 62, 40)
WOOD = (122, 92, 64)
WOOD_DK = (84, 62, 46)
DECK = (140, 106, 72)
STONE = (98, 94, 92)
CREAM = (214, 202, 170)
RED = (156, 36, 44)
DKRED = (104, 26, 34)
PURPLE = (86, 52, 112)
DKPURPLE = (52, 34, 70)
TEAL = (38, 100, 104)
MUSTARD = (190, 150, 52)
GOLD = (206, 160, 62)
PINK = (214, 120, 160)
MINT = (130, 196, 170)
LAV = (164, 140, 206)
GHOST = (212, 214, 222)
BLACK = (30, 28, 36)
GLASS = (64, 70, 84)
MIRROR = (150, 178, 198)
GREEN_GLASS = (60, 120, 80)
YELLOW = (226, 196, 70)
ORANGE = (214, 110, 40)
TAN = (176, 140, 92)
SAWDUST = (134, 104, 70)
DEADBULB = (74, 74, 82)

G_WARM = (255, 210, 90)
G_RED = (255, 74, 74)
G_TEAL = (90, 255, 210)
G_MOON = (207, 232, 255)
G_GREEN = (160, 255, 96)
G_PURPLE = (176, 106, 255)
G_LAMP = (255, 200, 80)


# ---------------------------------------------------------------- shades (callables get x, y, z, r, lo, hi -> rgb)
def S_stripe(col, col2, w, mode="xz", off=0.0):
    def f(x, y, z, r, lo, hi):
        t = {"x": x, "y": y, "z": z, "xz": x + z, "xy": x + y, "zy": z + y, "xmz": x - z}[mode]
        return vary(col if math.floor((t + off) / w) % 2 == 0 else col2, r)
    return f


def S_ang(col, col2, cx, cz, n, axis="y", cy=0.0):
    def f(x, y, z, r, lo, hi):
        if axis == "y":
            a = math.atan2(z - cz, x - cx)
        elif axis == "z":
            a = math.atan2(y - cy, x - cx)
        else:
            a = math.atan2(y - cy, z - cz)
        k = math.floor((a / (2 * math.pi) + 0.5) * n)
        return vary(col if k % 2 == 0 else col2, r)
    return f


def S_checker(col, col2, w):
    def f(x, y, z, r, lo, hi):
        k = math.floor(x / w) + math.floor(z / w) + math.floor(y / w)
        return vary(col if k % 2 == 0 else col2, r, 0.03, 0.06)
    return f


def S_plank(col, axis):
    """Boards 1 stud wide running along axis ('x' or 'z'), dark gaps between, staggered butt joints."""
    T = tones(col)

    def f(x, y, z, r, lo, hi):
        across, along = (z, x) if axis == "x" else (x, z)
        pl = math.floor(across)
        if across - pl < 0.25:
            return darker(col, 0.62)
        piece = math.floor((along + hsh(pl) * 6) / 6.0)
        t = hsh(pl, piece)
        return T[0] if t < 0.3 else (T[1] if t < 0.75 else T[2])
    return f


def S_crate(col):
    T = tones(col)

    def f(x, y, z, r, lo, hi):
        e = sum(1 for a, b, c in ((x, lo[0], hi[0]), (y, lo[1], hi[1]), (z, lo[2], hi[2])) if c - a < 0.5 or a - b < 0.5)
        if e >= 2:
            return darker(col, 0.6)
        return T[0] if math.floor(y / 0.8) % 2 == 0 else T[1]
    return f


def S_rust_block(col):
    """Rust patches without per-cell speckle (long runs merge: fences stay cheap)."""
    def f(x, y, z, r, lo, hi):
        n = hsh(math.floor(x / 3), math.floor(y / 3), math.floor(z / 3))
        return tones(RUST)[1] if n < 0.14 else (tones(col)[2] if n < 0.3 else col)
    return f


def S_rust(col):
    def f(x, y, z, r, lo, hi):
        n = hsh(math.floor(x / 2), math.floor(y / 2), math.floor(z / 2))
        if n < 0.16:
            return vary(RUST, r)
        return vary(col, r)
    return f


# ---------------------------------------------------------------- objects and primitives
class Obj:
    def __init__(self, name, section, v, skip_down=False, meta=None):
        self.name, self.section, self.v, self.skip_down = name, section, v, skip_down
        self.meta = meta or {}
        self.prims = []

    def add(self, p, col, shade, part):
        p.update(col=col, shade=shade, part=("Glow_" + hexof(col)) if shade == "glow" else part)
        self.prims.append(p)

    def box(self, lo, hi, col, shade="auto", part=""):
        lo, hi = [min(lo[a], hi[a]) for a in range(3)], [max(lo[a], hi[a]) for a in range(3)]
        self.add({"kind": "box", "lo": lo, "hi": hi}, col, shade, part)

    def obox(self, c, half, yaw, col, shade="auto", part=""):
        self.add({"kind": "obox", "c": c, "s": half, "yaw": yaw}, col, shade, part)

    def ell(self, c, r, col, shade="auto", part="", yaw=0.0):
        self.add({"kind": "ell", "c": c, "s": r, "yaw": yaw}, col, shade, part)

    def cyl(self, c, r, a0, a1, col, shade="auto", part="", axis="y", rin=0.0, ang=None):
        self.add({"kind": "cyl", "c": c, "r": r, "rin": rin, "a0": min(a0, a1), "a1": max(a0, a1), "axis": axis, "ang": ang},
                 col, shade, part)

    def cone(self, cx, cz, y0, y1, r0, r1, col, shade="auto", part="", thick=None):
        self.add({"kind": "cone", "cx": cx, "cz": cz, "y0": y0, "y1": y1, "r0": r0, "r1": r1, "thick": thick}, col, shade, part)

    def seg(self, a, b, r, col, shade="auto", part=""):
        self.add({"kind": "seg", "a": a, "b": b, "r": r}, col, shade, part)

    def ramp(self, lo, hi, axis, ya, yb, col, shade="auto", part="", thick=0.75):
        """Sloped slab over the x/z footprint lo..hi: top height ya at the low end of axis, yb at the high end."""
        self.add({"kind": "ramp", "lo": lo, "hi": hi, "axis": axis, "ya": ya, "yb": yb, "thick": thick}, col, shade, part)

    def carve(self, lo, hi):
        self.box(lo, hi, None)


def bbox(p):
    k = p["kind"]
    if k == "box":
        return p["lo"], p["hi"]
    if k in ("obox", "ell"):
        c, s = p["c"], p["s"]
        rad = math.hypot(s[0], s[2]) if p["yaw"] else max(s[0], s[2])
        rx = rad if p["yaw"] else s[0]
        rz = rad if p["yaw"] else s[2]
        return (c[0] - rx, c[1] - s[1], c[2] - rz), (c[0] + rx, c[1] + s[1], c[2] + rz)
    if k == "cyl":
        c, r, ax = p["c"], p["r"], "xyz".index(p["axis"])
        lo = [c[0] - r, c[1] - r, c[2] - r]
        hi = [c[0] + r, c[1] + r, c[2] + r]
        lo[ax], hi[ax] = p["a0"], p["a1"]
        return lo, hi
    if k == "cone":
        r = max(p["r0"], p["r1"])
        return (p["cx"] - r, p["y0"], p["cz"] - r), (p["cx"] + r, p["y1"], p["cz"] + r)
    if k == "seg":
        a, b, r = p["a"], p["b"], p["r"]
        return [min(a[i], b[i]) - r for i in range(3)], [max(a[i], b[i]) + r for i in range(3)]
    if k == "ramp":
        lo, hi = p["lo"], p["hi"]
        return (lo[0], min(p["ya"], p["yb"]) - p["thick"], lo[2]), (hi[0], max(p["ya"], p["yb"]), hi[2])
    raise ValueError(k)


def inside(p, x, y, z):
    k = p["kind"]
    if k == "box":
        lo, hi = p["lo"], p["hi"]
        return lo[0] <= x <= hi[0] and lo[1] <= y <= hi[1] and lo[2] <= z <= hi[2]
    if k in ("obox", "ell"):
        c, s = p["c"], p["s"]
        dx, dy, dz = x - c[0], y - c[1], z - c[2]
        if p["yaw"]:
            ca, sa = math.cos(p["yaw"]), math.sin(p["yaw"])
            dx, dz = ca * dx + sa * dz, -sa * dx + ca * dz
        if k == "obox":
            return abs(dx) <= s[0] and abs(dy) <= s[1] and abs(dz) <= s[2]
        return (dx / s[0]) ** 2 + (dy / s[1]) ** 2 + (dz / s[2]) ** 2 <= 1.0
    if k == "cyl":
        c, ax = p["c"], p["axis"]
        if ax == "y":
            t, u, w = y, x - c[0], z - c[2]
        elif ax == "z":
            t, u, w = z, x - c[0], y - c[1]
        else:
            t, u, w = x, z - c[2], y - c[1]
        if not (p["a0"] <= t <= p["a1"]):
            return False
        d = math.hypot(u, w)
        if d > p["r"] or d < p["rin"]:
            return False
        if p["ang"]:
            a = math.degrees(math.atan2(w, u)) % 360
            a0, a1 = p["ang"]
            return (a0 <= a <= a1) if a0 <= a1 else (a >= a0 or a <= a1)
        return True
    if k == "cone":
        if not (p["y0"] <= y <= p["y1"]):
            return False
        R = p["r0"] + (p["r1"] - p["r0"]) * (y - p["y0"]) / (p["y1"] - p["y0"])
        d = math.hypot(x - p["cx"], z - p["cz"])
        return d <= R and (p["thick"] is None or d >= R - p["thick"])
    if k == "seg":
        a, b = p["a"], p["b"]
        ab = [b[i] - a[i] for i in range(3)]
        ap = [(x, y, z)[i] - a[i] for i in range(3)]
        L = sum(q * q for q in ab)
        t = 0.0 if L == 0 else max(0.0, min(1.0, sum(ap[i] * ab[i] for i in range(3)) / L))
        d2 = sum((ap[i] - ab[i] * t) ** 2 for i in range(3))
        return d2 <= p["r"] ** 2
    if k == "ramp":
        lo, hi = p["lo"], p["hi"]
        if not (lo[0] <= x <= hi[0] and lo[2] <= z <= hi[2]):
            return False
        ai = 0 if p["axis"] == "x" else 2
        f = ((x, y, z)[ai] - lo[ai]) / (hi[ai] - lo[ai])
        top = p["ya"] + (p["yb"] - p["ya"]) * f
        return top - p["thick"] <= y <= top
    raise ValueError(k)


def voxelize(obj, seed):
    v = obj.v
    grid = {}
    for pi, p in enumerate(obj.prims):
        lo, hi = bbox(p)
        rng = [range(math.floor(lo[a] / v), math.ceil(hi[a] / v)) for a in range(3)]
        col, shade = p["col"], p["shade"]
        T = tones(col) if col else None
        for i in rng[0]:
            x = (i + 0.5) * v
            for j in rng[1]:
                y = (j + 0.5) * v
                for k in rng[2]:
                    z = (k + 0.5) * v
                    if not inside(p, x, y, z):
                        continue
                    if col is None:
                        grid.pop((i, j, k), None)
                        continue
                    r = hsh(seed, pi, i, j, k)
                    if callable(shade):
                        c = shade(x, y, z, r, lo, hi)
                    elif shade in ("flat", "glow"):
                        c = tuple(col)
                    elif shade == "speck":
                        c = vary(col, r)
                    elif shade == "wood":
                        long_axis = max(range(3), key=lambda a: hi[a] - lo[a])
                        other = [a for a in range(3) if a != long_axis]
                        q = (x, y, z)
                        stripe = math.floor((q[other[0]] + q[other[1]] + 10) / 0.5)
                        c = T[1] if stripe % 3 else T[2]
                        if r < 0.08:
                            c = T[0]
                    else:  # auto: darker low, lighter high, speckle
                        f = (y - lo[1]) / max(hi[1] - lo[1], 1e-6)
                        t = 2 if f < 0.22 else (0 if f > 0.82 else 1)
                        if r < 0.12:
                            t = max(0, min(2, t + (1 if r < 0.06 else -1)))
                        c = T[t]
                    grid[(i, j, k)] = (p["part"], c)
    return grid


DIRS = [((1, 0, 0), 0, 1), ((-1, 0, 0), 0, -1), ((0, 1, 0), 1, 1), ((0, -1, 0), 1, -1), ((0, 0, 1), 2, 1), ((0, 0, -1), 2, -1)]


def emit(cells, full, v, skip_down=False):
    """Faces of cells that touch air (air = not in full), merged into runs of one color. Returns [(4 world corners, rgb)]."""
    out = []
    for d, axis, sign in DIRS:
        if skip_down and axis == 1 and sign < 0:
            continue
        t1, t2 = (axis + 1) % 3, (axis + 2) % 3
        exposed = [(key, col) for key, col in cells.items() if (key[0] + d[0], key[1] + d[1], key[2] + d[2]) not in full]
        if not exposed:
            continue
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
            runs, start, prev = [], idx[0], idx[0]
            for x in idx[1:]:
                if x == prev + 1:
                    prev = x
                    continue
                runs.append((start, prev))
                start = prev = x
            runs.append((start, prev))
            for a0, a1 in runs:
                lo, hi = [0.0] * 3, [0.0] * 3
                lo[axis] = hi[axis] = (ai + (1 if sign > 0 else 0)) * v
                lo[ma], hi[ma] = a0 * v, (a1 + 1) * v
                lo[oa], hi[oa] = oi * v, (oi + 1) * v
                quad = []
                for du, dw in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    q = [0.0] * 3
                    q[axis] = lo[axis]
                    q[t1] = (lo[t1], hi[t1])[du]
                    q[t2] = (lo[t2], hi[t2])[dw]
                    quad.append(q)
                if sign < 0:
                    quad.reverse()
                out.append((quad, col))
    return out


# ---------------------------------------------------------------- pixel font (5 x 7)
FONT = {
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
}


def glyph_boxes(ch, x0, ytop, z0, z1, px):
    """Pixel boxes for one letter on a plane facing +z (x0 = left edge, ytop = top edge)."""
    out = []
    for row, bits in enumerate(FONT[ch]):
        for col, b in enumerate(bits):
            if b == "1":
                x = x0 + col * px
                y = ytop - (row + 1) * px
                out.append(((x, y, z0), (x + px, y + px, z1)))
    return out


def text(obj, s, cx, ytop, z0, z1, px, col, shade="glow", skip=None, override=None):
    """Centered line of text. skip: letter indexes to leave out; override: {index: (col, shade)}."""
    adv = 6 * px
    width = len(s) * adv - px
    x0 = cx - width / 2
    for n, ch in enumerate(s):
        if ch == " " or (skip and n in skip):
            continue
        c, sh = (override or {}).get(n, (col, shade))
        for lo, hi in glyph_boxes(ch, x0 + n * adv, ytop, z0, z1, px):
            obj.box(lo, hi, c, sh)


# ---------------------------------------------------------------- the map
OBJS = []


def new(name, section, v, **kw):
    o = Obj(name, section, v, **kw)
    OBJS.append(o)
    return o


# paths: (ax, az, bx, bz, half width); discs: (cx, cz, r_in, r_out)
PATHS = [
    (0, 110, 0, 88, 7), (0, 88, 0, 16, 9), (-60, 107, 60, 107, 4),
    (-18, 6, -72, -12, 6), (18, -6, 50, -20, 6), (0, -22, 0, -78, 7),
    (-125, 70, -125, -130, 5), (125, 70, 125, -130, 5), (-125, -130, 125, -130, 5),
    (-125, 70, -90, 88, 5), (-90, 88, -62, 106, 5), (125, 70, 90, 88, 5), (90, 88, 62, 106, 5),
    (0, -112, 0, -130, 5), (-98, -15, -125, -15, 5), (119, -20, 125, -20, 5),
    (-9, 54, -125, 54, 4), (9, 54, 125, 54, 4), (-30, -40, -125, -70, 4), (30, -45, 125, -80, 4),
]
DISCS = [(0, 0, 0, 25), (-85, -15, 0, 16), (0, -72, 0, 10), (85, -20, 0, 40)]


def seg_dist(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    L = dx * dx + dz * dz
    t = 0 if L == 0 else max(0, min(1, ((px - ax) * dx + (pz - az) * dz) / L))
    return math.hypot(px - ax - dx * t, pz - az - dz * t)


def value_noise(x, z, scale, seed):
    gx, gz = x / scale, z / scale
    x0, z0 = math.floor(gx), math.floor(gz)
    fx, fz = gx - x0, gz - z0
    a, b = hsh(seed, x0, z0), hsh(seed, x0 + 1, z0)
    c, d = hsh(seed, x0, z0 + 1), hsh(seed, x0 + 1, z0 + 1)
    return (a * (1 - fx) + b * fx) * (1 - fz) + (c * (1 - fx) + d * fx) * fz


GRASS = (58, 66, 46)
GRASS2 = (48, 56, 42)
DIRT = (82, 66, 50)
COBBLE = (100, 94, 88)
GRAVEL = (88, 84, 80)


def ground_shade(x, y, z, r, lo, hi):
    if 123 <= z <= 133 and abs(x) <= 82:
        return vary(GRAVEL, r, 0.15, 0.35)
    on = any(seg_dist(x, z, *p[:4]) <= p[4] for p in PATHS) or \
        any(r_in <= math.hypot(x - cx, z - cz) <= r_out for cx, cz, r_in, r_out in DISCS)
    if on:
        t = hsh(math.floor(x / 2), math.floor(z / 2), 7)
        return COBBLE if t < 0.45 else (tones(COBBLE)[0] if t < 0.6 else tones(COBBLE)[2])
    n = value_noise(x, z, 14, 3)
    if n < 0.32:
        return DIRT if r > 0.2 else tones(DIRT)[2]
    if n < 0.55:
        return GRASS2
    return GRASS if r > 0.1 else tones(GRASS)[0]


def build_ground():
    g = new("Ground", "Grounds", 2.0, skip_down=True)
    g.box((-150, -2, -150), (150, 0, 150), GRASS, ground_shade)


# ----- station + train (spawn / bank)
def build_station():
    p = new("Station_Platform", "Station", 0.5)
    p.box((-40, 0, 112), (40, 1.5, 123.5), DECK, S_plank(DECK, "x"))
    p.box((-40, 1.0, 123), (40, 1.5, 123.5), YELLOW, "speck")  # worn safety edge
    p.ramp((-6, 0, 104), (6, 0, 112), "z", 0.0, 1.5, DECK, S_plank(DECK, "x"))
    p.ramp((40, 0, 112), (48, 0, 123.5), "x", 1.5, 0.0, DECK, S_plank(DECK, "z"))
    p.ramp((-48, 0, 112), (-40, 0, 123.5), "x", 0.0, 1.5, DECK, S_plank(DECK, "z"))
    # canopy: posts + stepped gable roof (14 high: plenty of headroom)
    for x in (-36, -18, 0, 18, 36):
        for z in (113, 122.5):
            p.cyl((x, 0, z), 0.5, 1.5, 14, IRON, S_rust(IRON))
    for s in range(6):
        p.box((-41, 14 + s * 0.5, 110.5 + s), (41, 14.5 + s * 0.5, 125 - s), TEAL, S_stripe(TEAL, darker(TEAL, 0.8), 2, "x"))
    for x in range(-41, 41, 2):  # scalloped valance on both long edges
        for z in (110.5, 124.5):
            p.box((x, 13, z), (x + 1, 14, z + 0.5), CREAM, "speck")
    for x in (-27, -9, 9, 27):  # benches
        p.box((x - 3, 1.5, 114), (x + 3, 2.8, 115.5), WOOD, "wood")
        p.box((x - 3, 2.8, 113.5), (x + 3, 4.2, 114), WOOD, "wood")
    for x in (-18, 18):  # hanging lanterns
        p.box((x - 0.5, 10.5, 117.5), (x + 0.5, 12, 118.5), IRON, "flat")
        p.box((x - 0.4, 9.5, 117.6), (x + 0.4, 10.5, 118.4), G_LAMP, "glow")

    h = new("Station_House", "Station", 0.5)
    h.box((-36, 0, 102), (-14, 10, 111.5), PURPLE, S_stripe(PURPLE, DKPURPLE, 1.5, "xz"))
    h.box((-36.5, 0, 101.5), (-13.5, 1.5, 112), STONE, "speck")
    for x0 in (-33, -27, -21):
        h.carve((x0, 4, 111.0), (x0 + 3, 7.5, 112))
        h.box((x0, 4, 110.5), (x0 + 3, 7.5, 111.0), (110, 96, 60), "flat")
        h.box((x0 - 0.5, 3.5, 111.3), (x0 + 3.5, 4, 112), GOLD, "flat")
    h.carve((-18, 1.5, 111), (-15, 8, 112))  # boarded door
    for y in (2.5, 4.5, 6.5):
        h.box((-18.3, y, 111.2), (-14.7, y + 0.7, 111.6), WOOD, "wood")
    for s in range(7):
        h.box((-37 + 0 * s, 10 + s * 0.5, 101 + s * 0.75), (-13, 10.5 + s * 0.5, 112.5 - s * 0.75), DKRED, "speck")
    h.box((-27.5, 10, 108), (-22.5, 18, 111.5), PURPLE, S_stripe(PURPLE, DKPURPLE, 1.5, "xz"))  # clock tower
    h.box((-28, 18, 107.5), (-22, 18.5, 112), GOLD, "flat")
    h.cone(-25, 109.75, 18.5, 22, 3.2, 0.5, DKRED, "speck")
    h.cyl((-25, 14.5, 0), 2.0, 111.5, 112.0, CREAM, "flat", axis="z")
    h.cyl((-25, 14.5, 0), 2.4, 111.5, 112.0, GOLD, "flat", axis="z", rin=2.0)
    h.box((-25.25, 14.5, 112.0), (-24.75, 16.2, 112.5), BLACK, "flat")
    h.box((-25.0, 14.25, 112.0), (-23.6, 14.75, 112.5), BLACK, "flat")

    t = new("Station_Track", "Station", 0.5)
    for x in range(-78, 78, 2):
        t.box((x, 0, 124.5), (x + 1, 0.5, 131.5), WOOD_DK, "speck")
    for z in (125.5, 129.5):
        t.box((-80, 0.5, z), (80, 1.0, z + 1), IRON, S_rust(IRON))
    for x in (-82, 80):
        t.box((x, 0, 124.5), (x + 2, 3, 131.5), RED, S_stripe(RED, CREAM, 1, "z"))


def build_train():
    FL = 2.0  # floor top of the cars (platform is 1.5)
    loco = new("Train_Loco", "Train", 0.5, meta={"bank": True})
    loco.box((2, 1.0, 126.5), (18, FL, 129.5), BLACK, "speck")
    loco.box((2, FL - 0.5, 124.5), (18, FL, 131.5), DKRED, "speck")
    for x in (4.5, 9, 13.5):
        for z in (125, 130):
            loco.cyl((x, 1.75, 0), 1.0, z, z + 1, IRON, S_rust(IRON), axis="z")
            loco.cyl((x, 1.75, 0), 0.4, z - 0.2, z + 1.2, GOLD, "flat", axis="z")
    loco.cyl((0, 4.6, 128), 2.4, 6, 17, DKRED, S_rust(DKRED), axis="x")
    for x in (8, 11.5, 15):
        loco.cyl((0, 4.6, 128), 2.6, x, x + 0.5, GOLD, "flat", axis="x")
    loco.cyl((0, 4.6, 128), 2.6, 17, 18, BLACK, "speck", axis="x")
    loco.cyl((15, 0, 128), 0.9, 6.5, 10, BLACK, "speck")
    loco.cone(15, 128, 10, 11.5, 0.9, 1.7, BLACK, "speck")
    loco.cyl((10.5, 0, 128), 1.0, 6.5, 7.8, GOLD, "speck")
    loco.box((2, FL, 124.8), (7.5, 9, 131.2), DKRED, "speck")
    loco.carve((2.5, 2.5, 125.3), (7, 9, 130.7))  # hollow cab
    loco.carve((3, 5.5, 124.7), (6.5, 7.5, 131.3))  # side windows
    loco.carve((1.9, 5.5, 126), (2.6, 7.5, 130))
    loco.box((1.4, 9, 124.3), (8.1, 9.6, 131.7), BLACK, "speck")
    for s in range(4):  # cowcatcher
        loco.box((18 + s * 0.5, 0.6, 125 + s * 0.4), (18.5 + s * 0.5, 2.8 - s * 0.5, 131 - s * 0.4), RED, S_stripe(RED, darker(RED, 0.6), 0.5, "z"))
    loco.box((16.8, 7, 127.2), (17.8, 8.4, 128.8), IRON, "flat")
    loco.box((17.8, 7.2, 127.4), (18.3, 8.2, 128.6), G_WARM, "glow")
    loco.cyl((13, 7.6, 128), 0.6, 7.0, 8.4, GOLD, "flat")  # bell
    for name, x0, col in (("Train_Car1", -14.5, PURPLE), ("Train_Car2", -30.5, TEAL)):
        c = new(name, "Train", 0.5, meta={"bank": True})
        x1 = x0 + 14
        c.box((x0, 1.0, 126.5), (x1, 1.5, 129.5), BLACK, "speck")
        c.box((x0, 1.5, 124.5), (x1, FL, 131.5), DECK, S_plank(DECK, "z"))
        for x in (x0 + 2.5, x1 - 2.5):
            for z in (125, 130):
                c.cyl((x, 1.75, 0), 1.0, z, z + 1, IRON, S_rust(IRON), axis="z")
        c.box((x0, FL, 124.5), (x1, 4.2, 125), col, "speck")
        c.box((x0, FL, 131), (x1, 4.2, 131.5), col, "speck")
        c.box((x0, FL, 124.5), (x0 + 0.5, 4.2, 131.5), col, "speck")
        c.box((x1 - 0.5, FL, 124.5), (x1, 4.2, 131.5), col, "speck")
        c.box((x0, 4.2, 124.4), (x1, 4.6, 131.6), GOLD, "flat")
        c.carve(((x0 + x1) / 2 - 3, FL, 124.3), ((x0 + x1) / 2 + 3, 5, 125.1))  # boarding gap on the platform side
        for bx in (x0 + 2, x0 + 9):
            c.box((bx, FL, 125.5), (bx + 1.2, 3.0, 130.5), WOOD, "wood")
            c.box((bx, 3.0, 125.5), (bx + 0.4, 4.4, 130.5), WOOD, "wood")
        for x in (x0 + 0.5, x1 - 1):
            for z in (125, 130.5):
                c.box((x, 4.6, z), (x + 0.5, 9, z + 0.5), IRON, "flat")
        c.box((x0 - 0.3, 9, 124.2), (x1 + 0.3, 9.5, 131.8), CREAM, S_stripe(CREAM, col, 1.5, "x"))
        c.box((x1, 1.2, 127.7), (x1 + 2, 1.6, 128.3), IRON, "flat")  # coupling


# ----- gate arch + ticket booth
def build_gate():
    g = new("Gate_Arch", "Gate", 0.5)
    for sx in (-1, 1):
        x0 = sx * 20 - 2.5
        g.box((x0, 0, 85.5), (x0 + 5, 22, 90.5), RED, S_stripe(RED, CREAM, 2, "xy"))
        g.box((x0 - 0.5, 0, 85), (x0 + 5.5, 1.5, 91), STONE, "speck")
        g.box((x0 - 0.5, 22, 85), (x0 + 5.5, 24, 91), GOLD, "speck")
    g.box((-20, 20, 87), (20, 22.5, 89), DKPURPLE, "speck")
    g.cyl((0, 20, 0), 21, 86.5, 89.5, PURPLE, S_ang(PURPLE, GOLD, 0, 0, 36, axis="z", cy=20), axis="z", rin=19, ang=(0, 180))
    g.box((-16, 22.5, 87.5), (16, 32.5, 88.5), DKPURPLE, "speck")
    for lo, hi in (((-16.5, 22, 87.3), (16.5, 22.5, 88.7)), ((-16.5, 32.5, 87.3), (16.5, 33, 88.7)),
                   ((-16.5, 22, 87.3), (-16, 33, 88.7)), ((16, 22, 87.3), (16.5, 33, 88.7))):
        g.box(lo, hi, GOLD, "flat")
    # MOONLIGHT (one O burnt out) / CARNIVAL (the I fell off, it lies on the ground in front)
    text(g, "MOONLIGHT", 0, 32.0, 88.5, 89.0, 0.5, G_MOON, override={2: (DEADBULB, "flat")})
    text(g, "CARNIVAL", 0, 27.5, 88.5, 89.0, 0.5, G_RED, skip={4})
    for row, bits in enumerate(FONT["I"]):
        for col, b in enumerate(bits):
            if b == "1":
                g.box((3 + col * 0.5, 0, 95 + row * 0.5), (3.5 + col * 0.5, 0.5, 95.5 + row * 0.5), (120, 40, 44), "flat")
    for a in range(5, 180, 10):  # bulbs around the arch
        ra = math.radians(a)
        x, y = 21.4 * math.cos(ra), 20 + 21.4 * math.sin(ra)
        dead = hsh(a, 5) < 0.2
        g.box((x - 0.4, y - 0.4, 88.6), (x + 0.4, y + 0.4, 89.6), DEADBULB if dead else G_WARM, "flat" if dead else "glow")
    g.cyl((0, 44, 0), 3.2, 87.5, 88.5, G_MOON, "glow", axis="z")  # crescent moon on top
    g.cyl((1.4, 44.8, 0), 2.8, 87.0, 89.0, None, axis="z")
    for sx in (-1, 1):
        g.ell((sx * 20, 25.5, 88), (1.6, 1.6, 1.6), G_MOON, "glow")
    # turnstiles
    for x in (-12, -6, 6, 12):
        g.box((x - 0.5, 0, 87), (x + 0.5, 3, 89), IRON, "flat")
        g.box((x - 2.5, 2.2, 87.8), (x + 2.5, 2.6, 88.2), IRON, "flat")

    t = new("Gate_TicketBooth", "Gate", 0.25)
    t.box((-35, 0, 93), (-29, 8, 99), RED, S_stripe(RED, CREAM, 1, "xz"))
    t.carve((-33.5, 3, 98.5), (-30.5, 6.5, 99.2))
    t.box((-33.5, 3, 98.4), (-30.5, 6.5, 98.6), GLASS, "flat")
    t.box((-34, 2.6, 98.6), (-30, 3, 99.8), WOOD, "wood")
    for s in range(6):
        t.box((-35.5 + s * 0.5, 8 + s * 0.5, 92.5 + s * 0.5), (-28.5 - s * 0.5, 8.5 + s * 0.5, 99.5 - s * 0.5), GOLD if s % 2 else DKRED, "speck")
    t.box((-37.5, 11, 96.8), (-26.5, 13.5, 97.3), DKPURPLE, "flat")
    text(t, "TICKETS", -32, 13.0, 97.3, 97.55, 0.25, G_WARM)


# ----- iron fence around the map and across the front, with broken gaps
def fence_line(f, a0, a1, fixed, axis, gaps=()):
    """Fence along axis ('x' or 'z') from a0 to a1 at the fixed other coordinate."""
    def B(u0, u1, y0, y1, w=0.25):
        if axis == "x":
            f.box((u0, y0, fixed - w), (u1, y1, fixed + w), IRON, S_rust_block(IRON))
        else:
            f.box((fixed - w, y0, u0), (fixed + w, y1, u1), IRON, S_rust_block(IRON))

    def in_gap(u):
        return any(g0 <= u <= g1 for g0, g1 in gaps)

    cuts = [a0] + sorted(x for g in gaps for x in g) + [a1]
    for s0, s1 in zip(cuts[::2], cuts[1::2]):
        B(s0, s1, 1.0, 1.5)
        B(s0, s1, 5.0, 5.5)
    u = a0
    while u <= a1:
        if not in_gap(u):
            if round(u - a0) % 4 == 0:
                B(u - 0.5, u + 0.5, 0, 7.0, 0.5)
                B(u, u + 0.5, 7.0, 7.5, 0.25)
            else:
                h = 6.0 + (0.5 if round(u) % 2 else 0)
                B(u, u + 0.5, 0, h)
        u += 1
    for g0, g1 in gaps:  # fallen pickets in the gap
        for n in range(3):
            u = g0 + 2 + n * 3
            off = (hsh(int(u), 3) - 0.5) * 3
            if axis == "x":
                f.box((u, 0, fixed + off), (u + 0.5, 0.5, fixed + off + 5), IRON, S_rust_block(IRON))
            else:
                f.box((fixed + off, 0, u), (fixed + off + 5, 0.5, u + 0.5), IRON, S_rust_block(IRON))


def build_fence():
    fence_line(new("Fence_North", "Fence", 0.5), -148, 148, -148, "x")
    fence_line(new("Fence_South", "Fence", 0.5), -148, 148, 148, "x")
    fence_line(new("Fence_West", "Fence", 0.5), -148, 148, -148, "z")
    fence_line(new("Fence_East", "Fence", 0.5), -148, 148, 148, "z")
    f = new("Fence_Front", "Fence", 0.5)
    fence_line(f, -148, -23, 88, "x", gaps=[(-96, -84)])
    fence_line(f, 23, 148, 88, "x", gaps=[(84, 96)])


# ----- midway booths and stands
def build_booth(name, cx, cz, f, kind):
    b = new(name, "Midway", 0.5)

    def L(d0, d1, w0, w1, y0, y1):
        xa, xb = cx + f * (4 - d0), cx + f * (4 - d1)
        return (min(xa, xb), y0, cz + w0), (max(xa, xb), y1, cz + w1)

    def P(d, w, y):
        return (cx + f * (4 - d), y, cz + w)

    col, col2 = {"RingToss": (RED, CREAM), "BalloonDarts": (PURPLE, MUSTARD), "DuckPond": (TEAL, CREAM),
                 "CottonCandy": (PINK, CREAM), "Popcorn": (RED, CREAM)}[kind]
    stripe = S_stripe(col, col2, 1.5, "xz")
    for nm, args in (("BoothBack", (7.5, 8, -6, 6, 0, 13)), ("BoothSide", (0, 8, -6, -5.5, 0, 9.5)), ("BoothSide", (0, 8, 5.5, 6, 0, 9.5)),
                     ("BoothCounter", (-0.3, 1.8, -5.8, 5.8, 0, 3.9)), ("BoothRoof", (-2, 8.3, -6.3, 6.3, 8.0, 9.6))):
        lo, hi = L(*args)
        BOOTH_COLLIDERS.append(["box", nm, [round((lo[a] + hi[a]) / 2, 3) for a in range(3)], [round(abs(hi[a] - lo[a]), 3) for a in range(3)], 0])
    b.box(*L(0, 8, -6, 6, 0, 0.5), DECK, S_plank(DECK, "z"))
    b.box(*L(7.5, 8, -6, 6, 0, 9), col, stripe)
    b.box(*L(0, 8, -6, -5.5, 0, 9), col, stripe)
    b.box(*L(0, 8, 5.5, 6, 0, 9), col, stripe)
    b.box(*L(0, 1.5, -5.5, 5.5, 0, 3.5), col2, "speck")
    b.box(*L(-0.3, 1.8, -5.8, 5.8, 3.5, 3.9), WOOD, "wood")
    b.box(*L(-0.5, 8.3, -6.3, 6.3, 9, 9.5), col, S_stripe(col, col2, 1.5, "z"))
    b.box(*L(-2, -0.5, -6.3, 6.3, 8.0, 9.5), col, S_stripe(col, col2, 1.5, "z"))
    for w in range(-6, 6, 3):  # scallops: notch every other 1.5 stud
        b.carve(*L(-2.1, -0.4, w + 1.5, w + 3, 7.9, 8.5))
    b.box(*L(6.8, 7.6, -5, 5, 9.5, 13), DKPURPLE, "speck")
    for w in range(-5, 5):
        dead = hsh(cx, cz, w) < 0.25
        lo, hi = L(6.6, 6.9, w + 0.25, w + 0.75, 12.4, 12.9)
        b.box(lo, hi, DEADBULB if dead else (G_WARM if w % 2 else G_RED), "flat" if dead else "glow")
    # prize shelves with creepy plush (faded, button-eyed, some missing an eye)
    for y in (4.5, 6.8):
        b.box(*L(6, 7.5, -5.5, 5.5, y, y + 0.4), WOOD, "wood")
        for n, w in enumerate((-4.5, -3, -1.5, 0, 1.5, 3, 4.5)):
            pc = (LAV, MINT, PINK, TAN, GHOST)[int(hsh(cx, cz, y, w) * 5)]
            pc = darker(pc, 0.8)
            b.ell(P(6.7, w, y + 1.0), (0.55, 0.6, 0.5), pc, "speck")
            b.ell(P(6.7, w, y + 1.85), (0.5, 0.45, 0.45), pc, "speck")
            b.box(*L(6.0, 6.4, w - 0.3, w - 0.1, y + 1.6, y + 2.1), BLACK, "flat")
            if hsh(cx, w, y) > 0.3:
                b.box(*L(6.0, 6.4, w + 0.1, w + 0.3, y + 1.6, y + 2.1), BLACK, "flat")
    if kind == "RingToss":
        b.box(*L(2.5, 5, -4.5, 4.5, 0.5, 2.8), WOOD_DK, "wood")
        for d in (3.0, 4.0):
            for w in (-3.5, -2.5, -1.5, -0.5, 0.5, 1.5, 2.5, 3.5):
                if hsh(d, w, 9) < 0.2:
                    continue
                q = P(d, w, 0)
                b.cyl((q[0], 0, q[2]), 0.4, 2.8, 4.4, GREEN_GLASS, "speck")
    elif kind == "BalloonDarts":
        b.box(*L(7.0, 7.5, -5.5, 5.5, 3.9, 8.8), TAN, "speck")
        for y in (4.8, 6.3, 7.8):
            for w in (-4.5, -3, -1.5, 0, 1.5, 3, 4.5):
                if hsh(y, w, 4) < 0.35:
                    b.ell(P(6.8, w, y - 0.3), (0.3, 0.3, 0.3), darker(RED, 0.7), "flat")  # popped
                else:
                    bc = (RED, YELLOW, TEAL, PINK)[int(hsh(y, w) * 4)]
                    b.ell(P(6.6, w, y), (0.6, 0.7, 0.6), bc, "speck")
    elif kind == "DuckPond":
        b.box(*L(2, 5.5, -5, 5, 0.5, 2.5), WOOD_DK, "wood")
        b.box(*L(2.3, 5.2, -4.7, 4.7, 2.0, 2.5), (30, 64, 66), "speck")
        for w in (-3.5, -1.2, 1.0, 3.2):
            q = P(3.7, w, 2.9)
            b.ell(q, (0.55, 0.4, 0.45), YELLOW, "speck")
            b.ell((q[0], 3.4, q[2] + 0.3), (0.3, 0.3, 0.3), YELLOW, "speck")
            b.box((q[0] - 0.15, 3.25, q[2] + 0.5), (q[0] + 0.15, 3.4, q[2] + 0.8), ORANGE, "flat")
        b.ell(P(3.0, 0, 2.6), (0.55, 0.25, 0.4), YELLOW, "flat")  # one floating upside down
    elif kind == "CottonCandy":
        q = P(3.5, 0, 0)
        b.cyl((q[0], 0, q[2]), 1.6, 0.5, 3.0, IRON, S_rust(IRON))
        b.cyl((q[0], 0, q[2]), 1.8, 3.0, 4.0, IRON, "flat", rin=1.3)
        b.ell((q[0], 4.6, q[2]), (1.6, 1.0, 1.6), PINK, "speck")
        s = P(3.5, 0, 0)
        b.seg((s[0], 13, s[2]), (s[0], 16, s[2]), 0.4, CREAM, "flat")
        b.ell((s[0], 17.5, s[2]), (2.4, 2.2, 2.4), PINK, "speck")
        b.ell((s[0] + 0.8, 18.5, s[2] - 0.6), (1.4, 1.3, 1.4), tones(PINK)[0], "speck")
    elif kind == "Popcorn":
        b.box(*L(3, 5, -1.5, 1.5, 3.9, 4.2), RED, "flat")
        b.box(*L(3, 5, -1.5, 1.5, 4.2, 7), (230, 200, 120), "glow")
        b.box(*L(3, 5, -1.5, 1.5, 7, 7.4), RED, "flat")
        s = P(3.5, 0, 0)
        b.cone(s[0], s[2], 13, 16.5, 1.8, 2.4, RED, S_ang(RED, CREAM, s[0], s[2], 12))
        for n in range(9):
            a = n * 0.7
            b.ell((s[0] + math.cos(a) * 1.3 * (n % 3) / 2, 16.9 + (n % 2) * 0.5, s[2] + math.sin(a) * 1.3 * (n % 3) / 2),
                  (0.8, 0.7, 0.8), (236, 222, 180), "speck")
    return b


def build_midway():
    build_booth("Booth_RingToss", -22, 24, 1, "RingToss")
    build_booth("Booth_BalloonDarts", -22, 44, 1, "BalloonDarts")
    build_booth("Booth_DuckPond", -22, 66, 1, "DuckPond")
    build_booth("Stand_CottonCandy", 22, 44, -1, "CottonCandy")
    build_booth("Stand_Popcorn", 22, 66, -1, "Popcorn")
    s = new("HighStriker", "Midway", 0.5)
    X, Z = 22, 24
    s.box((X - 3, 0, Z - 3), (X + 3, 1, Z + 3), WOOD_DK, "wood")
    s.box((X - 0.75, 1, Z - 0.75), (X + 0.75, 22, Z + 0.75), CREAM, S_stripe(RED, CREAM, 2, "y"))
    s.box((X - 0.5, 1, Z - 1.25), (X + 0.5, 21, Z - 0.75), IRON, "flat")
    s.cyl((X, 23, Z), 1.3, 22, 24, GOLD, "speck")
    s.ell((X, 24.6, Z), (0.8, 0.8, 0.8), G_WARM, "glow")
    s.box((X - 2, 1, Z - 2.5), (X + 2, 1.6, Z - 1), RED, "speck")
    s.box((X - 1, 2.6, Z - 1.4), (X - 0.2, 3.2, Z - 0.8), IRON, "flat")  # puck stuck low
    s.seg((X - 4.5, 0.2, Z - 2), (X - 3.5, 4.5, Z - 1), 0.4, WOOD, "flat")  # mallet
    s.box((X - 4.0, 4.2, Z - 2.0), (X - 2.8, 5.4, Z), WOOD_DK, "wood")


def catenary(a, b, sag, n):
    pts = []
    for s in range(n + 1):
        t = s / n
        pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - sag * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t))
    return pts


def string_lights(o, a, b, sag, seed):
    L = math.dist(a, b)
    n = max(2, int(L / 2))
    pts = catenary(a, b, sag, n)
    for p, q in zip(pts, pts[1:]):
        o.seg(p, q, 0.4, BLACK, "flat")
    for s, p in enumerate(pts[1:-1]):
        dead = hsh(seed, s) < 0.18
        col = (G_WARM, G_RED, G_TEAL)[s % 3]
        o.box((p[0] - 0.3, p[1] - 1.0, p[2] - 0.3), (p[0] + 0.3, p[1] - 0.4, p[2] + 0.3), DEADBULB if dead else col,
              "flat" if dead else "glow")


def build_lights():
    poles = new("Lights_Poles", "Lights", 0.5)
    strings = new("Lights_Strings", "Lights", 0.5)
    tops = {}
    for side in (-1, 1):
        for z in (20, 36, 52, 68, 84):
            x = side * 13
            poles.cyl((x, 0, z), 0.5, 0, 14, IRON, S_rust(IRON))
            poles.box((x - 0.75, 0, z - 0.75), (x + 0.75, 1, z + 0.75), STONE, "speck")
            poles.box((x - 1.5, 13.5, z - 0.25), (x + 1.5, 14, z + 0.25), IRON, "flat")
            dead = hsh(x, z) < 0.25
            poles.box((x - 0.5, 14, z - 0.5), (x + 0.5, 15.2, z + 0.5), DEADBULB if dead else G_LAMP, "flat" if dead else "glow")
            tops[(side, z)] = (x, 13.5, z)
    zs = (20, 36, 52, 68, 84)
    for side in (-1, 1):
        for z0, z1 in zip(zs, zs[1:]):
            string_lights(strings, tops[(side, z0)], tops[(side, z1)], 1.5, side * 100 + z0)
    for n, (z0, z1) in enumerate(zip(zs, zs[1:])):
        sa = 1 if n % 2 == 0 else -1
        string_lights(strings, tops[(sa, z0)], tops[(-sa, z1)], 2.5, 500 + z0)
    # plaza: four poles, lights drooping in to the carousel's crown
    for n, a in enumerate((45, 135, 225, 315)):
        x, z = 30 * math.cos(math.radians(a)), 30 * math.sin(math.radians(a))
        poles.cyl((x, 0, z), 0.5, 0, 16, IRON, S_rust(IRON))
        poles.box((x - 0.75, 0, z - 0.75), (x + 0.75, 1, z + 0.75), STONE, "speck")
        poles.ell((x, 16.5, z), (0.7, 0.7, 0.7), G_LAMP, "glow")
        string_lights(strings, (x, 15.5, z), (0, 19.5, 0), 3.0, 900 + n)
    string_lights(strings, tops[(-1, 20)], (-21.2, 15.5, 21.2), 1.5, 950)
    string_lights(strings, tops[(1, 20)], (21.2, 15.5, 21.2), 1.5, 951)


# ----- carousel (rotor turns about the y axis at 0,0)
def horse(o, cx, cz, base, yaw, col, headless=False):
    ca, sa = math.cos(yaw), math.sin(yaw)

    def W(lx, ly, lz):  # local (front = +x) -> world
        return (cx + ca * lx - sa * lz, base + ly, cz + sa * lx + ca * lz)

    o.ell(W(0, 1.6, 0), (1.6, 0.8, 0.65), col, "auto", yaw=yaw)
    o.obox(W(0, 2.35, 0), (0.6, 0.15, 0.7), yaw, RED, "flat")  # saddle
    for lx, ph in ((1.0, 0.6), (-1.0, -0.6)):
        o.seg(W(lx, 1.2, 0.35), W(lx + ph, 0.0, 0.35), 0.25, col, "flat")
        o.seg(W(lx, 1.2, -0.35), W(lx + ph * 0.5, -0.1, -0.35), 0.25, col, "flat")
    o.seg(W(-1.5, 1.8, 0), W(-2.4, 0.9, 0), 0.25, darker(col, 0.7), "flat")
    if not headless:
        o.seg(W(1.2, 2.0, 0), W(1.9, 3.1, 0), 0.4, col, "flat")
        o.obox(W(2.3, 3.1, 0), (0.55, 0.32, 0.28), yaw, col, "flat")
        o.seg(W(1.6, 3.0, 0), W(1.0, 2.2, 0), 0.25, darker(col, 0.6), "flat")  # mane
        o.obox(W(2.2, 3.3, 0.3), (0.12, 0.12, 0.05), yaw, BLACK, "flat")
        o.obox(W(2.2, 3.3, -0.3), (0.12, 0.12, 0.05), yaw, BLACK, "flat")


def build_carousel():
    base = new("Carousel_Base", "Carousel", 0.5)
    base.cyl((0, 0, 0), 16, 0, 0.5, STONE, "speck")
    base.cyl((0, 0, 0), 16.5, 0, 0.5, GOLD, "flat", rin=16)
    base.box((15, 0, -1), (19, 1.5, 1), WOOD_DK, "wood")
    base.box((16.5, 1.5, -0.25), (17, 4.5, 0.25), IRON, "flat")
    base.box((16.2, 4.5, -0.25), (17.3, 5.6, 0.25), RED, "flat")  # control lever
    meta = {"rotate": {"axis": "y", "pivot": [0, 0, 0]}}
    r = new("Carousel_Rotor", "Carousel", 0.5, meta=meta)
    r.cyl((0, 0, 0), 14.5, 0.5, 1.0, DECK, S_ang(DECK, darker(DECK, 0.8), 0, 0, 24))
    r.cyl((0, 0, 0), 2.6, 1.0, 13, MIRROR, S_ang(MIRROR, GOLD, 0, 0, 16))
    r.cyl((0, 0, 0), 15, 13, 13.5, GOLD, "speck")
    r.cone(0, 0, 13.5, 19, 15, 1.2, RED, S_ang(RED, CREAM, 0, 0, 16))
    r.cyl((0, 0, 0), 0.5, 19, 20.5, GOLD, "flat")
    r.ell((0, 21, 0), (0.8, 0.8, 0.8), G_MOON, "glow")
    r.cyl((0, 0, 0), 15, 11.5, 13, GOLD, S_ang(GOLD, MUSTARD, 0, 0, 48), rin=14.5)
    for a in range(0, 360, 15):
        ra = math.radians(a + 3.75)
        r.box((15 * math.cos(ra) - 0.6, 11.5, 15 * math.sin(ra) - 0.6), (15 * math.cos(ra) + 0.6, 12.0, 15 * math.sin(ra) + 0.6), None)
    for a in range(0, 360, 12):
        ra = math.radians(a)
        x, z = 15.2 * math.cos(ra), 15.2 * math.sin(ra)
        dead = hsh(a, 77) < 0.2
        r.box((x - 0.3, 12.0, z - 0.3), (x + 0.3, 12.6, z + 0.3), DEADBULB if dead else (G_WARM if (a // 12) % 2 else G_MOON),
              "flat" if dead else "glow")
    hz = new("Carousel_Horses", "Carousel", 0.25, meta=meta)
    cols = (GHOST, LAV, MINT, PINK, CREAM, (150, 160, 190))
    n = 0
    for ring_r, count, phase in ((11, 12, 0.0), (7, 8, 0.4)):
        for s in range(count):
            a = 2 * math.pi * s / count + phase
            x, z = ring_r * math.cos(a), ring_r * math.sin(a)
            r.cyl((x, 0, z), 0.45, 1.0, 13, GOLD, "flat")
            bob = 4.0 + 1.2 * math.sin(s * 1.7)
            horse(hz, x, z, bob, a + math.pi / 2, cols[n % len(cols)], headless=(n == 5))
            n += 1


# ----- Ferris wheel (rotor turns about the z axis; gondolas hang from pivots and stay upright)
WX, WY, WZ, WR = -85.0, 38.0, -15.0, 30.0
GONDOLAS = 10


def build_ferris():
    fr = new("Wheel_Frame", "FerrisWheel", 0.5)
    for zs in (WZ - 7.5, WZ + 7.5):
        zt = WZ - 6.5 if zs < WZ else WZ + 6.5
        for sx in (-1, 1):
            fr.seg((WX + sx * 17, 0, zs), (WX, WY, zt), 0.9, (70, 72, 92), S_rust((70, 72, 92)))
        for y in (12, 24):
            wx = 17 * (1 - y / WY)
            zz = zs + (zt - zs) * y / WY
            fr.seg((WX - wx, y, zz), (WX + wx, y, zz), 0.6, (70, 72, 92), S_rust((70, 72, 92)))
        fr.box((WX - 19, 0, zs - 1.5), (WX - 15, 1, zs + 1.5), STONE, "speck")
        fr.box((WX + 15, 0, zs - 1.5), (WX + 19, 1, zs + 1.5), STONE, "speck")
    fr.cyl((WX, WY, 0), 1.4, WZ - 8.5, WZ + 8.5, IRON, "flat", axis="z")
    # boarding deck on the +x side of the bottom gondola, ramp down toward the plaza, operator booth
    fr.box((WX + 4, 0, WZ - 6), (WX + 12, 1.0, WZ + 6), DECK, S_plank(DECK, "z"))
    fr.ramp((WX + 12, 0, WZ - 4), (WX + 18, 0, WZ + 4), "x", 1.0, 0.0, DECK, S_plank(DECK, "z"))
    fr.box((WX + 4, 1, WZ - 6), (WX + 12, 3.5, WZ - 5.5), RED, S_stripe(RED, CREAM, 1, "x"))
    fr.box((WX + 4, 1, WZ + 5.5), (WX + 12, 3.5, WZ + 6), RED, S_stripe(RED, CREAM, 1, "x"))
    fr.box((WX + 8, 0, WZ + 8), (WX + 13, 9, WZ + 12), TEAL, S_stripe(TEAL, CREAM, 1, "x"))
    fr.carve((WX + 8.6, 4, WZ + 7.9), (WX + 12.4, 7, WZ + 8.4))
    fr.box((WX + 7.5, 9, WZ + 7.5), (WX + 13.5, 9.6, WZ + 12.5), DKRED, "speck")
    fr.box((WX + 9, 5, WZ + 8.4), (WX + 10, 5.6, WZ + 9), G_RED, "glow")

    meta = {"rotate": {"axis": "z", "pivot": [WX, WY, WZ]}}
    ro = new("Wheel_Rotor", "FerrisWheel", 0.5, meta=meta)
    for zc in (WZ - 5, WZ + 5):
        ro.cyl((WX, WY, 0), WR + 1, zc - 0.5, zc + 0.5, PURPLE, S_ang(PURPLE, darker(PURPLE, 0.75), WX, 0, 40, axis="z", cy=WY), axis="z", rin=WR - 1)
        ro.cyl((WX, WY, 0), 19, zc - 0.5, zc + 0.5, PURPLE, "speck", axis="z", rin=18)
        for s in range(20):
            a = 2 * math.pi * s / 20
            ro.seg((WX + 3 * math.cos(a), WY + 3 * math.sin(a), zc), (WX + WR * math.cos(a), WY + WR * math.sin(a), zc), 0.45, GHOST,
                   S_rust(GHOST))
        for s in range(0, 360, 6):
            a = math.radians(s)
            x, y = WX + (WR + 1.6) * math.cos(a), WY + (WR + 1.6) * math.sin(a)
            dead = hsh(s, zc) < 0.22
            ro.box((x - 0.4, y - 0.4, zc - 0.4), (x + 0.4, y + 0.4, zc + 0.4), DEADBULB if dead else ((G_TEAL, G_WARM, G_RED)[(s // 6) % 3]),
                   "flat" if dead else "glow")
    ro.cyl((WX, WY, 0), 3.2, WZ - 5.5, WZ + 5.5, GOLD, S_ang(GOLD, MUSTARD, WX, 0, 8, axis="z", cy=WY), axis="z")
    for g in range(GONDOLAS):
        a = math.radians(270 + g * 360 / GONDOLAS)
        px, py = WX + WR * math.cos(a), WY + WR * math.sin(a)
        ro.seg((px, py, WZ - 5), (px, py, WZ + 5), 0.5, IRON, "flat")
    gcols = (TEAL, PINK, MUSTARD, LAV, MINT)
    for g in range(GONDOLAS):
        a = math.radians(270 + g * 360 / GONDOLAS)
        px, py, pz = WX + WR * math.cos(a), WY + WR * math.sin(a), WZ
        col = gcols[g % len(gcols)]
        o = new("Wheel_Gondola_%02d" % (g + 1), "FerrisWheel", 0.5, meta={"hang": {"pivot": [round(px, 3), round(py, 3), pz]}})
        o.seg((px, py, pz), (px, py - 1.4, pz), 0.5, IRON, "flat")
        o.box((px - 3.5, py - 2.0, pz - 4), (px + 3.5, py - 1.4, pz + 4), col, S_stripe(col, CREAM, 1, "z"))
        o.box((px - 3, py - 7.5, pz - 3.5), (px + 3, py - 7.0, pz + 3.5), DECK, S_plank(DECK, "z"))
        for sx in (-1, 1):
            for sz in (-1, 1):
                o.box((px + sx * 3 - 0.25, py - 7.0, pz + sz * 3.5 - 0.25), (px + sx * 3 + 0.25, py - 2.0, pz + sz * 3.5 + 0.25), IRON, "flat")
        o.box((px - 3, py - 7.0, pz - 3.5), (px + 3, py - 5.2, pz - 3.0), col, "speck")
        o.box((px - 3, py - 7.0, pz + 3.0), (px + 3, py - 5.2, pz + 3.5), col, "speck")
        o.box((px - 3, py - 7.0, pz - 3.5), (px - 2.5, py - 5.2, pz + 3.5), col, "speck")
        o.box((px + 2.5, py - 7.0, pz - 3.5), (px + 3, py - 5.2, pz - 1.5), col, "speck")  # door gap on +x
        o.box((px + 2.5, py - 7.0, pz + 1.5), (px + 3, py - 5.2, pz + 3.5), col, "speck")
        o.box((px - 2.5, py - 7.0, pz - 2.0), (px - 1.3, py - 6.0, pz + 2.0), WOOD, "wood")
        o.box((px - 0.3, py - 2.6, pz - 0.3), (px + 0.3, py - 2.0, pz + 0.3), DEADBULB if g % 3 == 1 else G_WARM,
              "flat" if g % 3 == 1 else "glow")


# ----- big top circus tent
TX, TZ = 85.0, -20.0
WALL_H, APEX = 24.0, 54.0


def build_bigtop():
    t = new("BigTop_Tent", "BigTop", 1.0)
    t.cyl((TX, 0, TZ), 34, 0, WALL_H, RED, S_ang(RED, CREAM, TX, TZ, 32), rin=32.6)
    t.cone(TX, TZ, WALL_H, APEX, 35, 1.2, RED, S_ang(RED, CREAM, TX, TZ, 32), thick=1.7)
    t.cyl((TX, 0, TZ), 35.5, WALL_H - 3, WALL_H, GOLD, S_ang(GOLD, MUSTARD, TX, TZ, 64), rin=34)
    for s in range(64):  # scalloped valance
        if s % 2:
            a = 2 * math.pi * (s + 0.5) / 64
            x, z = TX + 35 * math.cos(a), TZ + 35 * math.sin(a)
            t.box((x - 1.2, WALL_H - 3.5, z - 1.2), (x + 1.2, WALL_H - 2.5, z + 1.2), None)
    for sx in (-1, 1):  # west + east doors 16 wide, 13 high
        t.carve((TX + sx * 31 - 4, 0, TZ - 8), (TX + sx * 31 + 4, 13, TZ + 8))
        x0 = TX + sx * 34
        for zz in (TZ - 8.5, TZ + 8.5):
            t.cyl((x0 + sx * 6, 0, zz), 0.6, 0, 15, GOLD, "flat")
        for s in range(7):
            t.box((x0 + sx * s, 15 - s * 0.3, TZ - 9.5), (x0 + sx * (s + 1), 16 - s * 0.3, TZ + 9.5), RED, S_stripe(RED, CREAM, 2, "z"))
    for lo, hi in (((TX + 6, 44, TZ - 6), (TX + 10, 46, TZ - 2)), ((TX - 14, 38, TZ + 8), (TX - 10, 40, TZ + 11)),
                   ((TX + 15, 34, TZ + 14), (TX + 18, 36, TZ + 16))):  # rips in the canvas
        t.carve(lo, hi)
    t.cyl((TX, 0, TZ), 1.0, 0, APEX + 4, WOOD_DK, "wood")
    for s in range(8):  # tattered pennant
        t.box((TX + 1 + s, APEX + 3 - s * 0.25, TZ - 0.5), (TX + 2 + s, APEX + 4 - (s % 3) * 0.3, TZ + 0.5), DKRED, "flat")
    for s in range(8):  # light strings down the roof seams
        a = 2 * math.pi * s / 8 + 0.2
        for k in range(3, 34, 3):
            r = k
            y = APEX - (APEX - WALL_H) * (r - 1.2) / 33.8 + 0.6
            x, z = TX + r * math.cos(a), TZ + r * math.sin(a)
            dead = hsh(s, k, 31) < 0.2
            t.box((x - 0.5, y, z - 0.5), (x + 0.5, y + 1, z + 0.5), DEADBULB if dead else (G_WARM if k % 2 else G_RED), "flat" if dead else "glow")

    i = new("BigTop_Interior", "BigTop", 0.5)
    i.cyl((TX, 0, TZ), 33, 0, 0.5, SAWDUST, "speck")
    i.cyl((TX, 0, TZ), 10.5, 0.5, 1.5, RED, S_ang(RED, CREAM, TX, TZ, 24), rin=9.5)
    i.cyl((TX, 0, TZ), 9.5, 0.5, 0.6, (150, 120, 80), "speck")
    # bleachers: north arc 5 rows (1 stud steps), south arc 3 rows
    for k in range(5):
        i.cyl((TX, 0, TZ), 16 + 2 * k, 0.5, 1.5 + k, WOOD, S_ang(WOOD, WOOD_DK, TX, TZ, 60), rin=14 + 2 * k, ang=(35, 145))
    for k in range(3):
        i.cyl((TX, 0, TZ), 16 + 2 * k, 0.5, 1.5 + k, WOOD, S_ang(WOOD, WOOD_DK, TX, TZ, 60), rin=14 + 2 * k, ang=(215, 325))
    # ring catwalk at 14 (headroom 13 under it, >= 12.5 above it out to the wall)
    CW = 14.0
    i.cyl((TX, 0, TZ), 32, CW - 0.5, CW, DECK, S_ang(DECK, darker(DECK, 0.8), TX, TZ, 90), rin=27)
    i.cyl((TX, 0, TZ), 27.5, CW + 1.0, CW + 1.5, IRON, "flat", rin=27)
    for a in range(0, 360, 10):
        ra = math.radians(a)
        i.box((TX + 27.25 * math.cos(ra) - 0.25, CW, TZ + 27.25 * math.sin(ra) - 0.25),
              (TX + 27.25 * math.cos(ra) + 0.25, CW + 1.0, TZ + 27.25 * math.sin(ra) + 0.25), IRON, "flat")
    low = ((TX - 22, 0, TZ - 26), (TX + 15, 0, TZ - 21))
    up = ((TX - 27, 0, TZ + 13), (TX + 9.5, 0, TZ + 18))
    for a in range(15, 360, 30):
        ra = math.radians(a)
        x, z = TX + 29.5 * math.cos(ra), TZ + 29.5 * math.sin(ra)
        if abs(z - TZ) < 11 or any(lo[0] - 1 <= x <= hi[0] + 1 and lo[2] - 1 <= z <= hi[2] + 1 for lo, hi in (low,)):
            continue
        i.cyl((x, 0, z), 0.5, 0.5, CW - 0.5, IRON, S_rust(IRON))
    i.carve((TX + 10, CW, TZ - 27), (TX + 17, CW + 2, TZ - 20))  # rail gap where the lower ramp arrives
    i.ramp(low[0], low[1], "x", 0.5, CW, DECK, S_plank(DECK, "z"))
    # upper catwalks at 28 (dog-only: low canvas), crossing at (TX + 12, TZ)
    UP = 28.0
    i.box((TX + 9.5, UP - 0.5, TZ - 18), (TX + 14.5, UP, TZ + 18), DECK, S_plank(DECK, "z"))
    i.box((TX - 20, UP - 0.5, TZ - 2.5), (TX + 20, UP, TZ + 2.5), DECK, S_plank(DECK, "x"))
    for x0, x1, z0, z1 in ((TX + 9.5, TX + 9.9, TZ - 18, TZ + 18), (TX + 14.1, TX + 14.5, TZ - 18, TZ + 18),
                           (TX - 20, TX + 20, TZ - 2.5, TZ - 2.1), (TX - 20, TX + 20, TZ + 2.1, TZ + 2.5)):
        i.box((x0, UP + 1.0, z0), (x1, UP + 1.5, z1), IRON, "flat")
    i.carve((TX + 8, UP, TZ - 3), (TX + 16, UP + 2, TZ + 3))  # crossing
    i.carve((TX - 28, CW, TZ + 12.5), (TX - 22, CW + 2, TZ + 18.5))
    i.carve((TX + 8.5, UP, TZ + 12.5), (TX + 10.5, UP + 2, TZ + 18.5))
    i.ramp(up[0], up[1], "x", CW, UP, DECK, S_plank(DECK, "z"))
    for x, z in ((TX + 12, TZ - 18), (TX + 12, TZ + 18), (TX - 20, TZ), (TX + 20, TZ), (TX, TZ)):  # hangers up to the canvas
        r = math.hypot(x - TX, z - TZ)
        top = APEX - (APEX - WALL_H) * (r - 1.2) / 33.8 - 1
        i.seg((x, UP, z), (x, top, z), 0.4, TAN, "flat")
    for z in (TZ - 3.5, TZ + 3.5):  # trapeze
        i.seg((TX - 10, 44, z), (TX - 10, 20, z), 0.4, TAN, "flat")
    i.seg((TX - 10, 20, TZ - 3.5), (TX - 10, 20, TZ + 3.5), 0.35, GOLD, "flat")
    for a in (60, 150, 240, 330):  # spotlights on the ring catwalk rail
        ra = math.radians(a)
        x, z = TX + 27.6 * math.cos(ra), TZ + 27.6 * math.sin(ra)
        i.box((x - 0.6, CW + 1.5, z - 0.6), (x + 0.6, CW + 2.7, z + 0.6), IRON, "flat")
        i.box((x - 0.5, CW + 1.7, z - 0.5), (x + 0.5, CW + 2.5, z + 0.5), G_WARM if a != 240 else DEADBULB, "glow" if a != 240 else "flat")
    for dx, dz, col in ((-4, 3, RED), (4, 3, TEAL), (0, -5, PURPLE)):  # drum pedestals
        i.cyl((TX + dx, 0, TZ + dz), 1.4, 0.5, 2.5, col, S_stripe(col, GOLD, 0.5, "y"))
    i.cyl((TX + 2, 2.2, 0), 1.6, TZ - 1, TZ + 6, IRON, "speck", axis="z", rin=0.9)  # cannon
    i.box((TX + 0.5, 0.5, TZ - 0.5), (TX + 3.5, 1.5, TZ + 1.5), WOOD_DK, "wood")
    # empty cage wagon with bent bars and an open door
    cx, cz = TX + 17, TZ - 14
    i.box((cx - 3.5, 0.5, cz - 2.5), (cx + 3.5, 1.5, cz + 2.5), WOOD_DK, "wood")
    i.box((cx - 3.5, 6.0, cz - 2.5), (cx + 3.5, 6.6, cz + 2.5), DKRED, "speck")
    for s in range(-3, 4):
        for zz in (cz - 2.25, cz + 2.25):
            bent = (s == 1 and zz > cz)
            if bent:
                i.seg((cx + s, 1.5, zz), (cx + s + 1.0, 4.0, zz + 0.8), 0.2, IRON, "flat")
                i.seg((cx + s + 1.0, 4.0, zz + 0.8), (cx + s, 6.0, zz), 0.2, IRON, "flat")
            else:
                i.box((cx + s - 0.15, 1.5, zz - 0.15), (cx + s + 0.15, 6.0, zz + 0.15), IRON, "flat")
    for zz in (cz - 1.25, cz - 0.25, cz + 0.75):
        i.box((cx - 3.65, 1.5, zz - 0.15), (cx - 3.35, 6.0, zz + 0.15), IRON, "flat")
    for x in (cx - 2.5, cx + 2.5):
        for z in (cz - 2.5, cz + 2.5):
            i.cyl((x, 0, z), 0.9, 0.5, 1.5, WOOD, "flat")


# ----- funhouse with a mirror maze (clown mouth = front door)
def build_funhouse():
    b = new("Funhouse_Building", "Funhouse", 0.5)
    X0, X1, Z0, Z1, H = -25, 25, -112, -78, 18

    def wall(x, y, z, r, lo, hi):
        if y < 0.5:
            return S_checker(BLACK, CREAM, 2)(x, 0, z, r, lo, hi)
        if y > H - 1:
            return vary(DKPURPLE, r)
        return S_stripe(PURPLE, MUSTARD, 2.0, "xy" if abs(z - Z1) < 1.5 or abs(z - Z0) < 1.5 else "zy")(x, y, z, r, lo, hi)
    b.box((X0, 0, Z0), (X1, H, Z1), PURPLE, wall)
    b.carve((X0 + 1, 0.5, Z0 + 1), (X1 - 1, H - 1, Z1 - 1))
    for s in range(0, 50, 2):  # parapet
        b.box((X0 + s, H, Z1 - 1), (X0 + s + 1, H + 1.5, Z1), MUSTARD, "speck")
        b.box((X0 + s, H, Z0), (X0 + s + 1, H + 1.5, Z0 + 1), MUSTARD, "speck")
    for s in range(0, 34, 2):
        b.box((X0, H, Z0 + s), (X0 + 1, H + 1.5, Z0 + s + 1), MUSTARD, "speck")
        b.box((X1 - 1, H, Z0 + s), (X1, H + 1.5, Z0 + s + 1), MUSTARD, "speck")
    for sx in (-1, 1):  # front turrets
        b.cyl((sx * 25, 0, Z1), 3.5, 0, 24, TEAL, S_stripe(TEAL, CREAM, 2, "y"))
        b.cone(sx * 25, Z1, 24, 31, 4.5, 0.6, RED, S_ang(RED, CREAM, sx * 25, Z1, 8))
        b.ell((sx * 25, 32, Z1), (0.8, 0.8, 0.8), G_GREEN, "glow")
    # clown face on the facade; its open mouth is the door (12 wide, 12 high)
    FZ = Z1
    b.cyl((0, 13, 0), 10, FZ, FZ + 1.0, (226, 218, 200), "speck", axis="z")
    for sx in (-1, 1):
        b.ell((sx * 4, 17.5, FZ + 1.0), (1.8, 2.4, 0.6), BLACK, "flat")
        b.ell((sx * 3.6, 17.0, FZ + 1.4), (0.45, 0.55, 0.4), G_GREEN, "glow")  # small pupils looking inward
        b.box((sx * 4 - 0.5, 12.5, FZ + 1.0), (sx * 4 + 0.5, 15.5, FZ + 1.5), DKPURPLE, "flat")  # tear streaks
        b.box((sx * 4.5 - 0.5, 11.5, FZ + 1.0), (sx * 4.5, 13.0, FZ + 1.5), DKPURPLE, "flat")
        b.box((sx * 5.5 - 0.5, 9.0, FZ + 0.9), (sx * 5.5, 12.0, FZ + 1.6), DKRED, "flat")  # paint drips under the lip
        b.seg((sx * 2.2, 20.5, FZ + 1.2), (sx * 6, 21.8, FZ + 1.2), 0.5, DKRED, "flat")
        b.ell((sx * 11, 16, FZ + 0.2), (3.5, 4.5, 2.5), ORANGE, "speck")
        b.ell((sx * 6.8, 13.5, FZ + 1.0), (1.4, 1.0, 0.4), (200, 110, 120), "flat")
        b.box((sx * 6.5 - 0.5, 4.5, FZ + 0.9), (sx * 6.5 + 0.5, 12.5, FZ + 1.6), RED, "speck")  # lips
    b.ell((0, 14.5, FZ + 1.6), (1.8, 1.6, 1.2), RED, "speck")
    b.box((-7, 12, FZ + 0.9), (7, 13, FZ + 1.6), RED, "speck")
    b.carve((-6, 0.5, FZ - 1.5), (6, 12, FZ + 2))
    for x in (-5.5, -3.5, -1.5, 0.5, 2.5, 4.5):
        b.box((x, 10.5 - (0.5 if int(x) % 2 else 0), FZ), (x + 1, 12, FZ + 0.8), (236, 230, 206), "flat")
    b.cone(0, FZ + 0.5, 22.5, 28, 3.2, 0.4, DKPURPLE, S_stripe(DKPURPLE, MUSTARD, 1, "y"))
    b.ell((0, 28.6, FZ + 0.5), (0.7, 0.7, 0.7), G_RED, "glow")
    b.carve((-4, 0.5, Z0 - 0.5), (4, 12, Z0 + 1.5))  # back exit
    b.box((-5, 12, Z0 - 0.5), (5, 13, Z0), RED, "speck")

    m = new("Funhouse_Mirrors", "Funhouse", 0.5)
    rng = random.Random(7)
    C, R, S = 6, 4, 8  # cols along x, rows along z (row 0 at the front), cell size
    walls_v = {(c, r) for c in range(C - 1) for r in range(R)}  # wall east of cell (c, r)
    walls_h = {(c, r) for c in range(C) for r in range(R - 1)}  # wall north of cell (c, r)
    seen, stack = {(2, 0)}, [(2, 0)]
    while stack:
        c, r = stack[-1]
        nb = [(c + dc, r + dr) for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= c + dc < C and 0 <= r + dr < R and (c + dc, r + dr) not in seen]
        if not nb:
            stack.pop()
            continue
        n2 = rng.choice(nb)
        if n2[0] != c:
            walls_v.discard((min(c, n2[0]), r))
        else:
            walls_h.discard((c, min(r, n2[1])))
        seen.add(n2)
        stack.append(n2)
    walls_v.discard((2, 0))
    walls_v.discard((2, R - 1))
    for w in rng.sample(sorted(walls_v), 2) + []:
        walls_v.discard(w)
    for w in rng.sample(sorted(walls_h), 3):
        walls_h.discard(w)
    mx0, mz1 = -24, -79

    def mirror(x, y, z, r, lo, hi):
        if y < 1.2 or y > H - 2.2:
            return vary(GOLD, r)
        band = math.floor((x + z + y * 0.5) / 1.5) % 4 == 0
        return tones(MIRROR)[0] if band else (MIRROR if r > 0.06 else tones(MIRROR)[2])
    for c, r in walls_v:
        x = mx0 + S * (c + 1)
        m.box((x - 0.5, 0.5, mz1 - S * (r + 1) - 0.5), (x + 0.5, H - 1, mz1 - S * r + 0.5), MIRROR, mirror)
    for c, r in walls_h:
        z = mz1 - S * (r + 1)
        m.box((mx0 + S * c - 0.5, 0.5, z - 0.5), (mx0 + S * (c + 1) + 0.5, H - 1, z + 0.5), MIRROR, mirror)
    for c in range(C):
        for r in range(R):
            if hsh(c, r, 5) < 0.4:
                x, z = mx0 + S * c + 4, mz1 - S * r - 4
                m.box((x - 1, H - 1.5, z - 1), (x + 1, H - 1, z + 1), G_PURPLE, "glow")
    FUN_MAZE["v"], FUN_MAZE["h"] = sorted(walls_v), sorted(walls_h)


FUN_MAZE = {}


# ----- props: dead trees, crates, barrels, trash, benches, clown cutout
def tree(o, x, z, h, seed):
    rng = random.Random(seed)
    lean = (rng.uniform(-1.5, 1.5), rng.uniform(-1.5, 1.5))
    top = (x + lean[0], h, z + lean[1])
    o.seg((x, 0, z), top, 1.0, (60, 52, 50), "speck")
    o.cyl((x, 0, z), 1.8, 0, 0.8, (52, 46, 44), "speck")
    for k in range(5):
        t = rng.uniform(0.45, 0.95)
        sx, sy, sz = x + lean[0] * t, h * t, z + lean[1] * t
        a = rng.uniform(0, 2 * math.pi)
        L = rng.uniform(3, 6)
        e = (sx + math.cos(a) * L, sy + rng.uniform(1.5, 4), sz + math.sin(a) * L)
        o.seg((sx, sy, sz), e, 0.5, (66, 58, 54), "flat")
        a2 = a + rng.uniform(-1, 1)
        o.seg(e, (e[0] + math.cos(a2) * 2.5, e[1] + 1.8, e[2] + math.sin(a2) * 2.5), 0.4, (66, 58, 54), "flat")


def build_props():
    tr = new("Props_Trees", "Props", 0.5)
    for n, (x, z) in enumerate(((-135, 135), (-110, 60), (-138, -40), (-105, -100), (-60, -138), (40, -120), (135, -135),
                                (105, -75), (138, 30), (110, 70), (135, 120), (-70, 30), (60, 30), (-45, -70))):
        tree(tr, x, z, 11 + hsh(n) * 6, n + 5)
        TREES.append((x, z))
    p = new("Props_Clutter", "Props", 0.5)
    for x, z, n in ((50, 112, 3), (56, 116, 2), (-60, 116, 2), (-30, 50, 2), (34, 34, 2), (-40, -30, 3), (60, 20, 2), (-100, 20, 2),
                    (100, -60, 2), (-20, -120, 3), (135, -100, 2)):
        for s in range(n):
            ox, oz = (s % 2) * 3.2, (s // 2) * 3.2
            p.box((x + ox, 0, z + oz), (x + ox + 3, 3, z + oz + 3), WOOD, S_crate(WOOD))
            PROP_BOXES.append(((x + ox, 0, z + oz), (x + ox + 3, 3, z + oz + 3)))
        if n == 3:
            p.box((x + 1.5, 3, z), (x + 4.5, 6, z + 3), WOOD, S_crate(WOOD))
            PROP_BOXES.append(((x + 1.5, 3, z), (x + 4.5, 6, z + 3)))
    for x, z in ((-28, 30), (28, 76), (-60, -20), (70, 10), (-16, -60), (110, -110), (-128, 80)):
        p.cyl((x, 0, z), 1.3, 0, 3.4, (70, 80, 86), S_stripe((70, 80, 86), (56, 64, 70), 0.5, "y"))  # trash cans
        PROP_BOXES.append(((x - 1.2, 0, z - 1.2), (x + 1.2, 3.4, z + 1.2)))
    p.cyl((40, 1.3, 0), 1.3, -54, -50.6, (70, 80, 86), "speck", axis="z", rin=0.8)  # tipped trash can
    p.cyl((40, 1.3, 0), 1.3, -54, -53.5, (70, 80, 86), "speck", axis="z")
    for s in range(5):
        p.box((41 + s * 0.8, 0, -50 + s * 0.6), (41.6 + s * 0.8, 0.5, -49.4 + s * 0.6), (230, 220, 190), "flat")
    for a in (20, 70, 110, 160, 200, 250, 290, 340):  # plaza benches facing the carousel
        ra = math.radians(a)
        x, z = 26 * math.cos(ra), 26 * math.sin(ra)
        p.obox((x, 1.4, z), (2.5, 0.25, 0.8), ra + math.pi / 2, WOOD, "wood")
        PROP_OBOXES.append(((x + math.cos(ra) * 0.3, 1.6, z + math.sin(ra) * 0.3), (5, 3.2, 2.2), -math.degrees(ra + math.pi / 2)))
        p.obox((x + math.cos(ra) * 0.8, 2.4, z + math.sin(ra) * 0.8), (2.5, 0.8, 0.2), ra + math.pi / 2, WOOD, "wood")
        for s in (-2, 2):
            p.obox((x - math.sin(ra) * s, 0.6, z + math.cos(ra) * s), (0.25, 0.6, 0.6), ra + math.pi / 2, IRON, "flat")
    # clown photo cutout by the funhouse, face hole for pets
    cx, cz = 16, -70
    PROP_BOXES.append(((cx - 3, 0, cz - 0.5), (cx + 3, 10, cz + 1.5)))
    p.box((cx - 3, 0, cz - 0.25), (cx + 3, 10, cz + 0.25), (226, 218, 200), S_stripe(RED, YELLOW, 1.5, "xy"))
    p.ell((cx, 7.5, cz), (2.2, 2.2, 0.3), (226, 218, 200), "flat")
    p.cyl((cx, 7.5, 0), 1.1, cz - 1, cz + 1, None, axis="z")
    p.ell((cx - 2.3, 8.2, cz), (1.0, 1.4, 0.35), ORANGE, "flat")
    p.ell((cx + 2.3, 8.2, cz), (1.0, 1.4, 0.35), ORANGE, "flat")
    for x in (cx - 2.5, cx + 2.5):
        p.box((x - 0.25, 0, cz + 0.25), (x + 0.25, 4, cz + 1.5), WOOD_DK, "flat")
    # hay bales + a lost balloon tied to a pole
    for x, z in ((-50, 100), (-46, 100), (-48, 103), (64, -50), (-120, -60)):
        p.box((x, 0, z), (x + 3.5, 2.5, z + 2.5), (180, 150, 80), S_stripe((180, 150, 80), (150, 120, 60), 0.5, "y"))
        PROP_BOXES.append(((x, 0, z), (x + 3.5, 2.5, z + 2.5)))
    p.seg((13, 13.5, 52), (11, 22, 50), 0.4, GHOST, "flat")
    p.ell((11, 23.5, 50), (1.1, 1.4, 1.1), DKRED, "speck")



# ---------------------------------------------------------------- fill pass (2026-12-10): something in every corner
# New areas, each its own Blender collection so it can be imported on its own (art/glb/carnival/carnival_fill.glb):
#   Lamps      lamp posts along the loop path and cross paths, flood light towers on the edges
#   Swings     swing ride, west of the midway (-50, 28)
#   BumperCars bumper car pavilion, east field (88, 36)
#   GhostTrain ghost train dark ride, west strip (-84..-46, 64..82): walk in through the skull mouth, U-shaped tunnel, out the side door
#   FoodCourt  two food trucks + picnic tables, east strip
#   Coaster    wooden roller coaster "RATTLER", north-west; ramp up to the station platform (loot up there)
#   Camp       circus camp north-east: cage wagons (one broken open), caravans, campfire, washing line
#   Fortune    fortune teller tent (-30, -58) and the dunk tank (42, -92)
#   Outskirts  water tower, generator shed, trailers, old truck, billboards, pumpkin patches, tyre piles, light towers
# Colliders / lights / loot markers for these go to FILL_COLLIDERS / FILL_LIGHTS / FILL_MARKERS (also merged into the full lists).
# Keep clear of the old loot + patrol markers (tools/blender/make_carnival_portal_studio.py) and the paths.
FILL_SECTIONS = ("Stage", "Lamps", "Swings", "BumperCars", "GhostTrain", "FoodCourt", "Coaster", "Camp", "Fortune", "Outskirts")
FILL_COLLIDERS = []
FILL_LIGHTS = []
FILL_MARKERS = []  # (name, kind, x, z, fromY, tier), same shape as make_carnival_portal_studio.MARKERS

FONT.update({
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "D": ["11100", "10010", "10001", "10001", "10001", "10010", "11100"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
})


def fbox(name, lo, hi, yaw=0):
    c = [(lo[a] + hi[a]) / 2 for a in range(3)]
    sz = [abs(hi[a] - lo[a]) for a in range(3)]
    FILL_COLLIDERS.append(["box", name, [round(v, 3) for v in c], [round(v, 3) for v in sz], yaw])


def fobox(name, c, size, yaw_deg):
    FILL_COLLIDERS.append(["box", name, [round(v, 3) for v in c], [round(v, 3) for v in size], round(yaw_deg, 3)])


def fcyl(name, x, y0, z, h, d):
    FILL_COLLIDERS.append(["cyl", name, [round(x, 3), round(y0, 3), round(z, 3)], round(h, 3), round(d, 3)])


def fslab(name, lo, hi, w):
    FILL_COLLIDERS.append(["slab", name, [round(v, 3) for v in lo], [round(v, 3) for v in hi], w])


def fring(name, cx, cz, rin, rout, y0, y1, n, skip=None):
    r = (rin + rout) / 2
    seg = 2 * math.pi * r / n * 1.08
    for k in range(n):
        a = 360 * (k + 0.5) / n
        if skip and skip(a):
            continue
        ra = math.radians(a)
        fobox(name, (cx + r * math.cos(ra), (y0 + y1) / 2, cz + r * math.sin(ra)), (seg, y1 - y0, rout - rin), -(a + 90))


def flight(pos, rgb, rng, bright):
    FILL_LIGHTS.append([[round(v, 2) for v in pos], list(rgb), rng, bright])


def sign_text(o, s, cx, cy, cz, px, col, facing, depth=0.5, shade="glow"):
    """px must be a multiple of the object's cell size (use a 0.25 object for small text)."""
    """Line of pixel text centred on (cx, cy, cz), readable from the `facing` side ('+z', '-z', '+x', '-x')."""
    adv = 6 * px
    width = len(s) * adv - px
    u0 = -width / 2
    ytop = cy + 3.5 * px
    for n, ch in enumerate(s):
        if ch == " ":
            continue
        for row, bits in enumerate(FONT[ch]):
            for col_, b in enumerate(bits):
                if b != "1":
                    continue
                u = u0 + n * adv + col_ * px
                y = ytop - (row + 1) * px
                if facing == "+z":
                    o.box((cx + u, y, cz), (cx + u + px, y + px, cz + depth), col, shade)
                elif facing == "-z":
                    o.box((cx - u - px, y, cz - depth), (cx - u, y + px, cz), col, shade)
                elif facing == "+x":
                    o.box((cx, y, cz - u - px), (cx + depth, y + px, cz - u), col, shade)
                else:
                    o.box((cx - depth, y, cz + u), (cx, y + px, cz + u + px), col, shade)


def bulb(o, p, seed, cols=(G_WARM, G_RED, G_TEAL), s=0.35, dead_p=0.2):
    dead = hsh(*[int(v * 10) for v in p], seed) < dead_p
    c = DEADBULB if dead else cols[int(hsh(seed, int(p[0] * 7), int(p[2] * 7)) * len(cols)) % len(cols)]
    o.box((p[0] - s, p[1] - s, p[2] - s), (p[0] + s, p[1] + s, p[2] + s), c, "flat" if dead else "glow")


# ----- lamp posts + flood light towers
def lamp_post(o, x, z, seed, out=(0, 1)):
    o.box((x - 0.8, 0, z - 0.8), (x + 0.8, 0.8, z + 0.8), STONE, "speck")
    o.cyl((x, 0, z), 0.35, 0.8, 11, IRON, "flat")
    o.cyl((x, 0, z), 0.55, 0.8, 2.5, IRON, "flat")
    ax, az = x + out[0] * 1.6, z + out[1] * 1.6
    o.seg((x, 10.6, z), (ax, 10.6, az), 0.25, IRON, "flat")
    o.box((ax - 0.6, 8.6, az - 0.6), (ax + 0.6, 10.2, az + 0.6), BLACK, "flat")
    dead = hsh(seed, 77) < 0.2
    o.box((ax - 0.45, 8.8, az - 0.45), (ax + 0.45, 10.0, az + 0.45), DEADBULB if dead else G_LAMP, "flat" if dead else "glow")
    o.cone(ax, az, 10.2, 10.9, 0.9, 0.2, BLACK, "flat")
    fcyl("LampPost", x, 0, z, 11, 0.8)
    if not dead and hsh(seed, 3) < 0.6:
        flight((ax, 9.5, az), (255, 200, 120), 24, 1.2)


def flood_tower(o, x, z, face):
    for sx in (-1, 1):
        for sz in (-1, 1):
            o.seg((x + sx * 1.8, 0, z + sz * 1.8), (x + sx * 0.9, 26, z + sz * 0.9), 0.3, (70, 72, 92), S_rust((70, 72, 92)))
    for y in (6, 12, 18, 24):
        w = 1.8 - 0.9 * y / 26
        for a, b in (((-w, -w), (w, -w)), ((w, -w), (w, w)), ((w, w), (-w, w)), ((-w, w), (-w, -w))):
            o.seg((x + a[0], y, z + a[1]), (x + b[0], y, z + b[1]), 0.2, (70, 72, 92), "flat")
    o.box((x - 2.5, 26, z - 2.5), (x + 2.5, 26.5, z + 2.5), IRON, "flat")
    o.box((x - 2.5, 26.5, z - 2.5), (x + 2.5, 30, z - 2.2), IRON, "flat")
    fx, fz = face
    for n, (u, v) in enumerate(((-1.4, 28.6), (1.4, 28.6), (-1.4, 26.8), (1.4, 26.8))):
        cx_ = x + (u if fz else fx * 2.2)
        cz_ = z + (fz * 2.2 if fz else u)
        o.box((cx_ - 0.8, v - 0.8, cz_ - 0.8), (cx_ + 0.8, v + 0.8, cz_ + 0.8), BLACK, "flat")
        lx, lz = cx_ + fx * 0.85, cz_ + fz * 0.85
        if n == 3:
            o.box((lx - 0.55, v - 0.55, lz - 0.55), (lx + 0.55, v + 0.55, lz + 0.55), DEADBULB, "flat")
        else:
            o.box((lx - 0.55, v - 0.55, lz - 0.55), (lx + 0.55, v + 0.55, lz + 0.55), G_MOON, "glow")
    for sx in (-1, 1):
        for sz in (-1, 1):
            fcyl("FloodLeg", x + sx * 1.6, 0, z + sz * 1.6, 12, 0.8)
    flight((x + fx * 6, 26, z + fz * 6), (200, 225, 255), 60, 1.3)


LAMP_SPOTS = [((-131.5, z), (1, 0)) for z in (50, 10, -30, -70, -110)] + [((131.5, z), (-1, 0)) for z in (45, 0, -45, -110)] + \
    [((x, -136), (0, 1)) for x in (-95, -45, 45, 95)] + [((x, 58.5), (0, -1)) for x in (-50, -90, 50, 105)] + \
    [((-131.5, -125), (1, 0)), ((131.5, -125), (-1, 0))]


def build_lamps():
    o = new("Lamps_Posts", "Lamps", 0.5)
    for n, ((x, z), out) in enumerate(LAMP_SPOTS):
        lamp_post(o, x, z, n + 11, out)
    t = new("Lamps_FloodTowers", "Lamps", 0.5)
    for (x, z), face in (((-141, 0), (1, 0)), ((141, -25), (-1, 0)), ((0, -142), (0, 1)), ((-141, -100), (1, 0)), ((141, 90), (-1, 0))):
        flood_tower(t, x, z, face)


# ----- swing ride ("chair-o-plane")
SWX, SWZ = -50.0, 28.0


def build_swings():
    b = new("Swings_Base", "Swings", 0.5)
    b.cyl((SWX, 0, SWZ), 4.5, 0, 1.0, DECK, S_plank(DECK, "x"))
    b.cyl((SWX, 0, SWZ), 4.7, 0.8, 1.2, GOLD, "speck", rin=4.2)
    b.cyl((SWX, 0, SWZ), 1.6, 1.0, 19, PURPLE, S_stripe(PURPLE, GOLD, 1.5, "y"))
    b.box((SWX + 3, 1, SWZ - 2), (SWX + 4.4, 4.5, SWZ + 2), IRON, S_rust(IRON))  # motor box
    # low fence ring with a gate toward the path (south, +z)
    for a in range(0, 360, 10):
        if 75 <= a <= 105:
            continue
        ra = math.radians(a)
        x, z = SWX + 13.5 * math.cos(ra), SWZ + 13.5 * math.sin(ra)
        b.box((x - 0.25, 0, z - 0.25), (x + 0.25, 2.6, z + 0.25), IRON, "flat")
    b.cyl((SWX, 2.0, SWZ), 13.75, 2.0, 2.4, RED, "flat", rin=13.25, ang=(105, 75))
    b.cyl((SWX, 2.0, SWZ), 13.75, 1.0, 1.3, IRON, "flat", rin=13.25, ang=(105, 75))
    # control booth at the gate
    b.box((SWX + 6, 0, SWZ + 14.5), (SWX + 10, 6, SWZ + 18), TEAL, S_stripe(TEAL, CREAM, 1, "x"))
    b.carve((SWX + 6.5, 3, SWZ + 17.9), (SWX + 9.5, 5, SWZ + 18.2))
    b.box((SWX + 5.6, 6, SWZ + 14.1), (SWX + 10.4, 6.5, SWZ + 18.4), DKRED, "speck")
    b.box((SWX + 7.5, 3.6, SWZ + 17.6), (SWX + 8.2, 4.2, SWZ + 17.9), G_RED, "glow")
    fcyl("SwingTower", SWX, 0, SWZ, 19, 3.4)
    fcyl("SwingBase", SWX, 0, SWZ, 1, 9)
    fring("SwingFence", SWX, SWZ, 13.1, 13.9, 0, 3, 36, skip=lambda a: 72 <= a <= 108)
    fbox("SwingBooth", (SWX + 6, 0, SWZ + 14.5), (SWX + 10, 6.5, SWZ + 18))
    fbox("SwingMotor", (SWX + 3, 0, SWZ - 2), (SWX + 4.4, 4.5, SWZ + 2))

    r = new("Swings_Rotor", "Swings", 0.5, meta={"rotate": {"axis": "y", "pivot": [SWX, 0, SWZ]}})
    r.cone(SWX, SWZ, 19, 24, 11, 1.2, PURPLE, S_ang(PURPLE, MUSTARD, SWX, SWZ, 16), thick=1.0)
    r.cyl((SWX, 0, SWZ), 11.2, 18.2, 19.4, GOLD, S_ang(GOLD, MUSTARD, SWX, SWZ, 48), rin=10.2)
    r.cyl((SWX, 0, SWZ), 0.9, 24, 26, GOLD, "speck")
    r.ell((SWX, 26.8, SWZ), (0.9, 0.9, 0.9), G_RED, "glow")
    for a in range(0, 360, 12):
        ra = math.radians(a)
        bulb(r, (SWX + 11.5 * math.cos(ra), 18.0, SWZ + 11.5 * math.sin(ra)), 900 + a, (G_WARM, G_PURPLE))
    for n in range(12):
        ra = math.radians(n * 30 + 15)
        top = (SWX + 9.0 * math.cos(ra), 18.2, SWZ + 9.0 * math.sin(ra))
        dropped = n == 7
        bot = (SWX + 10.0 * math.cos(ra), 7.5 if not dropped else 0.6, SWZ + 10.0 * math.sin(ra))
        for side in (-1, 1):
            tx, tz = -math.sin(ra) * 0.7 * side, math.cos(ra) * 0.7 * side
            if dropped and side > 0:
                r.seg((top[0] + tx, top[1], top[2] + tz), (top[0] + tx * 1.2, 12, top[2] + tz * 1.2), 0.12, IRON, "flat")
                continue
            r.seg((top[0] + tx, top[1], top[2] + tz), (bot[0] + tx, bot[1] + 1.2, bot[2] + tz), 0.12, IRON, "flat")
        sc = (RED, TEAL, MUSTARD, PINK)[n % 4]
        r.obox((bot[0], bot[1] + 0.3, bot[2]), (0.8, 0.25, 0.8), -ra, sc, "speck")
        r.obox((bot[0] + math.cos(ra) * 0.75, bot[1] + 1.0, bot[2] + math.sin(ra) * 0.75), (0.15, 0.8, 0.8), -ra, sc, "speck")
    FILL_MARKERS.append(("F01", "Creature", SWX, SWZ - 8, 6, 1))
    flight((SWX, 16, SWZ), (190, 140, 255), 26, 1.2)


# ----- bumper cars pavilion
BCX0, BCX1, BCZ0, BCZ1 = 74.0, 102.0, 27.0, 45.0


def bumper_car(o, x, z, yaw, col, seed):
    o.obox((x, 0.9, z), (1.6, 0.4, 2.2), yaw, IRON, "flat")
    o.obox((x, 1.6, z), (1.4, 0.5, 2.0), yaw, col, "speck")
    ca, sa = math.cos(yaw), math.sin(yaw)

    def P(u, w):  # local (u across, w along) -> world
        return x + ca * u + sa * w, z - sa * u + ca * w
    bx, bz = P(0, -1.2)
    o.obox((bx, 2.5, bz), (1.4, 0.6, 0.35), yaw, col, "speck")
    sx_, sz_ = P(0, -0.5)
    o.obox((sx_, 2.2, sz_), (0.9, 0.2, 0.6), yaw, BLACK, "flat")
    wx, wz = P(0, 0.9)
    o.seg((wx, 2.0, wz), (wx, 2.8, wz), 0.12, IRON, "flat")
    o.obox((wx, 2.85, wz), (0.5, 0.08, 0.15), yaw + 0.4, BLACK, "flat")
    px_, pz_ = P(0, -1.5)
    o.seg((px_, 2.4, pz_), (px_, 13.3, pz_), 0.1, IRON, "flat")
    if hsh(seed, 5) < 0.4:
        o.box((px_ - 0.3, 13.0, pz_ - 0.3), (px_ + 0.3, 13.4, pz_ + 0.3), G_TEAL, "glow")


def build_bumper_cars():
    o = new("BumperCars_Hall", "BumperCars", 0.5)
    o.box((BCX0, 0, BCZ0), (BCX1, 0.5, BCZ1), (52, 52, 60), S_checker((52, 52, 60), (40, 40, 48), 2))
    for x0, x1, z0, z1 in ((BCX0, BCX1, BCZ0, BCZ0 + 0.6), (BCX0, BCX0 + 0.6, BCZ0, BCZ1), (BCX1 - 0.6, BCX1, BCZ0, BCZ1),
                           (BCX0, 85.0, BCZ1 - 0.6, BCZ1), (91.0, BCX1, BCZ1 - 0.6, BCZ1)):
        o.box((x0, 0.5, z0), (x1, 1.8, z1), MUSTARD, S_stripe(MUSTARD, BLACK, 1, "xz"))
    for x in (BCX0 + 0.5, 88.0, BCX1 - 0.5):
        for z in (BCZ0 + 0.5, BCZ1 - 0.5):
            o.box((x - 0.5, 0, z - 0.5), (x + 0.5, 14, z + 0.5), RED, S_stripe(RED, CREAM, 1.5, "y"))
            fbox("BumperPost", (x - 0.5, 0, z - 0.5), (x + 0.5, 14, z + 0.5))
    o.box((BCX0 - 0.5, 14, BCZ0 - 0.5), (BCX1 + 0.5, 15, BCZ1 + 0.5), DKPURPLE, "speck")
    o.box((BCX0 + 1, 13.5, BCZ0 + 1), (BCX1 - 1, 14, BCZ1 - 1), (40, 40, 48), S_checker((40, 40, 48), (64, 64, 72), 1))
    for z0, z1 in ((BCZ0 - 0.7, BCZ0 - 0.2), (BCZ1 + 0.2, BCZ1 + 0.7)):
        o.box((BCX0 - 0.7, 12.0, z0), (BCX1 + 0.7, 15.5, z1), RED, S_stripe(RED, CREAM, 1.5, "x"))
    for x0, x1 in ((BCX0 - 0.7, BCX0 - 0.2), (BCX1 + 0.2, BCX1 + 0.7)):
        o.box((x0, 12.0, BCZ0 - 0.7), (x1, 15.5, BCZ1 + 0.7), RED, S_stripe(RED, CREAM, 1.5, "z"))
    for x in range(int(BCX0), int(BCX1), 2):  # scallops
        o.carve((x + 1, 11.9, BCZ1 + 0.1), (x + 2, 12.5, BCZ1 + 0.8))
        o.carve((x + 1, 11.9, BCZ0 - 0.8), (x + 2, 12.5, BCZ0 - 0.1))
    # sign over the entrance (faces the cross path, +z)
    o.box((79, 15.5, BCZ1 - 0.2), (97, 19.5, BCZ1 + 0.3), BLACK, "flat")
    sign_text(o, "BUMPER CARS", 88, 17.5, BCZ1 + 0.3, 0.5, G_TEAL, "+z")
    for x in range(80, 97, 2):
        bulb(o, (x + 0.5, 19.9, BCZ1), 400 + x, (G_WARM, G_RED))
    cars = [(80, 32, 0.4, RED), (86, 38, 2.2, TEAL), (95, 31, -1.0, MUSTARD), (97, 40, 3.5, PINK), (81, 41, -2.4, LAV), (91, 35.5, 1.2, MINT)]
    for n, (x, z, yaw, col) in enumerate(cars):
        bumper_car(o, x, z, yaw, col, n)
        fobox("BumperCar", (x, 1.4, z), (3.3, 2.8, 4.6), -math.degrees(yaw))
    for x0, x1, z0, z1 in ((BCX0, BCX1, BCZ0, BCZ0 + 0.6), (BCX0, BCX0 + 0.6, BCZ0, BCZ1), (BCX1 - 0.6, BCX1, BCZ0, BCZ1),
                           (BCX0, 85.0, BCZ1 - 0.6, BCZ1), (91.0, BCX1, BCZ1 - 0.6, BCZ1)):
        fbox("BumperRail", (x0, 0, z0), (x1, 1.8, z1))
    fbox("BumperFloor", (BCX0, 0, BCZ0), (BCX1, 0.5, BCZ1))
    fbox("BumperRoof", (BCX0 - 0.5, 14, BCZ0 - 0.5), (BCX1 + 0.5, 15, BCZ1 + 0.5))
    FILL_MARKERS.append(("F02", "Relic", 88, 30, 6, 1))
    flight((88, 11, 36), (90, 255, 210), 24, 1.3)


# ----- ghost train dark ride
GX0, GX1, GZ0, GZ1, GH = -84.0, -46.0, 64.0, 82.0, 15.0


def build_ghost_train():
    o = new("GhostTrain_House", "GhostTrain", 0.5)
    wall = (60, 44, 74)
    sh = S_plank(wall, "x")
    o.box((GX0, 0, GZ0), (GX1, 0.5, GZ1), (40, 34, 44), "speck")
    o.box((GX0, 0, GZ1 - 1), (GX1, GH, GZ1), wall, sh)
    o.box((GX0, 0, GZ0), (GX0 + 1, GH, GZ1), wall, S_plank(wall, "z"))
    o.box((GX1 - 1, 0, GZ0), (GX1, GH, GZ1), wall, S_plank(wall, "z"))
    o.box((GX0 - 0.5, GH, GZ0 - 0.5), (GX1 + 0.5, GH + 1, GZ1 + 0.5), BLACK, "speck")
    # facade (north, faces the cross path): jagged top, big skull with the entrance in its mouth, exit door east
    o.box((GX0 - 1, 0, GZ0 - 1), (GX1 + 1, GH + 6, GZ0), DKPURPLE, S_plank(DKPURPLE, "x"))
    for x in range(int(GX0) - 1, int(GX1) + 1, 3):
        o.carve((x, GH + 3 + hsh(x, 2) * 3, GZ0 - 1.2), (x + 1.5, GH + 7, GZ0 + 0.2))
    sx, sz = -65.0, GZ0 - 1
    o.ell((sx, 13, sz), (9, 7.5, 1.5), GHOST, "speck")
    o.ell((sx - 3.5, 14, sz - 0.6), (2.2, 2.4, 1.2), BLACK, "flat")
    o.ell((sx + 3.5, 14, sz - 0.6), (2.2, 2.4, 1.2), BLACK, "flat")
    o.ell((sx - 3.5, 14, sz - 1.4), (0.8, 0.8, 0.5), G_GREEN, "glow")
    o.ell((sx + 3.5, 14, sz - 1.4), (0.8, 0.8, 0.5), G_GREEN, "glow")
    o.box((sx - 0.8, 10, sz - 1.6), (sx + 0.8, 11.5, sz - 0.4), BLACK, "flat")
    o.box((sx - 6, 0, sz - 1.6), (sx + 6, 8.5, sz + 1.2), GHOST, "speck")  # jaw
    for k in range(-5, 6, 2):
        o.box((sx + k - 0.4, 6.6, sz - 1.8), (sx + k + 0.4, 8.6, sz - 1.4), CREAM, "flat")
    o.carve((-74, 0.5, GZ0 - 3), (-56, 12.5, GZ0 + 0.5))  # entrance: the mouth, 18 wide x 12 high
    for k in range(-8, 9, 2):  # top teeth hang over the gap
        o.box((sx + k - 0.4, 11.2, sz - 1.4), (sx + k + 0.4, 12.5, sz - 0.9), CREAM, "flat")
    o.carve((-82.5, 0.5, GZ0 - 1.2), (-77.5, 12.5, GZ0 + 0.2))  # side door west (exit)
    o.box((-83, 12.5, GZ0 - 1.6), (-77, 13.2, GZ0 - 1.0), G_RED, "glow")
    sign_text(o, "GHOST TRAIN", -65, GH + 3.2, GZ0 - 1.0, 0.5, G_GREEN, "-z")
    o.box((-80, GH + 1.0, GZ0 - 1.1), (-50, GH + 5.4, GZ0 - 1.0), BLACK, "flat")
    # rails out front + two little cars (one stuck half inside)
    o.box((-82, 0, GZ0 - 4.2), (-48, 0.3, GZ0 - 3.8), IRON, "flat")
    o.box((-82, 0, GZ0 - 2.2), (-48, 0.3, GZ0 - 1.8), IRON, "flat")
    for x in range(-82, -48, 2):
        o.box((x, 0, GZ0 - 4.6), (x + 0.6, 0.2, GZ0 - 1.4), WOOD_DK, "flat")
    for cx_, col in ((-52, RED), (-67, PURPLE)):
        o.box((cx_ - 2.5, 0.3, GZ0 - 4.8), (cx_ + 2.5, 2.4, GZ0 - 1.2), col, "speck")
        o.box((cx_ - 2.5, 2.4, GZ0 - 4.8), (cx_ - 1.6, 4.0, GZ0 - 1.2), col, "speck")
        o.ell((cx_ - 2.8, 4.4, GZ0 - 3.0), (0.8, 0.9, 1.4), GHOST, "speck")
        o.box((cx_ - 3.4, 4.4, GZ0 - 3.6), (cx_ - 3.0, 4.8, GZ0 - 3.2), BLACK, "flat")
        o.box((cx_ - 3.4, 4.4, GZ0 - 2.8), (cx_ - 3.0, 4.8, GZ0 - 2.4), BLACK, "flat")
        fbox("GhostCar", (cx_ - 3.2, 0, GZ0 - 4.8), (cx_ + 2.5, 4.0, GZ0 - 1.2))
    # inside: a partition makes a U tunnel (in through the mouth, round the back, out the west door), spooky bits in the dark
    o.box((-73, 0.5, GZ0), (-72, GH, GZ1 - 7), wall, S_plank(wall, "z"))
    o.box((-58, 0.5, GZ0 + 6), (-57, GH, GZ1 - 1), wall, S_plank(wall, "z"))
    for x, z in ((-80, 74), (-52, 72), (-64, 79)):
        o.ell((x, 9, z), (0.5, 0.5, 0.5), G_GREEN, "glow")
        o.ell((x + 1.4, 9, z), (0.5, 0.5, 0.5), G_GREEN, "glow")
    o.box((-66, 0.5, 74.5), (-62, 2.0, 76.5), WOOD_DK, "wood")  # coffin, lid ajar
    o.obox((-63.5, 2.4, 75.5), (2.2, 0.25, 1.1), 0.3, WOOD, "wood")
    o.seg((-52, 0.5, 66), (-52, 7, 66), 0.3, GHOST, "flat")  # skeleton on a spring
    o.ell((-52, 8, 66), (1.1, 1.2, 1.1), GHOST, "speck")
    for k in range(4):
        o.box((-53.3, 4 + k * 0.8, 65.7), (-50.7, 4.3 + k * 0.8, 66.3), GHOST, "flat")
    o.box((-84 + 1, 0.5, 77), (-81, 6, 81), BLACK, "flat")
    o.ell((-82, 7, 79), (1.2, 2, 1.2), (90, 255, 160), "glow")  # a ghost hanging in the corner
    fbox("GhostWall", (GX0, 0, GZ1 - 1), (GX1, GH, GZ1))
    fbox("GhostWall", (GX0, 0, GZ0), (GX0 + 1, GH, GZ1))
    fbox("GhostWall", (GX1 - 1, 0, GZ0), (GX1, GH, GZ1))
    fbox("GhostRoof", (GX0 - 0.5, GH, GZ0 - 0.5), (GX1 + 0.5, GH + 1, GZ1 + 0.5))
    fbox("GhostFacade", (GX0 - 1, 0, GZ0 - 1), (-82.5, GH + 6, GZ0))
    fbox("GhostFacade", (-77.5, 0, GZ0 - 1), (-74, GH + 6, GZ0))
    fbox("GhostFacade", (-56, 0, GZ0 - 1), (GX1 + 1, GH + 6, GZ0))
    fbox("GhostFacade", (-82.5, 12.5, GZ0 - 1), (-77.5, GH + 6, GZ0))
    fbox("GhostFacade", (-74, 12.5, GZ0 - 1), (-56, GH + 6, GZ0))
    fbox("GhostPartition", (-73, 0, GZ0), (-72, GH, GZ1 - 7))
    fbox("GhostPartition", (-58, 0, GZ0 + 6), (-57, GH, GZ1 - 1))
    fbox("Coffin", (-66, 0, 74.5), (-62, 2.6, 76.5))
    FILL_MARKERS.append(("F03", "Creature", -65, 79, 6, 2))
    FILL_MARKERS.append(("F04", "Relic", -78, 72, 6, 2))
    flight((-65, 10, 73), (120, 255, 140), 20, 1.2)
    flight((-65, 14, GZ0 - 4), (120, 255, 140), 22, 1.4)


# ----- food court
def food_truck(o, sg, x, z, col, label, prop):
    """Truck along x, serving hatch on -z (toward the cross path)."""
    o.box((x - 7, 1.2, z - 3), (x + 4, 8.5, z + 3), col, S_stripe(col, CREAM, 1.5, "y"))
    o.box((x + 4, 1.2, z - 3), (x + 8, 6, z + 3), col, "speck")
    o.box((x + 4.3, 4, z - 3.1), (x + 7.6, 5.7, z - 2.9), GLASS, "flat")
    o.box((x + 7.9, 4, z - 2.6), (x + 8.1, 5.7, z + 2.6), GLASS, "flat")
    o.box((x + 7.8, 1.6, z - 2.6), (x + 8.3, 2.4, z + 2.6), IRON, "flat")
    for wx in (x - 5, x + 5.5):
        for wz in (z - 3, z + 2.4):
            o.cyl((wx, 1.2, 0), 1.2, wz - 0.3, wz + 0.6, BLACK, "flat", axis="z")
    o.carve((x - 5.5, 3.8, z - 3.2), (x + 2.5, 7.0, z - 2.6))
    o.box((x - 5.5, 3.8, z - 2.6), (x + 2.5, 7.0, z - 2.4), (230, 200, 120), "glow")
    o.box((x - 6, 3.4, z - 4.2), (x + 3, 3.8, z - 2.8), WOOD, "wood")
    o.ramp((x - 6.5, 7.2, z - 5.5), (x + 3.5, 7.2, z - 2.8), "z", 7.4, 8.6, RED, S_stripe(RED, CREAM, 1.5, "x"), thick=0.4)
    o.box((x - 9, 8.5, z - 0.4), (x + 6, 11.5, z + 0.4), BLACK, "flat")
    sign_text(sg, label, x - 1.5, 10, z - 0.4, 0.25, G_WARM, "-z", depth=0.25)
    if prop == "corndog":
        o.seg((x - 1.5, 11.5, z), (x - 1.5, 13.5, z), 0.3, TAN, "flat")
        o.cyl((x - 1.5, 0, z), 1.0, 13.5, 18.5, ORANGE, "speck")
        o.ell((x - 1.5, 18.5, z), (1.0, 0.8, 1.0), ORANGE, "speck")
    else:
        o.cyl((x - 1.5, 13.5, 0), 1.6, z - 3.5, z + 3.5, TAN, "speck", axis="z")
        o.cyl((x - 1.5, 14.2, 0), 1.0, z - 4, z + 4, DKRED, "speck", axis="z")
        o.box((x - 1.9, 15.1, z - 3), (x - 1.1, 15.4, z + 3), YELLOW, "flat")
        o.seg((x - 1.5, 11.5, z), (x - 1.5, 12.2, z), 0.3, IRON, "flat")
    fbox("FoodTruck", (x - 7, 0, z - 3), (x + 8, 8.5, z + 3))


def picnic_table(o, x, z, yaw, umbrella):
    o.obox((x, 2.4, z), (2.5, 0.2, 1.1), yaw, WOOD, "wood")
    for s in (-1.6, 1.6):
        ox, oz = math.sin(yaw) * s, math.cos(yaw) * s
        o.obox((x + ox, 1.4, z + oz), (2.5, 0.15, 0.4), yaw, WOOD, "wood")
    for s in (-2, 2):
        ox, oz = math.cos(yaw) * s, -math.sin(yaw) * s
        o.obox((x + ox, 1.2, z + oz), (0.2, 1.2, 1.6), yaw, WOOD_DK, "flat")
    fobox("PicnicTable", (x, 1.3, z), (5.2, 2.6, 4.2), -math.degrees(yaw))
    if umbrella:
        o.seg((x, 2.6, z), (x, 7.5, z), 0.15, IRON, "flat")
        o.cone(x, z, 6.4, 8.2, 3.6, 0.3, umbrella, S_ang(umbrella, CREAM, x, z, 8), thick=0.5)


def build_food_court():
    o = new("FoodCourt_Trucks", "FoodCourt", 0.5)
    sg = new("FoodCourt_Signs", "FoodCourt", 0.25)
    food_truck(o, sg, 52, 74, TEAL, "CORN DOGS", "corndog")
    food_truck(o, sg, 80, 76, MUSTARD, "HOT DOGS", "hotdog")
    t = new("FoodCourt_Tables", "FoodCourt", 0.5)
    for x, z, yaw, um in ((52, 64.5, 0.0, RED), (64, 66, 0.5, None), (72, 64, -0.2, PURPLE), (88, 66, 0.3, None), (99, 70, 1.2, TEAL)):
        picnic_table(t, x, z, yaw, um)
    t.obox((61.5, 0.6, 69), (2.5, 0.6, 1.1), 1.0, WOOD, "wood")  # a table knocked over
    fobox("PicnicTable", (61.5, 0.6, 69), (5.2, 1.2, 2.4), -math.degrees(1.0))
    for x, z in ((44, 66), (93, 62)):
        t.cyl((x, 0, z), 1.3, 0, 3.4, (70, 80, 86), S_stripe((70, 80, 86), (56, 64, 70), 0.5, "y"))
        fcyl("Bin", x, 0, z, 3.4, 2.6)
    for s in range(7):  # spilled popcorn boxes + cups
        x, z = 58 + s * 4.3, 70 + hsh(s, 1) * 4
        t.box((x, 0, z), (x + 0.7, 0.9, z + 0.7), RED if s % 2 else CREAM, "flat")
    lights = new("FoodCourt_Lights", "FoodCourt", 0.5)
    for a, b in (((44, 9, 70), (60, 9, 71)), ((60, 9, 71), (74, 9, 72)), ((74, 9, 72), (88, 9, 73))):
        string_lights(lights, a, b, 1.5, int(a[0]))
    for x, z in ((44, 70), (88, 73)):
        lights.cyl((x, 0, z), 0.3, 0, 9.2, WOOD_DK, "flat")
        fcyl("LightPole", x, 0, z, 9, 0.6)
    FILL_MARKERS.append(("F05", "Relic", 66, 70, 6, 1))
    flight((52, 6, 69), (255, 210, 140), 18, 1.2)
    flight((80, 6, 71), (255, 210, 140), 18, 1.2)


# ----- wooden roller coaster
CCX, CCZ, CRX, CRZ = -75.0, -103.0, 28.0, 14.0


def coaster_h(a):
    """Track height at oval angle a (degrees, 0 = east, 90 = south toward the station)."""
    a %= 360
    keys = [(0, 11), (60, 10), (120, 10), (195, 28), (240, 13), (285, 20), (330, 12), (360, 11)]
    for (a0, h0), (a1, h1) in zip(keys, keys[1:]):
        if a0 <= a <= a1:
            t = (a - a0) / (a1 - a0)
            t = t * t * (3 - 2 * t)
            return h0 + (h1 - h0) * t
    return 11


def coaster_pt(a):
    ra = math.radians(a)
    return CCX + CRX * math.cos(ra), coaster_h(a), CCZ + CRZ * math.sin(ra)


def build_coaster():
    tr = new("Coaster_Track", "Coaster", 0.5)
    sup = new("Coaster_Supports", "Coaster", 0.5)
    step = 4
    for a in range(0, 360, step):
        p, q = coaster_pt(a), coaster_pt(a + step)
        dx, dz = q[0] - p[0], q[2] - p[2]
        L = math.hypot(dx, dz)
        nx, nz = -dz / L, dx / L
        for s in (-1.4, 1.4):
            tr.seg((p[0] + nx * s, p[1] + 0.5, p[2] + nz * s), (q[0] + nx * s, q[1] + 0.5, q[2] + nz * s), 0.25, IRON, "flat")
        yaw = math.atan2(dx, dz)
        tr.obox((p[0], p[1], p[2]), (1.9, 0.25, 0.5), yaw, WOOD_DK, "flat")
        mid = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, (p[2] + q[2]) / 2)
        tr.obox(mid, (1.9, 0.25, 0.5), yaw, WOOD_DK, "flat")
        if a % 12 == 0:
            for s in (-1.6, 1.6):
                bx, bz = p[0] + nx * s, p[2] + nz * s
                sup.box((bx - 0.4, 0, bz - 0.4), (bx + 0.4, p[1] - 0.2, bz + 0.4), WOOD, "wood")
                fcyl("CoasterPost", bx, 0, bz, p[1] - 0.2, 0.9)
            for y in range(4, int(p[1]) - 1, 6):
                sup.seg((p[0] - nx * 1.6, y, p[2] - nz * 1.6), (p[0] + nx * 1.6, y + 5, p[2] + nz * 1.6), 0.25, WOOD_DK, "flat")
                sup.seg((p[0] + nx * 1.6, y, p[2] + nz * 1.6), (p[0] - nx * 1.6, y + 5, p[2] - nz * 1.6), 0.25, WOOD_DK, "flat")
        if a % 24 == 12 and 0 <= a <= 50 or 140 <= a <= 340 and a % 24 == 12:
            bulb(tr, (p[0] + nx * 2.2, p[1] + 1.0, p[2] + nz * 2.2), 500 + a, (G_WARM, G_RED))
    # chain on the lift hill
    for a in range(122, 194, 2):
        p = coaster_pt(a)
        tr.box((p[0] - 0.2, p[1] + 0.25, p[2] - 0.2), (p[0] + 0.2, p[1] + 0.5, p[2] + 0.2), BLACK, "flat")
    # station platform (south side) + a ramp down toward the diagonal path
    st = new("Coaster_Station", "Coaster", 0.5)
    st.box((-87, 8.5, -88.6), (-63, 9.5, -84), DECK, S_plank(DECK, "x"))
    for x in (-86.5, -75, -63.5):
        for z in (-88, -84.5):
            st.box((x - 0.5, 0, z - 0.5), (x + 0.5, 8.5, z + 0.5), WOOD, "wood")
            fbox("StationPost", (x - 0.5, 0, z - 0.5), (x + 0.5, 8.5, z + 0.5))
    st.box((-87, 9.5, -84.5), (-79, 11, -84), WOOD, "wood")
    st.box((-71, 9.5, -84.5), (-63, 11, -84), WOOD, "wood")
    st.ramp((-77, 0, -84), (-73, 0, -64), "z", 9.5, 0.0, DECK, S_plank(DECK, "x"))
    for x in (-77.3, -72.7):
        for z in range(-84, -64, 4):
            yy = 9.5 * (1 - (z + 84) / 20)
            st.box((x - 0.2, 0, z), (x + 0.2, yy + 2.2, z + 0.4), WOOD_DK, "flat")
        st.seg((x, 11.7, -84), (x, 2.2, -64), 0.2, WOOD, "flat")
    st.box((-86, 9.5, -88.4), (-84.8, 13.5, -84.2), WOOD, "wood")
    st.box((-65.2, 9.5, -88.4), (-64, 13.5, -84.2), WOOD, "wood")
    st.box((-87, 13.5, -89.5), (-63, 14.2, -83.5), RED, S_stripe(RED, CREAM, 1.5, "x"))
    st.box((-84, 14.2, -86.6), (-66, 18.4, -86.0), BLACK, "flat")
    sign_text(st, "RATTLER", -75, 16.3, -86.0, 0.5, G_RED, "+z")
    # cars: three at the station, one stuck at the top of the lift hill
    for n, a in enumerate((80, 90, 100, 195)):
        p, q = coaster_pt(a - 1.5), coaster_pt(a + 1.5)
        yaw = math.atan2(q[0] - p[0], q[2] - p[2])
        c = coaster_pt(a)
        col = (RED, RED, RED, TEAL)[n]
        tr.obox((c[0], c[1] + 1.4, c[2]), (1.3, 0.9, 1.7), yaw, col, "speck")
        tr.obox((c[0], c[1] + 2.0, c[2]), (1.1, 0.4, 0.5), yaw, BLACK, "flat")
    # a ticket hut under the ramp end
    st.box((-70, 0, -70), (-66, 6, -66), PURPLE, S_stripe(PURPLE, GOLD, 1, "x"))
    st.box((-70.4, 6, -70.4), (-65.6, 6.5, -65.6), GOLD, "speck")
    fbox("CoasterHut", (-70, 0, -70), (-66, 6.5, -66))
    fbox("StationDeck", (-87, 8.5, -88.6), (-63, 9.5, -84))
    fbox("StationRail", (-87, 9.5, -84.5), (-79, 11, -84))
    fbox("StationRail", (-71, 9.5, -84.5), (-63, 11, -84))
    fbox("StationRail", (-87, 9.5, -89), (-63, 11, -88.6))
    fslab("StationRamp", (-75, 0, -64), (-75, 9.5, -84.2), 4)
    fbox("StationRampRail", (-77.6, 0, -84), (-77.0, 11.7, -64))
    fbox("StationRampRail", (-73.0, 0, -84), (-72.4, 11.7, -64))
    FILL_MARKERS.append(("F06", "Creature", -75, -86.3, 14, 2))
    FILL_MARKERS.append(("F07", "Relic", -75, -103, 6, 2))
    flight((-75, 13, -86), (255, 120, 100), 20, 1.3)
    flight((-103, 31, -103), (255, 120, 100), 30, 1.2)


# ----- circus camp: cage wagons, caravans, campfire
def wheel(o, x, y, z, r, axis="z"):
    o.cyl((x, y, 0) if axis == "z" else (0, y, z), r, (z - 0.35) if axis == "z" else (x - 0.35), (z + 0.35) if axis == "z" else (x + 0.35),
          RED, S_ang(RED, GOLD, x, z, 8), axis=axis, rin=r - 0.4)
    o.cyl((x, y, 0) if axis == "z" else (0, y, z), r * 0.3, (z - 0.4) if axis == "z" else (x - 0.4), (z + 0.4) if axis == "z" else (x + 0.4),
          GOLD, "flat", axis=axis)
    for k in range(6):
        a = k * math.pi / 3
        if axis == "z":
            o.seg((x, y, z), (x + math.cos(a) * r, y + math.sin(a) * r, z), 0.15, GOLD, "flat")
        else:
            o.seg((x, y, z), (x, y + math.sin(a) * r, z + math.cos(a) * r), 0.15, GOLD, "flat")


def cage_wagon(o, x, z, col, broken, seed):
    """Wagon along x, barred side faces +z."""
    o.box((x - 6, 2, z - 2.8), (x + 6, 2.8, z + 2.8), WOOD_DK, "wood")
    o.box((x - 6, 2.8, z - 2.8), (x + 6, 9, z - 2.2), col, S_stripe(col, GOLD, 2, "x"))
    o.box((x - 6, 2.8, z - 2.8), (x - 5.4, 9, z + 2.8), col, "speck")
    o.box((x + 5.4, 2.8, z - 2.8), (x + 6, 9, z + 2.8), col, "speck")
    o.box((x - 6.4, 9, z - 3.2), (x + 6.4, 9.8, z + 3.2), col, "speck")
    o.box((x - 6.6, 9.8, z - 3.4), (x + 6.6, 10.3, z + 3.4), GOLD, "speck")
    for k in range(-5, 6, 2):
        o.ell((x + k, 10.6, z + 3.2), (0.6, 0.6, 0.3), GOLD, "flat")
    for k in range(12):
        bx = x - 5.2 + k * 0.95
        if broken and 3 <= k <= 6:
            if k in (3, 6):
                o.seg((bx, 2.8, z + 2.6), (bx + (1.2 if k == 3 else -1.2), 7, z + 4.2), 0.2, IRON, "flat")
            continue
        o.box((bx - 0.12, 2.8, z + 2.5), (bx + 0.12, 9, z + 2.75), IRON, "flat")
    if broken:
        o.obox((x + 2.5, 0.3, z + 5.5), (1.8, 0.2, 2.8), 0.6, IRON, "flat")  # torn cage door on the ground
        for k in range(4):
            o.ell((x - 1 + k * 1.5, 0.1, z + 6 + k * 1.8), (0.35, 0.1, 0.5), (90, 70, 60), "flat")  # paw prints leading away
    else:
        o.ell((x + 1, 3.6, z - 0.5), (1.4, 0.8, 1.0), (90, 76, 64), "speck")  # a sleeping heap of straw
    for wx in (x - 4, x + 4):
        for wz in (z - 3.1, z + 3.1):
            wheel(o, wx, 1.6, wz, 1.6)
    o.seg((x + 6, 2.2, z), (x + 10, 0.4, z), 0.2, WOOD, "flat")  # tongue
    fbox("CageWagon", (x - 6, 0, z - 3.2), (x + 6, 10.3, z + 3.2))
    if broken:
        fobox("CageDoor", (x + 2.5, 0.25, z + 5.5), (3.6, 0.5, 5.6), -math.degrees(0.6))


def caravan(o, x, z, col, yaw_x=True, lit=True):
    """Rounded caravan along x, door on +z."""
    o.box((x - 6, 1.6, z - 3), (x + 6, 7.5, z + 3), col, "speck")
    o.box((x - 6.05, 3.2, z - 3.05), (x + 6.05, 3.7, z + 3.05), CREAM, "flat")
    for k in range(5):  # rounded roof: stepped boxes
        w_ = 6.2 - k * k * 0.25
        d_ = 3.2 - k * k * 0.12
        o.box((x - w_, 7.5 + k * 0.5, z - d_), (x + w_, 8.0 + k * 0.5, z + d_), darker(col, 0.7) if k else CREAM, "speck")
    o.box((x + 1, 1.6, z + 2.9), (x + 3.2, 7, z + 3.1), WOOD_DK, "wood")
    o.box((x + 0.8, 0.0, z + 3.0), (x + 3.4, 0.8, z + 4.4), WOOD, "wood")
    o.box((x - 4, 4.2, z + 2.9), (x - 1, 6.2, z + 3.1), (240, 190, 90) if lit else GLASS, "glow" if lit else "flat")
    o.box((x - 4.3, 3.9, z + 3.0), (x - 0.7, 4.2, z + 3.3), CREAM, "flat")
    for wx in (x - 3,):
        for wz in (z - 3.1, z + 3.1):
            o.cyl((wx, 1.3, 0), 1.3, wz - 0.3, wz + 0.3, BLACK, "flat", axis="z")
    o.box((x + 5.5, 0, z - 2), (x + 6.0, 1.6, z + 2), STONE, "flat")  # block under the hitch
    fbox("Caravan", (x - 6, 0, z - 3), (x + 6, 10, z + 3))
    fbox("CaravanStep", (x + 0.8, 0, z + 3.0), (x + 3.4, 0.8, z + 4.4))


def build_camp():
    o = new("Camp_Wagons", "Camp", 0.5)
    cage_wagon(o, 60, -94, RED, False, 1)
    cage_wagon(o, 80, -90, TEAL, True, 2)
    cage_wagon(o, 99, -94, PURPLE, False, 3)
    c = new("Camp_Caravans", "Camp", 0.5)
    caravan(c, 63, -116, MINT, lit=True)
    caravan(c, 96, -114, PINK, lit=False)
    # washing line between the caravans: clown suit, socks, a cape
    c.seg((72, 0, -118), (72, 8, -118), 0.2, WOOD_DK, "flat")
    c.seg((87, 0, -118), (87, 8, -118), 0.2, WOOD_DK, "flat")
    for p, q in zip(catenary((72, 8, -118), (87, 8, -118), 1.0, 6), catenary((72, 8, -118), (87, 8, -118), 1.0, 6)[1:]):
        c.seg(p, q, 0.1, CREAM, "flat")
    for k, (col, h) in enumerate(((RED, 2.6), (YELLOW, 1.4), (TEAL, 2.0), (PURPLE, 3.0), (CREAM, 1.2))):
        x = 74.5 + k * 2.6
        y = 8 - 1.0 * 4 * ((x - 72) / 15) * (1 - (x - 72) / 15)
        c.box((x - 0.9, y - h, -118.15), (x + 0.9, y, -117.85), col, S_checker(col, CREAM, 0.5) if k == 0 else "speck")
    fcyl("WashPole", 72, 0, -118, 8, 0.5)
    fcyl("WashPole", 87, 0, -118, 8, 0.5)
    # campfire: stone ring, logs, embers, a pot on a tripod, logs to sit on
    f = new("Camp_Fire", "Camp", 0.5)
    FX, FZ = 80.0, -104.0
    for k in range(10):
        a = k * 2 * math.pi / 10
        f.ell((FX + 2.2 * math.cos(a), 0.4, FZ + 2.2 * math.sin(a)), (0.7, 0.5, 0.6), STONE, "speck")
    f.seg((FX - 1.4, 0.5, FZ - 0.6), (FX + 1.4, 0.5, FZ + 0.6), 0.4, WOOD_DK, "flat")
    f.seg((FX - 0.6, 0.5, FZ + 1.4), (FX + 0.6, 0.5, FZ - 1.4), 0.4, WOOD_DK, "flat")
    f.ell((FX, 0.9, FZ), (0.9, 0.5, 0.9), (255, 120, 40), "glow")
    f.ell((FX, 1.8, FZ), (0.5, 0.7, 0.5), (255, 200, 80), "glow")
    for a in (0, 2.1, 4.2):
        f.seg((FX + 2.4 * math.cos(a), 0, FZ + 2.4 * math.sin(a)), (FX, 4.6, FZ), 0.15, IRON, "flat")
    f.seg((FX, 4.6, FZ), (FX, 3.2, FZ), 0.08, IRON, "flat")
    f.cyl((FX, 0, FZ), 0.9, 2.2, 3.2, BLACK, "flat")
    for a, yaw in ((0.5, 1.0), (2.4, -0.4), (4.0, 0.9)):
        lx, lz = FX + 5 * math.cos(a), FZ + 5 * math.sin(a)
        f.obox((lx, 0.6, lz), (1.8, 0.6, 0.6), yaw, WOOD, "wood")
        fobox("SitLog", (lx, 0.6, lz), (3.8, 1.2, 1.4), -math.degrees(yaw))
    fcyl("FirePit", FX, 0, FZ, 1.0, 5.6)
    # generator + cables
    f.box((106, 0, -104), (111, 4, -100), MUSTARD, S_rust(MUSTARD))
    f.cyl((108.5, 0, -102), 0.5, 4, 6, IRON, "flat")
    f.seg((106, 1, -102), (90, 0.2, -110), 0.2, BLACK, "flat")
    f.seg((106, 1, -102), (68, 0.2, -110), 0.2, BLACK, "flat")
    fbox("Generator", (106, 0, -104), (111, 4, -100))
    # a "DANGER" style sign: KEEP AWAY
    f.box((53, 0, -84), (53.5, 6.5, -83.5), WOOD_DK, "flat")
    ks = new("Camp_Sign", "Camp", 0.25)
    ks.box((46.5, 4.2, -84.25), (60, 6.75, -84.0), CREAM, "speck")
    sign_text(ks, "KEEP AWAY", 53.25, 5.5, -84.0, 0.25, DKRED, "+z", depth=0.25, shade="flat")
    fcyl("SignPost", 53.25, 0, -83.75, 6.5, 0.6)
    FILL_MARKERS.append(("F08", "Creature", 82, -84, 6, 3))
    FILL_MARKERS.append(("F09", "Relic", 72, -104, 6, 3))
    flight((FX, 4, FZ), (255, 140, 60), 26, 1.8)
    flight((80, 12, -92), (255, 200, 120), 20, 1.0)


# ----- fortune teller tent + dunk tank
def build_fortune():
    o = new("Fortune_Tent", "Fortune", 0.5)
    X, Z = -30.0, -58.0
    o.cyl((X, 0, Z), 6.5, 0, 8, PURPLE, S_ang(PURPLE, GOLD, X, Z, 16), rin=6.0)
    o.cone(X, Z, 8, 14, 7.2, 0.6, PURPLE, S_ang(PURPLE, GOLD, X, Z, 16), thick=0.8)
    o.cyl((X, 0, Z), 7.3, 7.6, 8.4, GOLD, "speck", rin=6.6)
    o.carve((X + 4, 0.1, Z - 2.2), (X + 7.5, 6.5, Z + 2.2))  # door facing the path (+x)
    o.ell((X, 14.6, Z), (0.7, 0.7, 0.7), G_PURPLE, "glow")
    o.cyl((X, 0, Z), 5.9, 0, 0.3, DKRED, "speck")  # rug
    o.cyl((X, 0, Z), 1.4, 0.3, 2.6, WOOD_DK, "wood")
    o.cyl((X, 0, Z), 1.8, 2.6, 2.9, DKPURPLE, "speck")
    o.ell((X, 3.6, Z), (0.8, 0.8, 0.8), (190, 140, 255), "glow")
    o.box((X - 4, 0.3, Z - 1), (X - 2.6, 3.8, Z + 1), DKRED, "speck")  # her chair (empty)
    for k, a in enumerate((0.8, 2.0, 3.6, 5.0)):
        o.cyl((X + 5.2 * math.cos(a), 0, Z + 5.2 * math.sin(a)), 0.25, 0.3, 1.6, CREAM, "flat")
        o.box((X + 5.2 * math.cos(a) - 0.15, 1.6, Z + 5.2 * math.sin(a) - 0.15), (X + 5.2 * math.cos(a) + 0.15, 2.0, Z + 5.2 * math.sin(a) + 0.15),
              G_WARM, "glow")
    # sign on a post by the door
    o.box((X + 9, 0, Z + 3.5), (X + 9.5, 7, Z + 4)  , WOOD_DK, "flat")
    fs = new("Fortune_Sign", "Fortune", 0.25)
    fs.box((X + 9.5, 5, Z - 2.25), (X + 9.75, 7.5, Z + 10.25), BLACK, "flat")
    sign_text(fs, "FORTUNES", X + 9.75, 6.25, Z + 4.0, 0.25, G_PURPLE, "+x", depth=0.25)
    fring("FortuneWall", X, Z, 6.0, 6.6, 0, 8, 24, skip=lambda a: a <= 22 or a >= 338)
    fcyl("FortuneTable", X, 0, Z, 2.9, 3.6)
    fbox("FortuneChair", (X - 4, 0, Z - 1), (X - 2.6, 3.8, Z + 1))
    fbox("FortuneRoof", (X - 5, 8, Z - 5), (X + 5, 9, Z + 5))
    fcyl("SignPost", X + 9.25, 0, Z + 3.75, 7, 0.6)
    FILL_MARKERS.append(("F10", "Relic", X + 2, Z + 3.4, 6, 3))
    flight((X, 6, Z), (190, 140, 255), 16, 1.4)

    d = new("Fortune_DunkTank", "Fortune", 0.5)
    X, Z = 42.0, -92.0
    d.box((X - 4.5, 0, Z - 3.5), (X + 4.5, 1, Z + 3.5), WOOD_DK, "wood")
    d.box((X - 3.5, 1, Z - 3), (X + 3.5, 7, Z + 3), IRON, "flat")
    d.carve((X - 3, 2, Z + 2.5), (X + 3, 6.5, Z + 3.1))
    d.box((X - 3, 2, Z + 2.6), (X + 3, 6.5, Z + 2.8), (70, 120, 130), "flat")
    d.box((X - 3, 1, Z - 2.5), (X + 3, 5.5, Z + 2.5), (40, 110, 110), "speck")
    d.box((X - 2.5, 8.5, Z - 1), (X + 2.5, 9, Z + 1), WOOD, "wood")
    d.box((X - 3.5, 7, Z - 3), (X - 3, 14, Z - 2.5), IRON, "flat")
    d.box((X + 3, 7, Z - 3), (X + 3.5, 14, Z - 2.5), IRON, "flat")
    d.box((X - 3.5, 14, Z - 3.2), (X + 3.5, 16.5, Z - 2.6), RED, S_stripe(RED, CREAM, 1, "x"))
    ds = new("Fortune_DunkSign", "Fortune", 0.25)
    sign_text(ds, "DUNK", X, 15.25, Z - 2.5, 0.25, G_WARM, "+z", depth=0.25)
    d.seg((X + 3.5, 6, Z + 1), (X + 7, 6, Z + 1), 0.2, IRON, "flat")  # target arm
    d.cyl((X + 7.6, 6, 0), 1.3, Z + 0.8, Z + 1.2, RED, "flat", axis="z")
    d.cyl((X + 7.6, 6, 0), 0.9, Z + 0.7, Z + 1.3, CREAM, "flat", axis="z")
    d.cyl((X + 7.6, 6, 0), 0.45, Z + 0.6, Z + 1.4, RED, "flat", axis="z")
    d.ell((X + 1.2, 3.2, Z + 0.8), (0.6, 0.6, 0.6), RED, "flat")  # clown nose floating in the water
    for k in range(3):
        d.ell((X + 9 + k, 0.5, Z + 4 + (k % 2)), (0.5, 0.5, 0.5), (230, 220, 190), "flat")
    fbox("DunkTank", (X - 4.5, 0, Z - 3.5), (X + 4.5, 9, Z + 3.5))
    fbox("DunkFrame", (X - 3.5, 7, Z - 3.2), (X + 3.5, 16.5, Z - 2.5))
    FILL_MARKERS.append(("F13", "Relic", X, Z + 6.5, 6, 3))


# ----- outskirts: water tower, shed, trailers, truck, billboards, pumpkins, tyres
def billboard(o, x, z, facing, art):
    """Board 16 wide x 8 high on two posts; facing '+x', '-x', '+z' or '-z'."""
    along_x = facing in ("+z", "-z")
    for s in (-5, 5):
        px_, pz_ = (x + s, z) if along_x else (x, z + s)
        o.box((px_ - 0.4, 0, pz_ - 0.4), (px_ + 0.4, 15, pz_ + 0.4), WOOD_DK, "wood")
        fcyl("BillboardPost", px_, 0, pz_, 15, 0.9)
    d = 0.3
    if along_x:
        lo, hi = (x - 8, 7, z - d), (x + 8, 15, z + d)
    else:
        lo, hi = (x - d, 7, z - 8), (x + d, 15, z + 8)
    o.box(lo, hi, CREAM, "speck")
    sgn = 1 if facing[0] == "+" else -1
    f0, f1 = (d, d + 0.5) if sgn > 0 else (-d - 0.5, -d)  # 0.5 deep so the 0.5 voxel grid keeps it

    def face_box(u0, v0, u1, v1, col, shade="speck"):
        if along_x:
            o.box((x + u0 * sgn, v0, z + f0), (x + u1 * sgn, v1, z + f1), col, shade)
        else:
            o.box((x + f0, v0, z - u0 * sgn), (x + f1, v1, z - u1 * sgn), col, shade)

    if art == "clown":
        face_box(-7.5, 7.5, 7.5, 14.5, PURPLE)
        face_box(-3, 8.5, 3, 13.5, GHOST)
        face_box(-2, 11.5, -1, 12.5, BLACK, "flat")
        face_box(1, 11.5, 2, 12.5, BLACK, "flat")
        face_box(-0.6, 10.2, 0.6, 11.2, RED, "flat")
        face_box(-2, 9.0, 2, 9.6, RED, "flat")
        face_box(-5, 11, -3, 14, ORANGE)
        face_box(3, 11, 5, 14, ORANGE)
    elif art == "wheel":
        face_box(-7.5, 7.5, 7.5, 14.5, TEAL)
        for k in range(8):
            a = k * math.pi / 4
            face_box(-0.3 + 3 * math.cos(a), 10.7 + 3 * math.sin(a), 0.3 + 3 * math.cos(a), 11.3 + 3 * math.sin(a), GOLD, "flat")
        face_box(-0.5, 10.5, 0.5, 11.5, GOLD, "flat")
    else:
        face_box(-7.5, 7.5, 7.5, 14.5, DKRED)
        face_box(-6, 9, 6, 13, CREAM)
        face_box(-1, 9.5, 1, 12.5, DKRED, "flat")
    if hsh(int(x), int(z)) < 0.6:  # a torn corner
        if along_x:
            o.carve((x + 5, 13, z - 1), (x + 8.1, 15.1, z + 1))
        else:
            o.carve((x - 1, 13, z + 5), (x + 1, 15.1, z + 8.1))


def pumpkin_patch(o, cx, cz, n, seed):
    rng = random.Random(seed)
    for k in range(n):
        x, z = cx + rng.uniform(-6, 6), cz + rng.uniform(-6, 6)
        s = rng.uniform(0.7, 1.4)
        jack = rng.random() < 0.3
        o.ell((x, 0.6 * s, z), (1.0 * s, 0.7 * s, 1.0 * s), ORANGE, S_ang(ORANGE, darker(ORANGE, 0.8), x, z, 8))
        o.seg((x, 1.3 * s, z), (x + 0.2, 1.7 * s, z), 0.15, (70, 90, 40), "flat")
        if jack:
            o.box((x - 0.5 * s, 0.6 * s, z + 0.85 * s), (x - 0.15 * s, 0.9 * s, z + 1.1 * s), (255, 200, 80), "glow")
            o.box((x + 0.15 * s, 0.6 * s, z + 0.85 * s), (x + 0.5 * s, 0.9 * s, z + 1.1 * s), (255, 200, 80), "glow")
    for k in range(6):  # vines
        a = rng.uniform(0, 6.28)
        o.seg((cx, 0.1, cz), (cx + 7 * math.cos(a), 0.1, cz + 7 * math.sin(a)), 0.15, (60, 80, 40), "flat")
    fcyl("Pumpkins", cx, 0, cz, 1.4, 8)


def tyre_pile(o, x, z, n):
    for k in range(n):
        ox, oz = (k % 2) * 1.2 - 0.6, 0
        o.cyl((x + ox, 0, z + oz), 1.4, k * 0.8, k * 0.8 + 0.8, BLACK, "flat", rin=0.7)
    fcyl("Tyres", x, 0, z, n * 0.8, 3.2)


def build_outskirts():
    w = new("Outskirts_WaterTower", "Outskirts", 0.5)
    X, Z = -105.0, 139.0
    for sx in (-1, 1):
        for sz in (-1, 1):
            w.seg((X + sx * 4, 0, Z + sz * 4), (X + sx * 3, 22, Z + sz * 3), 0.4, (70, 72, 92), S_rust((70, 72, 92)))
            fcyl("TowerLeg", X + sx * 3.7, 0, Z + sz * 3.7, 18, 1.0)
        w.seg((X + sx * 3.8, 6, Z - 3.8), (X - sx * 3.6, 14, Z - 3.6), 0.2, (70, 72, 92), "flat")
        w.seg((X - 3.8, 6, Z + sx * 3.8), (X - 3.6, 14, Z - sx * 3.6), 0.2, (70, 72, 92), "flat")
    w.cyl((X, 0, Z), 5.5, 22, 31, CREAM, S_stripe(CREAM, (200, 190, 160), 2, "y"))
    w.cyl((X, 0, Z), 5.7, 25.5, 27.5, RED, "speck")
    w.cone(X, Z, 31, 34.5, 6.0, 0.6, DKRED, "speck")
    w.cyl((X, 0, Z), 6.4, 21.5, 22.0, IRON, "flat", rin=5.6)
    for y in range(1, 22, 1):
        w.box((X - 4.9, y, Z - 1), (X - 4.7, y + 0.2, Z + 1), IRON, "flat")
    w.box((X - 5, 0, Z - 1.1), (X - 4.8, 22, Z - 0.9), IRON, "flat")
    w.box((X - 5, 0, Z + 0.9), (X - 4.8, 22, Z + 1.1), IRON, "flat")
    w.cyl((X, 0, Z), 0.6, 0, 22, (70, 72, 92), "flat")
    w.box((X + 2, 28, Z - 5.8), (X + 3, 30, Z - 5.5), (40, 110, 110), "flat")  # a leak stain

    s = new("Outskirts_Shed", "Outskirts", 0.5)
    X, Z = 100.0, 140.0
    s.box((X - 6, 0, Z - 4), (X + 6, 8, Z + 4), WOOD, S_plank(WOOD, "x"))
    s.ramp((X - 6.5, 8, Z - 4.8), (X + 6.5, 8, Z + 4.8), "z", 8.0, 10.0, IRON, S_rust_block(IRON), thick=0.6)
    s.carve((X - 2, 0.1, Z - 4.2), (X + 2, 7, Z - 3.5))
    s.box((X - 2, 0, Z - 3.6), (X + 2, 7, Z - 3.4), BLACK, "flat")
    s.box((X - 1.5, 4, Z - 3.8), (X + 1.5, 5.5, Z - 3.6), MUSTARD, "flat")  # warning plate
    s.box((X + 7, 0, Z - 3), (X + 12, 4.5, Z + 1), MUSTARD, S_rust(MUSTARD))  # big generator
    s.cyl((X + 10, 0, Z - 1), 0.6, 4.5, 8, IRON, "flat")
    s.ell((X + 10, 8.8, Z - 1), (0.9, 0.6, 0.9), (60, 60, 70), "flat")
    s.box((X + 7.6, 3, Z - 3.1), (X + 8.4, 3.6, Z - 3.0), G_GREEN, "glow")
    s.seg((X + 7, 1, Z - 1), (X - 40, 0.2, Z - 8), 0.25, BLACK, "flat")
    fbox("Shed", (X - 6, 0, Z - 4), (X + 6, 10, Z + 4))
    fbox("Generator", (X + 7, 0, Z - 3), (X + 12, 4.5, Z + 1))
    flight((X + 8, 5, Z - 4), (160, 255, 100), 14, 1.0)

    t = new("Outskirts_Trailers", "Outskirts", 0.5)
    caravan(t, -122, 104, TAN, lit=True)
    caravan(t, -126, 122, LAV, lit=False)
    t.box((-114, 0, 112), (-111, 2.4, 115), WOOD, S_crate(WOOD))
    fbox("Crate", (-114, 0, 112), (-111, 2.4, 115))
    for k in range(3):  # little fence of lawn flamingos (ghostly white)
        x = -112 + k * 1.6
        t.seg((x, 0, 108), (x, 1.6, 108), 0.08, GHOST, "flat")
        t.ell((x, 2.1, 108), (0.35, 0.5, 0.6), GHOST, "flat")
    # old pickup truck + a broken prize wheel in the bed
    X, Z = 103.0, 108.0
    t.box((X - 6, 1.2, Z - 2.6), (X + 6, 3.2, Z + 2.6), (96, 120, 110), S_rust((96, 120, 110)))
    t.box((X + 1, 3.2, Z - 2.4), (X + 5, 6.2, Z + 2.4), (96, 120, 110), S_rust((96, 120, 110)))
    t.box((X + 1.5, 4.2, Z - 2.5), (X + 4.5, 5.8, Z + 2.5), GLASS, "flat")
    t.box((X + 5.0, 4.2, Z - 2.0), (X + 5.1, 5.8, Z + 2.0), GLASS, "flat")
    t.carve((X - 5.6, 2.2, Z - 2.2), (X + 0.6, 3.3, Z + 2.2))
    for wx in (X - 3.8, X + 3.8):
        for wz in (Z - 2.6, Z + 2.3):
            t.cyl((wx, 1.2, 0), 1.2, wz - 0.1, wz + 0.4, BLACK, "flat", axis="z")
    t.cyl((X - 2.5, 5.2, 0), 3.0, Z - 0.3, Z + 0.3, CREAM, S_ang(RED, CREAM, X - 2.5, 0, 10, axis="z", cy=5.2), axis="z")
    t.box((X + 5.8, 1.6, Z - 1.6), (X + 6.2, 2.4, Z - 0.8), (255, 230, 150), "glow")
    fbox("Pickup", (X - 6, 0, Z - 2.6), (X + 6, 6.2, Z + 2.6))

    b = new("Outskirts_Billboards", "Outskirts", 0.5)
    billboard(b, -141, -68, "+x", "clown")
    billboard(b, 141, 62, "-x", "wheel")
    billboard(b, -95, -142, "+z", "ticket")
    billboard(b, 95, -142, "+z", "clown")
    billboard(b, -141, 30, "+x", "ticket")

    p = new("Outskirts_Pumpkins", "Outskirts", 0.5)
    for (x, z), seed in (((-140, 55), 1), ((140, -65), 2), ((45, -141), 3), ((-40, -142), 4), ((140, 15), 5)):
        pumpkin_patch(p, x, z, 9, seed)
    for x, z, n in ((-142, -142, 4), (-138, -140, 3), (142, 142, 4), (138, 143, 2), (-141, -15, 3), (60, 141, 3)):
        tyre_pile(p, x, z, n)
    # broken carousel horse lying in the north-west corner
    p.obox((-134, 1.2, -137), (2.6, 1.0, 0.9), 0.5, CREAM, S_stripe(CREAM, GOLD, 0.8, "xz"))
    p.seg((-136, 1, -135.6), (-138.5, 0.4, -134.2), 0.3, CREAM, "flat")
    p.seg((-132, 1, -138.2), (-130.5, 0.4, -140.5), 0.3, CREAM, "flat")
    p.ell((-131.4, 1.4, -139.0), (1.0, 1.1, 0.7), CREAM, "speck")
    p.seg((-134, 1.2, -137), (-134, 6, -136), 0.25, GOLD, "flat")
    fobox("Horse", (-134, 1.2, -137), (6.0, 2.4, 2.4), -math.degrees(0.5))
    # lost & found heap of plush toys in the south-east corner
    rng = random.Random(9)
    for k in range(14):
        x, z = 136 + rng.uniform(-3, 3), 132 + rng.uniform(-3, 3)
        col = darker((LAV, MINT, PINK, TAN, GHOST)[k % 5], 0.8)
        y = rng.uniform(0.6, 2.2)
        p.ell((x, y, z), (0.8, 0.8, 0.8), col, "speck")
        p.ell((x, y + 1.0, z), (0.6, 0.55, 0.55), col, "speck")
    fcyl("PlushHeap", 136, 0, 132, 2.6, 7)
    FILL_MARKERS.append(("F11", "Creature", -115, 118, 6, 1))
    FILL_MARKERS.append(("F12", "Relic", 103, 117, 6, 1))
    FILL_MARKERS.append(("F14", "Creature", -128, -134, 6, 3))
    flight((-122, 6, 108), (255, 200, 120), 16, 1.0)


# ----- puppet show stage (west field)
def build_stage():
    o = new("Stage_Puppets", "Stage", 0.5)
    X, Z = -100.0, 40.0
    o.box((X - 8, 0, Z - 5), (X + 8, 3, Z + 3), WOOD_DK, S_plank(WOOD_DK, "x"))
    o.box((X - 8, 3, Z - 5), (X + 8, 3.3, Z + 3), DECK, S_plank(DECK, "x"))
    for sx in (-1, 1):
        o.box((X + sx * 7.5 - 0.6, 3, Z - 5), (X + sx * 7.5 + 0.6, 15, Z - 3.8), RED, S_stripe(RED, GOLD, 1.5, "y"))
        o.box((X + sx * 7.5 - 0.6, 3, Z + 1.8), (X + sx * 7.5 + 0.6, 15, Z + 3), RED, S_stripe(RED, GOLD, 1.5, "y"))
        o.box((X + sx * 4.5 - 2.4, 4, Z + 2.0), (X + sx * 4.5 + 2.4, 13.5, Z + 2.6), DKRED, S_stripe(DKRED, RED, 0.5, "x"))  # curtains, half open
    o.box((X - 8.5, 13.5, Z - 5.5), (X + 8.5, 16, Z + 3.5), DKPURPLE, "speck")
    o.box((X - 8.5, 16, Z + 2.5), (X + 8.5, 19, Z + 3.0), GOLD, "speck")
    o.ell((X, 18.5, Z + 3.1), (1.5, 1.5, 0.3), G_MOON, "glow")
    o.box((X - 2, 3.3, Z + 1), (X + 2, 7, Z + 2), WOOD, "wood")  # puppet booth
    for k, col in ((-1, PINK), (1, TEAL)):  # two puppets slumped over the booth edge
        o.ell((X + k * 1.0, 7.6, Z + 1.5), (0.6, 0.6, 0.6), col, "speck")
        o.seg((X + k * 1.0, 8.2, Z + 1.5), (X + k * 1.0, 13.5, Z + 1.5), 0.05, CREAM, "flat")
    for k in range(6):
        o.box((X - 7.5 + k * 3, 3.3, Z - 5.2), (X - 6.9 + k * 3, 3.9, Z - 4.8), DEADBULB if k == 2 else G_WARM, "flat" if k == 2 else "glow")
    o.ramp((X - 3, 0, Z - 11), (X + 3, 0, Z - 5), "z", 0.0, 3.0, DECK, S_plank(DECK, "x"))
    for r_, n in ((-13, 4), (-16, 5)):  # benches for the audience (facing south toward the stage)
        for k in range(n):
            x = X - (n - 1) * 3.5 + k * 7
            o.box((x - 2.6, 1.2, Z + r_ - 0.6), (x + 2.6, 1.6, Z + r_ + 0.6), WOOD, "wood")
            fbox("StageBench", (x - 2.6, 0, Z + r_ - 0.6), (x + 2.6, 1.6, Z + r_ + 0.6))
            for sx in (-2, 2):
                o.box((x + sx - 0.2, 0, Z + r_ - 0.4), (x + sx + 0.2, 1.2, Z + r_ + 0.4), WOOD_DK, "flat")
    fbox("Stage", (X - 8, 0, Z - 5), (X + 8, 3.3, Z + 3))
    fbox("StageBack", (X - 8.5, 3.3, Z + 1.8), (X + 8.5, 19, Z + 3.0))
    for sx in (-1, 1):
        fbox("StagePillar", (X + sx * 7.5 - 0.6, 3.3, Z - 5), (X + sx * 7.5 + 0.6, 15, Z - 3.8))
    fbox("StageRoof", (X - 8.5, 13.5, Z - 5.5), (X + 8.5, 16, Z + 3.5))
    fbox("PuppetBooth", (X - 2, 3.3, Z + 1), (X + 2, 7, Z + 2))
    fslab("StageRamp", (X, 0, Z - 11), (X, 3.3, Z - 5), 6)
    FILL_MARKERS.append(("F15", "Relic", X + 4, Z - 1.5, 8, 2))
    flight((X, 11, Z - 3), (200, 225, 255), 20, 1.2)


def build_fill():
    build_stage()
    build_lamps()
    build_swings()
    build_bumper_cars()
    build_ghost_train()
    build_food_court()
    build_coaster()
    build_camp()
    build_fortune()
    build_outskirts()



# ---------------------------------------------------------------- Studio data: invisible collision, lights, spawn, anchors
# Colliders (Roblox local studs, map origin = 0,0,0; the place script adds the map offset). Kinds:
#   ["box", name, center, size, yawDeg]          ["cyl", name, base center, height, diameter] (upright)
#   ["slab", name, lowMid, highMid, width]      smooth tilted 1-stud slab whose TOP runs from lowMid to highMid (ramps over voxel steps)
COLLIDERS = []
LIGHTS = []  # [pos, rgb, range, brightness]


def cbox(name, lo, hi, yaw=0):
    c = [(lo[a] + hi[a]) / 2 for a in range(3)]
    sz = [abs(hi[a] - lo[a]) for a in range(3)]
    COLLIDERS.append(["box", name, [round(v, 3) for v in c], [round(v, 3) for v in sz], yaw])


def cobox(name, c, size, yaw):
    COLLIDERS.append(["box", name, [round(v, 3) for v in c], [round(v, 3) for v in size], round(yaw, 3)])


def ccyl(name, x, y0, z, h, d):
    COLLIDERS.append(["cyl", name, [x, y0, z], h, d])


def cslab(name, lo, hi, w):
    COLLIDERS.append(["slab", name, [round(v, 3) for v in lo], [round(v, 3) for v in hi], w])


def cring(name, cx, cz, rin, rout, y0, y1, n, skip=None):
    """A ring as n wall boxes (skip(angleDeg) -> True leaves a gap)."""
    r = (rin + rout) / 2
    seg = 2 * math.pi * r / n * 1.08
    for k in range(n):
        a = 360 * (k + 0.5) / n
        if skip and skip(a):
            continue
        ra = math.radians(a)
        cobox(name, (cx + r * math.cos(ra), (y0 + y1) / 2, cz + r * math.sin(ra)), (seg, y1 - y0, rout - rin), -(a + 90))


def light(pos, rgb, rng, bright):
    LIGHTS.append([[round(v, 2) for v in pos], list(rgb), rng, bright])


def build_colliders():
    cbox("Ground", (-150, -4, -150), (150, 0, 150))
    for x0, x1, z0, z1 in ((-150, 150, -152, -149), (-150, 150, 149, 152), (-152, -149, -150, 150), (149, 152, -150, 150)):
        cbox("Boundary", (x0, 0, z0), (x1, 60, z1))  # invisible wall at the fence line: nobody leaves the map
    # station
    cbox("Platform", (-40, 0, 112), (40, 1.5, 123.5))
    cslab("PlatformRamp", (0, 0, 104), (0, 1.5, 112), 12)
    cslab("PlatformRamp", (48, 0, 117.75), (40, 1.5, 117.75), 11.5)
    cslab("PlatformRamp", (-48, 0, 117.75), (-40, 1.5, 117.75), 11.5)
    for x in (-36, -18, 0, 18, 36):
        for z in (113, 122.5):
            cbox("CanopyPost", (x - 0.5, 1.5, z - 0.5), (x + 0.5, 14, z + 0.5))
    cbox("CanopyRoof", (-41, 14, 110.5), (41, 17, 125))
    for x in (-27, -9, 9, 27):
        cbox("Bench", (x - 3, 1.5, 113.5), (x + 3, 4.2, 115.5))
    cbox("StationHouse", (-36.5, 0, 101.5), (-13.5, 13.5, 111.5))
    cbox("ClockTower", (-27.5, 10, 108), (-22.5, 22, 111.5))
    for x in (-82, 80):
        cbox("Bumper", (x, 0, 124.5), (x + 2, 3, 131.5))
    # train (the bank): engine solid, cars = floor + low walls with the boarding gap on the platform side
    cbox("TrainLoco", (2, 0, 124.5), (18, 9.6, 131.5))
    cbox("TrainCowcatcher", (18, 0, 125), (20, 2.8, 131))
    for x0 in (-14.5, -30.5):
        x1 = x0 + 14
        mid = (x0 + x1) / 2
        cbox("TrainCarFloor", (x0, 0, 124.5), (x1, 2.0, 131.5))
        cbox("TrainCarWall", (x0, 2, 131), (x1, 4.6, 131.5))
        cbox("TrainCarWall", (x0, 2, 124.5), (x0 + 0.5, 4.6, 131.5))
        cbox("TrainCarWall", (x1 - 0.5, 2, 124.5), (x1, 4.6, 131.5))
        cbox("TrainCarWall", (x0, 2, 124.5), (mid - 3, 4.6, 125))
        cbox("TrainCarWall", (mid + 3, 2, 124.5), (x1, 4.6, 125))
        for bx in (x0 + 2, x0 + 9):
            cbox("TrainBench", (bx, 2, 125.5), (bx + 1.2, 3.0, 130.5))
        cbox("TrainCarRoof", (x0 - 0.3, 9, 124.2), (x1 + 0.3, 9.5, 131.8))
    # gate + ticket booth
    for sx in (-1, 1):
        x0 = sx * 20 - 2.5
        cbox("GatePillar", (x0 - 0.5, 0, 85), (x0 + 5.5, 24, 91))
    cbox("GateBeam", (-20, 20, 87), (20, 33, 89))
    for x in (-12, -6, 6, 12):
        cbox("Turnstile", (x - 0.5, 0, 87), (x + 0.5, 3, 89))
    cbox("TicketBooth", (-35.5, 0, 92.5), (-28.5, 11, 99.5))
    # fences (the visible ones; the Boundary walls stop jumping over the outer fence)
    for x0, x1 in ((-148, -96), (-84, -23), (23, 84), (96, 148)):
        cbox("FenceFront", (x0, 0, 87.5), (x1, 7.5, 88.5))
    # midway booths are added by build_booth (BOOTH_COLLIDERS); the high striker and the light poles
    cbox("StrikerBase", (19, 0, 21), (25, 1, 27))
    cbox("StrikerPole", (21.25, 1, 23.25), (22.75, 24, 24.75))
    for side in (-1, 1):
        for z in (20, 36, 52, 68, 84):
            cbox("LightPole", (side * 13 - 0.75, 0, z - 0.75), (side * 13 + 0.75, 14, z + 0.75))
    for a in (45, 135, 225, 315):
        x, z = 30 * math.cos(math.radians(a)), 30 * math.sin(math.radians(a))
        cbox("PlazaPole", (x - 0.75, 0, z - 0.75), (x + 0.75, 16, z + 0.75))
    # carousel (static for now; phase 2 turns Carousel_Rotor + Carousel_Horses and these with them)
    ccyl("CarouselBase", 0, 0, 0, 0.5, 33)
    ccyl("CarouselDeck", 0, 0.5, 0, 0.5, 29)
    ccyl("CarouselColumn", 0, 1.0, 0, 12, 5.2)
    for ring_r, count, phase in ((11, 12, 0.0), (7, 8, 0.4)):
        for s_ in range(count):
            a = 2 * math.pi * s_ / count + phase
            ccyl("CarouselPole", ring_r * math.cos(a), 1.0, ring_r * math.sin(a), 12, 0.9)
    ccyl("CarouselRoof", 0, 11.5, 0, 2.0, 30)
    cbox("CarouselLever", (15, 0, -1), (19, 1.5, 1))
    # Ferris wheel: legs, axle, boarding deck + ramp + side rails, operator booth (gondolas are moving platforms: phase 2)
    for zs in (WZ - 7.5, WZ + 7.5):
        zt = WZ - 6.5 if zs < WZ else WZ + 6.5
        for sx in (-1, 1):
            lo, hi = (WX + sx * 17, 0, zs), (WX, WY, zt)
            L = math.dist(lo, hi)
            COLLIDERS.append(["beam", "WheelLeg", [round(v, 3) for v in lo], [round(v, 3) for v in hi], 1.8])
        for y in (12, 24):
            wx = 17 * (1 - y / WY)
            zz = zs + (zt - zs) * y / WY
            cbox("WheelBrace", (WX - wx, y - 0.6, zz - 0.6), (WX + wx, y + 0.6, zz + 0.6))
        cbox("WheelFoot", (WX - 19, 0, zs - 1.5), (WX - 15, 1, zs + 1.5))
        cbox("WheelFoot", (WX + 15, 0, zs - 1.5), (WX + 19, 1, zs + 1.5))
    cbox("WheelDeck", (WX + 4, 0, WZ - 6), (WX + 12, 1.0, WZ + 6))
    cslab("WheelDeckRamp", (WX + 18, 0, WZ), (WX + 12, 1.0, WZ), 8)
    cbox("WheelDeckRail", (WX + 4, 1, WZ - 6), (WX + 12, 3.5, WZ - 5.5))
    cbox("WheelDeckRail", (WX + 4, 1, WZ + 5.5), (WX + 12, 3.5, WZ + 6))
    cbox("WheelBooth", (WX + 7.5, 0, WZ + 7.5), (WX + 13.5, 9.6, WZ + 12.5))
    # big top: canvas wall with two 16-wide doors, center pole, ring curb, bleachers, ring catwalk (14), two ramps, upper catwalks (28)
    door = lambda a: a < 15 or a > 345 or 165 < a < 195
    cring("TentWall", TX, TZ, 32.6, 34, 0, WALL_H, 48, skip=door)
    for sx in (-1, 1):  # wall above each door
        cbox("TentDoorTop", (TX + sx * 33.3 - 1.2, 13, TZ - 9), (TX + sx * 33.3 + 1.2, WALL_H, TZ + 9))
        for zz in (TZ - 8.5, TZ + 8.5):
            cbox("AwningPost", (TX + sx * 40 - 0.6, 0, zz - 0.6), (TX + sx * 40 + 0.6, 15, zz + 0.6))
    ccyl("TentPole", TX, 0, TZ, APEX + 4, 2)
    cring("RingCurb", TX, TZ, 9.5, 10.5, 0, 1.5, 24)
    for k in range(5):
        cring("Bleacher", TX, TZ, 14 + 2 * k, 16 + 2 * k, 0, 1.5 + k, 40, skip=lambda a: not (35 <= a <= 145))
    for k in range(3):
        cring("Bleacher", TX, TZ, 14 + 2 * k, 16 + 2 * k, 0, 1.5 + k, 40, skip=lambda a: not (215 <= a <= 325))
    CW, UP = 14.0, 28.0
    cring("RingCatwalk", TX, TZ, 27, 32, CW - 1, CW, 40)
    gapA = math.degrees(math.atan2(-23.5, 14)) % 360  # where the lower ramp arrives
    gapB = math.degrees(math.atan2(15.5, -25)) % 360  # where the upper ramp leaves
    cring("CatwalkRail", TX, TZ, 26.8, 27.4, CW, CW + 1.5, 60, skip=lambda a: abs(a - gapA) < 9 or abs(a - gapB) < 9)
    for a in range(15, 360, 30):
        ra = math.radians(a)
        x, z = TX + 29.5 * math.cos(ra), TZ + 29.5 * math.sin(ra)
        if abs(z - TZ) < 11 or (TX - 23 <= x <= TX + 16 and TZ - 27 <= z <= TZ - 20):
            continue
        cbox("CatwalkPost", (x - 0.5, 0, z - 0.5), (x + 0.5, CW - 1, z + 0.5))
    cslab("TentRampLow", (TX - 22, 0.5, TZ - 23.5), (TX + 15, CW, TZ - 23.5), 5)
    cslab("TentRampHigh", (TX - 27, CW, TZ + 15.5), (TX + 9.5, UP, TZ + 15.5), 5)
    cbox("UpperCatwalk", (TX + 9.5, UP - 1, TZ - 18), (TX + 14.5, UP, TZ + 18))
    cbox("UpperCatwalk", (TX - 20, UP - 1, TZ - 2.5), (TX + 20, UP, TZ + 2.5))
    for x0, x1, z0, z1 in ((TX + 14.1, TX + 14.5, TZ - 18, TZ - 3), (TX + 14.1, TX + 14.5, TZ + 3, TZ + 18),
                           (TX + 9.5, TX + 9.9, TZ - 18, TZ - 3), (TX + 9.5, TX + 9.9, TZ + 3, TZ + 12.5),
                           (TX - 20, TX + 8, TZ - 2.5, TZ - 2.1), (TX + 16, TX + 20, TZ - 2.5, TZ - 2.1),
                           (TX - 20, TX + 8, TZ + 2.1, TZ + 2.5), (TX + 16, TX + 20, TZ + 2.1, TZ + 2.5)):
        cbox("UpperRail", (x0, UP, z0), (x1, UP + 1.5, z1))
    for dx, dz in ((-4, 3), (4, 3), (0, -5)):
        ccyl("Drum", TX + dx, 0, TZ + dz, 2.5, 2.8)
    cbox("Cannon", (TX + 0.4, 0, TZ - 1.2), (TX + 3.6, 3.8, TZ + 6))
    cbox("CageWagon", (TX + 13.5, 0, TZ - 16.5), (TX + 20.5, 6.6, TZ - 11.5))
    # funhouse: shell with the mouth door (12 x 12) and back exit (8 x 12), roof, turrets, face, mirror maze walls
    X0, X1, Z0, Z1, H = -25, 25, -112, -78, 18
    cbox("FunFront", (X0, 0, Z1 - 1), (-6, H, Z1))
    cbox("FunFront", (6, 0, Z1 - 1), (X1, H, Z1))
    cbox("FunFront", (-6, 12, Z1 - 1), (6, H, Z1))
    cbox("FunFace", (-10, 3, Z1), (-6, 23, Z1 + 1.6))
    cbox("FunFace", (6, 3, Z1), (10, 23, Z1 + 1.6))
    cbox("FunFace", (-6, 12, Z1), (6, 23, Z1 + 1.6))
    cbox("FunBack", (X0, 0, Z0), (-4, H, Z0 + 1))
    cbox("FunBack", (4, 0, Z0), (X1, H, Z0 + 1))
    cbox("FunBack", (-4, 12, Z0), (4, H, Z0 + 1))
    cbox("FunSide", (X0, 0, Z0), (X0 + 1, H, Z1))
    cbox("FunSide", (X1 - 1, 0, Z0), (X1, H, Z1))
    cbox("FunRoof", (X0, H - 1, Z0), (X1, H + 1.5, Z1))
    for sx in (-1, 1):
        ccyl("FunTurret", sx * 25, 0, Z1, 24, 7)
    mx0, mz1, S_ = -24, -79, 8
    for c, r in FUN_MAZE["v"]:
        x = mx0 + S_ * (c + 1)
        cbox("Mirror", (x - 0.5, 0, mz1 - S_ * (r + 1) - 0.5), (x + 0.5, H - 1, mz1 - S_ * r + 0.5))
    for c, r in FUN_MAZE["h"]:
        z = mz1 - S_ * (r + 1)
        cbox("Mirror", (mx0 + S_ * c - 0.5, 0, z - 0.5), (mx0 + S_ * (c + 1) + 0.5, H - 1, z + 0.5))
    # props
    for n_, (x, z) in enumerate(TREES):
        cbox("TreeTrunk", (x - 1, 0, z - 1), (x + 1, 10, z + 1))
    for lo, hi in PROP_BOXES:
        cbox("Prop", lo, hi)
    for c, size, yaw in PROP_OBOXES:
        cobox("Prop", c, size, yaw)
    COLLIDERS.extend(BOOTH_COLLIDERS)

    # lights (PointLights in invisible parts): warm lamps, the gate, carousel, wheel, tent, clown, maze, booths, station
    for side in (-1, 1):
        for z in (20, 36, 52, 68, 84):
            light((side * 13, 13.5, z), (255, 200, 120), 28, 1.4)
    for a in (45, 135, 225, 315):
        light((30 * math.cos(math.radians(a)), 15.5, 30 * math.sin(math.radians(a))), (255, 200, 120), 30, 1.4)
    light((0, 9, 0), (255, 190, 120), 26, 1.6)
    light((0, 26, 95), (255, 90, 90), 34, 2.0)
    light((0, 40, 92), (200, 225, 255), 30, 1.5)
    for x in (-18, 18):
        light((x, 9, 118), (255, 200, 120), 22, 1.4)
    light((20, 7.5, 128), (255, 210, 140), 20, 1.4)
    light((WX, WY, WZ + 10), (90, 255, 210), 50, 1.4)
    light((WX + 10, 6, WZ), (255, 200, 120), 22, 1.4)
    for dx, dz in ((0, 0), (-18, 0), (18, 0), (0, 18), (0, -18)):
        light((TX + dx, 20, TZ + dz), (255, 190, 120), 32, 1.5)
    light((0, 15, -70), (160, 255, 100), 26, 1.8)
    for x in (-12, 12):
        for z in (-85, -103):
            light((x, 15, z), (180, 120, 255), 18, 1.2)
    for x in (-20, 20):
        for z in (24, 44, 66):
            light((x, 8, z), (255, 200, 120), 14, 1.0)


TREES = []
PROP_BOXES = []
PROP_OBOXES = []
BOOTH_COLLIDERS = []

# ---------------------------------------------------------------- build + export
def main():
    build_ground()
    build_station()
    build_train()
    build_gate()
    build_fence()
    build_midway()
    build_lights()
    build_carousel()
    build_ferris()
    build_bigtop()
    build_funhouse()
    build_props()
    build_fill()
    build_colliders()
    COLLIDERS.extend(FILL_COLLIDERS)
    LIGHTS.extend(FILL_LIGHTS)
    for nm, (x, z) in (("Anchor_A", (-145, -145)), ("Anchor_B", (145, 145))):
        a = new(nm, "Anchors", 1.0)
        a.box((x, 0, z), (x + 1, 1, z + 1), (255, 0, 255), "flat")

    meshes = []  # (name, obj, part, quads)
    for n, o in enumerate(OBJS):
        grid = voxelize(o, n + 101)
        plain = {k for k, (pp, _) in grid.items() if not pp}
        by_part = {}
        for key, (part, col) in grid.items():
            by_part.setdefault(part, {})[key] = col
        for part in sorted(by_part):
            cells = by_part[part]
            # glow cells only hide faces against other glow cells of the same color; plain cells against plain cells,
            # so neither side gets holes where they touch
            quads = emit(cells, set(cells) if part else plain, o.v, o.skip_down)
            base = o.name + ("_" + part if part else "")
            if len(quads) * 2 <= TRI_CAP:
                meshes.append((base, o, part, quads))
                continue
            ks = sorted({k[0] for k in cells})
            nch = 2
            while True:
                bounds = [ks[int(len(ks) * c / nch)] for c in range(nch)] + [ks[-1] + 1]
                chunks = []
                for c in range(nch):
                    sub = {k: col for k, col in cells.items() if bounds[c] <= k[0] < bounds[c + 1]}
                    chunks.append(emit(sub, set(cells) if part else plain, o.v, o.skip_down))
                if all(len(q) * 2 <= TRI_CAP for q in chunks):
                    break
                nch += 1
            for c, q in enumerate(chunks):
                meshes.append((f"{base}_{c + 1}", o, part, q))
        print("BUILT", o.name, len(grid), "cells")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = sorted({col for _, _, part, qs in meshes if not part for _, col in qs})
    index = {col: i for i, col in enumerate(colors)}
    cols, block = 16, 16
    rows = (len(colors) + cols - 1) // cols
    img = bpy.data.images.new("CarnivalPalette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                o = (yy * cols * block + xx) * 4
                px[o:o + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("CarnivalPalette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    glow_mats = {}

    def glow_mat(part):
        if part not in glow_mats:
            rgb = tuple(int(part[5:][i:i + 2], 16) / 255 for i in (0, 2, 4))
            gm = bpy.data.materials.new(part)
            gm.use_nodes = True
            b = gm.node_tree.nodes.get("Principled BSDF")
            b.inputs["Base Color"].default_value = (*rgb, 1)
            b.inputs["Emission Color"].default_value = (*rgb, 1)
            b.inputs["Emission Strength"].default_value = 2.0
            glow_mats[part] = gm
        return glow_mats[part]

    colls = {}
    info = {}
    for name, o, part, quads in meshes:
        pts = [v for quad, _ in quads for v in quad]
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
            for v in quad:
                verts.append((v[0] - center[0], -(v[2] - center[2]), v[1] - center[1]))
            faces.append((b, b + 1, b + 2, b + 3))
            uvs.append(u)
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        me.validate()
        uvl = me.uv_layers.new(name="UVMap")
        for f, u in zip(me.polygons, uvs):
            for li in f.loop_indices:
                uvl.data[li].uv = u
        me.materials.append(glow_mat(part) if part else mat)
        me.update()
        ob = bpy.data.objects.new(name, me)
        ob.location = (center[0], -center[2], center[1])
        if o.section not in colls:
            c = bpy.data.collections.new(o.section)
            bpy.context.scene.collection.children.link(c)
            colls[o.section] = c
        colls[o.section].objects.link(ob)
        ent = {"section": o.section, "object": o.name, "center": [round(x, 4) for x in center],
               "size": [round(hi[a] - lo[a], 4) for a in range(3)], "tris": len(faces) * 2}
        if part:
            ent["glow"] = part[5:]
        ent.update(o.meta)
        info[name] = ent

    outb = os.path.join(ART, "blender", "carnival")
    outg = os.path.join(ART, "glb", "carnival")
    os.makedirs(outb, exist_ok=True)
    os.makedirs(outg, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(outb, "carnival.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(outg, "carnival.glb"), export_format="GLB", export_yup=True)
    for sec, c in colls.items():
        for ob in bpy.data.objects:
            ob.select_set(ob.name in c.objects)
        bpy.ops.export_scene.gltf(filepath=os.path.join(outg, sec.lower() + ".glb"), export_format="GLB", export_yup=True,
                                  use_selection=True)
    # fill pass only (art/glb/carnival/carnival_fill.glb + carnival_fill.json): the new areas + the two anchors, so Studio can import
    # just these on top of the map that is already placed (tools/blender/make_carnival_fill_studio.py)
    keep = set(FILL_SECTIONS) | {"Anchors"}
    for ob in bpy.data.objects:
        ob.select_set(info.get(ob.name, {}).get("section") in keep)
    bpy.ops.export_scene.gltf(filepath=os.path.join(outg, "carnival_fill.glb"), export_format="GLB", export_yup=True, use_selection=True)
    with open(os.path.join(outg, "carnival_fill.json"), "w") as fh:
        json.dump({"meshes": {k: v for k, v in info.items() if v["section"] in keep}, "colliders": FILL_COLLIDERS, "lights": FILL_LIGHTS,
                   "markers": [list(m) for m in FILL_MARKERS], "sections": list(FILL_SECTIONS)}, fh, indent=1)
    with open(os.path.join(outg, "carnival.json"), "w") as fh:
        json.dump({"meshes": info, "funhouse_maze": FUN_MAZE, "colliders": COLLIDERS, "lights": LIGHTS,
                   "spawn": [0, 1.5, 117], "origin_hint": "map local origin; place script adds the Map2 offset",
                   "notes": "Roblox studs. Place MeshPart at CFrame.new(center) * CFrame.Angles(0, math.pi, 0). "
                            "rotate = spins about axis through pivot; hang = gondola pivot (keep upright)."}, fh, indent=1)
    tot = 0
    for k, x in info.items():
        tot += x["tris"]
        print("MAKE", k, x["center"], x["size"], x["tris"])
    print("MAKE total tris", tot, "meshes", len(info), "colors", len(colors))


if __name__ == "__main__":
    main()
