"""Voxel art for the Paranormal Pets LOBBY: a large spooky pet cemetery at night, laid over the gameplay layer that builder 75_lobby makes.
Same look and pipeline as make_lighthouse.py (chunky voxel cells, 3 tones per colour + speckle, one palette texture, GLB for the 3D importer).

Run:  blender --background --factory-startup --python tools/blender/make_lobby.py -- "<Paranormal Pets folder>"
Out:  art/blender/lobby.blend   (one Blender collection per area: Entrance, Plaza, Crypts, BookMonument, PortalGate, Plots, Scenery, _Anchors)
      art/glb/lobby.glb         (every object; import with Studio's 3D Importer as "LobbyArt")
      art/glb/lobby.json        (per mesh: centre, size, tris, collection, glow colour; plus colliders, lights and extra signs)
      art/blender/lobby_place_in_studio.lua  (command bar: places the imported meshes, builds ServerStorage.LobbyArtStore + LobbyArt module)

Coordinates: Roblox studs RELATIVE to the lobby centre (x 1500, z 0); y is absolute. Blender = (x, -z, y).
Every object keeps its own origin at its centre. The two _Anchors cubes (x 0 and x 40, y -30) tell the place script how the importer
moved the model, so you can edit or move objects in Blender, re-export the GLB, and re-run the place script.
Gameplay parts (LobbySpawn, PortalTrigger, Plots/Plot_N/Pedestal_N/NameSign, the crypts, ...) are NOT here: they stay in Studio
(invisible stand-ins with their collision). Glow objects (name contains "_Glow") become Neon in Studio.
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
LX, LZ = 1500, 0
RNG = random.Random(1313)


def hsh(*a):
    h = 2166136261
    for x in a:
        h = ((h ^ (int(x) & 0xffffffff)) * 16777619) & 0xffffffff
    h ^= h >> 13
    h = (h * 0x5bd1e995) & 0xffffffff
    return (h ^ (h >> 15)) / 0xffffffff


def vnoise(x, z, scale, seed=0):
    gx, gz = x / scale, z / scale
    ix, iz = math.floor(gx), math.floor(gz)
    fx, fz = gx - ix, gz - iz
    fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    a, b = hsh(seed, ix, iz), hsh(seed, ix + 1, iz)
    c, d = hsh(seed, ix, iz + 1), hsh(seed, ix + 1, iz + 1)
    return (a * (1 - fx) + b * fx) * (1 - fz) + (c * (1 - fx) + d * fx) * fz


def tones(rgb):
    return [tuple(min(255, int(c * 1.12 + 18)) for c in rgb), tuple(rgb), tuple(int(c * 0.72) for c in rgb)]


def darker(rgb, f=0.6):
    return tuple(int(c * f) for c in rgb)


# ---------------------------------------------------------------- palette
STONE = (104, 104, 116)
STONE_D = (70, 70, 82)
STONE_L = (138, 138, 148)
MOSS = (66, 92, 60)
IRON = (34, 34, 40)
BARK = (62, 52, 50)
GRASS = (46, 70, 50)
GRASS_DEAD = (72, 74, 52)
DIRT = (70, 54, 46)
COBBLE = (84, 84, 96)
MARBLE = (190, 215, 225)
WOOD = (96, 70, 52)
PUMPKIN = (214, 110, 34)
STEM = (74, 98, 48)
WAX = (226, 220, 200)
BONE = (225, 218, 196)
SLATE = (52, 50, 66)
SAND = (88, 82, 74)
PLUM = (70, 40, 78)
# glows (Neon in Studio)
TEAL = (60, 255, 208)
TEAL_L = (170, 255, 235)
GREEN = (150, 255, 200)
PURPLE = (190, 150, 255)
WARM = (255, 214, 120)
FLAME = (255, 170, 70)


# ---------------------------------------------------------------- voxels
class Vox:
    """Cells on a grid aligned to the lobby origin; cell (i,j,k) spans [i*c, (i+1)*c) per axis."""

    def __init__(self, c):
        self.c = c
        self.cells = {}

    def rng(self, a0, a1, axis):
        c = self.c[axis]
        return range(int(math.floor(a0 / c + 0.5)), int(math.floor(a1 / c + 0.5)))

    def centre(self, i, j, k):
        return ((i + 0.5) * self.c[0], (j + 0.5) * self.c[1], (k + 0.5) * self.c[2])

    def key(self, x, y, z):
        return (int(math.floor(x / self.c[0])), int(math.floor(y / self.c[1])), int(math.floor(z / self.c[2])))

    def box(self, x0, y0, z0, x1, y1, z1, col):
        x0, x1 = min(x0, x1), max(x0, x1)
        z0, z1 = min(z0, z1), max(z0, z1)
        for i in self.rng(x0, x1, 0):
            for j in self.rng(y0, y1, 1):
                for k in self.rng(z0, z1, 2):
                    self.set(i, j, k, col)

    def clear(self, x0, y0, z0, x1, y1, z1):
        x0, x1 = min(x0, x1), max(x0, x1)
        z0, z1 = min(z0, z1), max(z0, z1)
        for i in self.rng(x0, x1, 0):
            for j in self.rng(y0, y1, 1):
                for k in self.rng(z0, z1, 2):
                    self.cells.pop((i, j, k), None)

    def set(self, i, j, k, col):
        if callable(col):
            x, y, z = self.centre(i, j, k)
            col = col(x, y, z)
            if col is None:
                return
        self.cells[(i, j, k)] = col

    def put(self, x, y, z, col):
        self.set(*self.key(x, y, z), col)

    def blob(self, x, y, z, r, col):
        r = max(r, min(self.c) * 0.5)
        for i in self.rng(x - r, x + r + 1e-6, 0):
            for j in self.rng(y - r, y + r + 1e-6, 1):
                for k in self.rng(z - r, z + r + 1e-6, 2):
                    cx, cy, cz = self.centre(i, j, k)
                    if (cx - x) ** 2 + (cy - y) ** 2 + (cz - z) ** 2 <= r * r + 1e-6:
                        self.set(i, j, k, col)
        self.put(x, y, z, col)

    def cyl(self, x, z, y0, y1, r, col, r1=None):
        """Upright cylinder (or cone when r1 is given)."""
        for j in self.rng(y0, y1, 1):
            cy = (j + 0.5) * self.c[1]
            rr = r if r1 is None else r + (r1 - r) * (cy - y0) / max(1e-6, y1 - y0)
            for i in self.rng(x - rr, x + rr + 1e-6, 0):
                for k in self.rng(z - rr, z + rr + 1e-6, 2):
                    cx, _, cz = self.centre(i, j, k)
                    if (cx - x) ** 2 + (cz - z) ** 2 <= rr * rr + 1e-6:
                        self.set(i, j, k, col)

    def line(self, p0, p1, r0, r1, col):
        d = math.dist(p0, p1)
        n = max(1, int(d / (min(self.c) * 0.5)))
        for s in range(n + 1):
            t = s / n
            p = [p0[a] + (p1[a] - p0[a]) * t for a in range(3)]
            self.blob(p[0], p[1], p[2], r0 + (r1 - r0) * t, col)


DIRS = [((1, 0, 0), 0, 1), ((-1, 0, 0), 0, -1), ((0, 1, 0), 1, 1), ((0, -1, 0), 1, -1), ((0, 0, 1), 2, 1), ((0, 0, -1), 2, -1)]


def emit(vox, out, skip_down=False):
    """Exposed faces of the cells, merged per plane and colour into rectangles (greedy meshing)."""
    cells, c = vox.cells, vox.c
    for d, axis, sign in DIRS:
        if skip_down and axis == 1 and sign < 0:
            continue
        t1, t2 = (axis + 1) % 3, (axis + 2) % 3
        planes = {}
        for key, col in cells.items():
            if (key[0] + d[0], key[1] + d[1], key[2] + d[2]) not in cells:
                planes.setdefault((key[axis], col), set()).add((key[t1], key[t2]))
        for (ai, col), pts in planes.items():
            for a0, b0 in sorted(pts):
                if (a0, b0) not in pts:
                    continue
                a1 = a0
                while (a1 + 1, b0) in pts:
                    a1 += 1
                b1 = b0
                while all((a, b1 + 1) in pts for a in range(a0, a1 + 1)):
                    b1 += 1
                for a in range(a0, a1 + 1):
                    for b in range(b0, b1 + 1):
                        pts.discard((a, b))
                lo = [0.0, 0.0, 0.0]
                hi = [0.0, 0.0, 0.0]
                lo[axis] = hi[axis] = (ai + (1 if sign > 0 else 0)) * c[axis]
                lo[t1], hi[t1] = a0 * c[t1], (a1 + 1) * c[t1]
                lo[t2], hi[t2] = b0 * c[t2], (b1 + 1) * c[t2]
                quad = []
                for du, dw in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    q = [0.0, 0.0, 0.0]
                    q[axis] = lo[axis]
                    q[t1] = (lo[t1], hi[t1])[du]
                    q[t2] = (lo[t2], hi[t2])[dw]
                    quad.append(tuple(q))
                if sign < 0:
                    quad.reverse()
                out.append((quad, col))


class Mesh:
    def __init__(self, name, coll, glow=None, skip_down=False):
        self.name, self.coll, self.glow, self.skip_down = name, coll, glow, skip_down
        self.vox = {}

    def v(self, c):
        if isinstance(c, (int, float)):
            c = (c, c, c)
        if c not in self.vox:
            self.vox[c] = Vox(c)
        return self.vox[c]


MESHES = {}
COLLIDERS = []  # (name, centre, size) relative studs
LIGHTS = []  # (centre, rgb, range, brightness)
SIGNS = []  # extra SurfaceGui signs: (name, centre, size, face, text, rgb)


def mesh(name, coll, glow=None, skip_down=False):
    if name not in MESHES:
        MESHES[name] = Mesh(name, coll, glow, skip_down)
    return MESHES[name]


def collider(name, x0, y0, z0, x1, y1, z1):
    COLLIDERS.append((name, [(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2], [abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)]))


def speck(base, seed, rate=0.08):
    T = tones(base)

    def f(x, y, z):
        r = hsh(seed, x * 8, y * 8, z * 8)
        return T[2] if r < rate * 0.5 else (T[0] if r < rate else T[1])
    return f


def blocks(base, seed, bw=2.0, bh=1.0, moss_below=0.0):
    """Big stone blocks in running bond, 3 tones per block, a few dark speckles and moss creeping up from the ground."""
    T = tones(base)

    def f(x, y, z):
        row = math.floor(y / bh)
        along = x + z + (row % 2) * bw / 2
        b = math.floor(along / bw)
        t = hsh(seed, b, row)
        col = T[0] if t < 0.25 else (T[1] if t < 0.8 else T[2])
        r = hsh(seed, b, row, 7)
        if moss_below and y < moss_below and vnoise(x + z, y, 1.3, seed) > 0.45 + y / moss_below * 0.4:
            col = MOSS if r > 0.3 else darker(MOSS, 0.8)
        return col
    return f


def free(x, z, m=0.0):
    """True where scenery (graves, trees) may go: not on paths, plaza, shops, plots, portal area, entrance, or off the island."""
    r = math.hypot(x, z)
    if r > 112 - m:
        return False
    if r < 36 + m:
        return False
    if abs(x) < 10 + m and -104 < z < 100:
        return False
    if 22 - m < abs(x) < 61 + m and -14 - m < z < 22 + m:
        return False  # crypts
    if -38 - m < x < -13 + m and 28 - m < z < 52 + m:
        return False  # book
    if abs(x) < 40 + m and z > 64 - m:
        return False  # portal + pads
    if 66 - m < abs(x) < 110 and -48 - m < z < 93 + m:
        return False  # plots + ring path
    if 20 - m < abs(x) < 78 + m and -27 - m < z < -16 + m:
        return False  # side path to the plots
    if abs(x) < 18 + m and z < -76:
        return False  # spawn court
    if z < -96 + m:
        return False  # entrance fence line
    return True


# ---------------------------------------------------------------- ground (Scenery)
def cobble_at(x, z):
    if math.hypot(x, z) < 31:
        return True
    if abs(x) < 6 and -96 < z < 93:
        return True
    if abs(x) < 12 and -98 < z < -76:
        return True  # spawn court
    if abs(x) < 32 and 68 < z < 94:
        return True  # party-pad court in front of the portal
    if 20 < abs(x) < 76 and -25 < z < -19:
        return True  # side paths to the plots
    if 70 < abs(x) < 76 and -45 < z < 90:
        return True  # ring path along the plots
    if -20 < x < -5 and 37 < z < 43:
        return True  # spur to the book
    return False


def build_ground():
    g = mesh("Ground", "Scenery", skip_down=True)
    gv = g.v((2, 1, 2))
    for i in range(-61, 61):
        for k in range(-61, 61):
            x0, z0 = i * 2, k * 2
            cx, cz = x0 + 1, z0 + 1
            if math.hypot(cx, cz) > 120:
                continue
            if all(cobble_at(x0 + dx, z0 + dz) for dx in (0.05, 1.95) for dz in (0.05, 1.95)):
                continue
            n = vnoise(cx, cz, 16, 3)
            r = hsh(9, i, k)
            T = tones(GRASS)
            if vnoise(cx, cz, 9, 4) > 0.72:
                col = tones(GRASS_DEAD)[1 if r > 0.3 else 2]
            elif n < 0.35:
                col = T[2]
            elif n > 0.7:
                col = T[0]
            else:
                col = T[1]
            if r < 0.025:
                col = DIRT
            gv.cells[(i, -1, k)] = col
    s = mesh("Shore", "Scenery", skip_down=True)
    sv = s.v((2, 0.5, 2))
    for i in range(-68, 68):
        for k in range(-68, 68):
            cx, cz = i * 2 + 1, k * 2 + 1
            r = math.hypot(cx, cz)
            if 119 <= r <= 134:
                t = hsh(11, i, k)
                col = tones(SAND)[0 if t < 0.3 else (1 if t < 0.85 else 2)]
                if t > 0.97:
                    col = STONE_D
                for j in (-3, -2):
                    sv.cells[(i, j, k)] = col
    cb = mesh("Paths", "Scenery", skip_down=True)
    cv = cb.v((1, 0.25, 1))
    for i in range(-110, 110):
        for k in range(-100, 96):
            cx, cz = i + 0.5, k + 0.5
            if not cobble_at(cx, cz):
                continue
            bx, bz = math.floor((cx + (math.floor(cz / 1.0) % 2)) / 2), math.floor(cz / 1.0)
            t = hsh(21, bx, bz)
            T = tones(COBBLE)
            col = T[0] if t < 0.3 else (T[1] if t < 0.8 else T[2])
            if hsh(22, i, k) < 0.05:
                col = MOSS
            for j in (-2, -1, 0):
                cv.cells[(i, j, k)] = col


# ---------------------------------------------------------------- entrance
def iron_fence_x(m, x0, x1, z, h=7.0, posts=12.0, seed=0, collide=True):
    v = m.v(0.25)
    st = m.v(0.5)
    for i in v.rng(x0, x1, 0):
        x = (i + 0.5) * 0.25
        if i % 6 == 0:
            v.box(x - 0.125, 0, z, x + 0.125, h + 0.5, z + 0.25, IRON)
            v.box(x - 0.375, h - 0.25, z, x + 0.375, h, z + 0.25, IRON)
    for y in (1.0, h - 1.25):
        v.box(x0, y, z + 0.25, x1, y + 0.25, z + 0.5, IRON)
    p = x0
    while p <= x1 + 0.01:
        st.box(p - 0.75, 0, z - 0.5, p + 0.75, h + 1.0, z + 0.75, blocks(STONE_D, seed + int(p), 1.0, 1.0, 2.5))
        st.box(p - 1.0, h + 1.0, z - 0.75, p + 1.0, h + 1.5, z + 1.0, STONE)
        st.blob(p, h + 2.0, z + 0.125, 0.5, STONE_L)
        p += posts
    if collide:
        collider("Fence", x0, 0, z - 0.5, x1, h + 1.5, z + 0.75)


def iron_fence_z(m, z0, z1, x, h=7.0, posts=12.0, seed=0, collide=True):
    v = m.v(0.25)
    st = m.v(0.5)
    for k in v.rng(z0, z1, 2):
        z = (k + 0.5) * 0.25
        if k % 6 == 0:
            v.box(x, 0, z - 0.125, x + 0.25, h + 0.5, z + 0.125, IRON)
            v.box(x, h - 0.25, z - 0.375, x + 0.25, h, z + 0.375, IRON)
    for y in (1.0, h - 1.25):
        v.box(x + 0.25, y, z0, x + 0.5, y + 0.25, z1, IRON)
    p = z0
    while p <= z1 + 0.01:
        st.box(x - 0.5, 0, p - 0.75, x + 0.75, h + 1.0, p + 0.75, blocks(STONE_D, seed + int(p), 1.0, 1.0, 2.5))
        st.box(x - 0.75, h + 1.0, p - 1.0, x + 1.0, h + 1.5, p + 1.0, STONE)
        st.blob(x + 0.125, h + 2.0, p, 0.5, STONE_L)
        p += posts
    if collide:
        collider("Fence", x - 0.5, 0, z0, x + 0.75, h + 1.5, z1)


def lantern_cage(m, x, y0, z, half=1.2, h=2.6):
    """Iron cage around a builder neon lamp (the lamp itself stays visible): corner bars, rings, a pointed cap with a finial."""
    v = m.v(0.25)
    for sx in (-1, 1):
        for sz in (-1, 1):
            v.box(x + sx * half - 0.125, y0, z + sz * half - 0.125, x + sx * half + 0.125, y0 + h, z + sz * half + 0.125, IRON)
    for y in (y0, y0 + h - 0.25):
        for sx in (-1, 1):
            v.box(x + sx * half - 0.125, y, z - half, x + sx * half + 0.125, y + 0.25, z + half, IRON)
            v.box(x - half, y, z + sx * half - 0.125, x + half, y + 0.25, z + sx * half + 0.125, IRON)
    for t in range(4):
        w = half + 0.25 - t * 0.375
        v.box(x - w, y0 + h + t * 0.25, z - w, x + w, y0 + h + (t + 1) * 0.25, z + w, IRON)
    v.box(x - 0.125, y0 + h + 1.0, z - 0.125, x + 0.125, y0 + h + 1.75, z + 0.125, IRON)


def build_entrance():
    m = mesh("Entrance_Gate", "Entrance")
    s = m.v(0.5)
    v = m.v(0.25)
    for side in (-1, 1):
        x0, x1 = side * 7.5, side * 10.5
        s.box(x0 - side * 0.5, 0, -102, x1 + side * 0.5, 1.5, -98, blocks(STONE_D, 5, 1.5, 0.5))
        s.box(x0, 1.5, -101.5, x1, 12.5, -98.5, blocks(STONE, 6 + side, 1.5, 1.0, 4))
        s.box(x0 - side * 0.5, 12.5, -102, x1 + side * 0.5, 13.5, -98, STONE_L)
        lantern_cage(m, side * 9, 13.75, -100, 1.25, 2.75)
        # skull relief on the pillar front
        for (a, b) in ((0, 0), (1, 0), (2, 0), (0, 1), (2, 1), (0, 2), (1, 2), (2, 2), (1, 3)):
            v.box(side * 9 - 0.75 + a * 0.5, 8 - b * 0.5, -101.75, side * 9 - 0.25 + a * 0.5, 8.5 - b * 0.5, -101.5, BONE)
        # the open gate leaves, folded back against the fence outside
        lx0 = side * 10.75
        lx1 = side * 17.25
        for i in v.rng(min(lx0, lx1), max(lx0, lx1), 0):
            x = (i + 0.5) * 0.25
            if i % 3 == 0:
                v.box(x - 0.125, 0.5, -102.25, x + 0.125, 10.0, -102.0, IRON)
                v.box(x - 0.125, 10.0, -102.25, x + 0.125, 10.75, -102.0, IRON)
        for y in (0.5, 5.0, 9.5):
            v.box(lx0, y, -102.25, lx1, y + 0.25, -102.0, IRON)
        for t in range(10):
            a = t / 9 * math.pi
            v.put(side * 14 + math.cos(a) * 1.5, 7.25 + math.sin(a) * 1.5, -102.125, IRON)
    collider("GateLeaf", -17.25, 0, -102.5, -10.75, 10.75, -101.75)
    collider("GateLeaf", 10.75, 0, -102.5, 17.25, 10.75, -101.75)
    # wrought-iron arch over the gate, behind the PARANORMAL PETS sign (sign face is at z -100.75; the art stays behind it)
    for i in v.rng(-9.5, 9.5, 0):
        x = (i + 0.5) * 0.25
        ytop = 15.0 + 7.0 * (1 - (x / 9.5) ** 2)
        ylow = 14.0 + 1.75 * (1 - (x / 9.5) ** 2)
        v.box(x - 0.125, ytop - 0.5, -100.5, x + 0.125, ytop, -100.0, IRON)
        v.box(x - 0.125, ylow, -100.5, x + 0.125, ylow + 0.5, -100.0, IRON)
        if i % 4 == 0:
            v.box(x - 0.125, ylow, -100.5, x + 0.125, ytop, -100.25, IRON)
    v.box(-8.5, 15.75, -100.7, 8.5, 20.25, -100.5, (30, 26, 38))
    # bats on top of the arch
    BAT = ["X.......X", "XX..X..XX", "XXXXXXXXX", ".XXXXXXX.", "..X...X.."]
    for bx in (-5.5, 5.5, 0):
        by = 22.75 if bx == 0 else 21.0
        for r, rowtxt in enumerate(BAT):
            for cidx, ch in enumerate(rowtxt):
                if ch == "X":
                    v.box(bx - 1.125 + cidx * 0.25, by + (4 - r) * 0.25, -100.5, bx - 0.875 + cidx * 0.25, by + (5 - r) * 0.25, -100.25, IRON)
    # the front fence with stone posts, and short returns
    f = mesh("Entrance_Fence", "Entrance")
    iron_fence_x(f, -70, -10.5, -100.25, 7.0, 12.0, 1)
    iron_fence_x(f, 10.5, 70, -100.25, 7.0, 12.0, 2)
    iron_fence_z(f, -100, -76, -70.25, 7.0, 12.0, 3)
    iron_fence_z(f, -100, -76, 70, 7.0, 12.0, 4)
    # spawn rune circle
    gl = mesh("Entrance_Glow", "Entrance", glow=TEAL)
    gv = gl.v((0.5, 0.25, 0.5))
    for i in gv.rng(-8, 8, 0):
        for k in gv.rng(-96, -80, 2):
            x, _, z = gv.centre(i, 0, k)
            r = math.hypot(x, z + 88)
            a = math.atan2(z + 88, x)
            if 6.4 < r < 7.0 or (3.0 < r < 3.5 and math.sin(a * 5) > 0.2) or (r < 6.4 and abs(r - 5.0) < 0.3 and math.sin(a * 6) > 0.6):
                gv.cells[(i, 1, k)] = TEAL
    LIGHTS.append(([0, 2, -88], TEAL, 24, 1.0))


# ---------------------------------------------------------------- plaza
def ghost_dog(v, cx, by, cz, s, facing=-1, eyes=None):
    """A big sitting dog (marble, ghostly) facing -z when facing=-1. s = scale (studs per unit)."""
    T = tones(MARBLE)

    def col(x, y, z):
        r = hsh(77, x * 4, y * 4, z * 4)
        return T[0] if r < 0.18 else (T[2] if r < 0.24 else T[1])

    def b(x0, y0, z0, x1, y1, z1, c=col):
        v.box(cx + x0 * s, by + y0 * s, cz + facing * -z0 * s, cx + x1 * s, by + y1 * s, cz + facing * -z1 * s, c)

    b(-2.5, 0, -0.5, 2.5, 3.5, 3.5)     # haunches
    b(-1.6, 3, -2.5, 1.6, 8.5, 1.5)     # chest
    b(-1.8, 0, -3.2, -0.6, 4, -1.6)     # front legs
    b(0.6, 0, -3.2, 1.8, 4, -1.6)
    b(-1.9, 0, -3.8, -0.5, 0.8, -2.6)   # paws
    b(0.5, 0, -3.8, 1.9, 0.8, -2.6)
    b(-1.2, 6.5, -2.2, 1.2, 8.5, 0.2)   # neck
    b(-1.7, 8.0, -3.4, 1.7, 11.0, 0.0)  # head
    b(-1.0, 8.0, -5.6, 1.0, 9.6, -3.4)  # snout
    b(-0.5, 9.1, -5.9, 0.5, 9.7, -5.4, darker(MARBLE, 0.45))  # nose
    b(-1.7, 11.0, -1.4, -0.7, 12.2, -0.2)  # pointy ears
    b(-1.6, 12.2, -1.2, -1.0, 13.2, -0.4)
    b(0.7, 11.0, -1.4, 1.7, 12.2, -0.2)
    b(1.0, 12.2, -1.2, 1.6, 13.2, -0.4)
    b(-1.7, 7.0, -2.8, 1.7, 7.8, 1.6, (70, 200, 170))  # teal collar
    b(-0.4, 6.0, -3.0, 0.4, 7.0, -2.6, (255, 214, 120))  # tag
    # wispy ghost tail curling up behind
    for t in range(14):
        a = t / 13
        b(-0.6 + a * 0.4, 0.5 + a * 5.5, 3.2 + math.sin(a * 3.2) * 1.8, 0.6 - a * 0.2, 1.3 + a * 5.5, 4.0 + math.sin(a * 3.2) * 1.8)
    if eyes is not None:
        for ex in (-1.1, 0.5):
            eyes.box(cx + ex * s, by + 9.9 * s, cz + facing * 3.4 * s, cx + (ex + 0.6) * s, by + 10.5 * s, cz + facing * 3.6 * s, TEAL)


def candles(m, glowm, x, z, n=4, y0=0.0, seed=0):
    v = m.v(0.25)
    g = glowm.v(0.25)
    rr = random.Random(seed)
    for _ in range(n):
        dx, dz = rr.uniform(-0.9, 0.9), rr.uniform(-0.9, 0.9)
        h = rr.choice((0.5, 0.75, 1.0, 1.25, 1.5))
        px, pz = x + dx, z + dz
        v.box(px, y0, pz, px + 0.25, y0 + h, pz + 0.25, WAX)
        if rr.random() < 0.5:
            v.box(px + 0.25, y0, pz, px + 0.5, y0 + 0.25, pz + 0.25, WAX)
        v.box(px, y0 + h, pz, px + 0.25, y0 + h + 0.25, pz + 0.25, (40, 36, 30))
        g.box(px, y0 + h + 0.25, pz, px + 0.25, y0 + h + 0.75, pz + 0.25, FLAME)


def pumpkin(m, glowm, x, z, s=1.0, face=-1, y0=0.0, seed=0):
    v = m.v(0.25)
    g = glowm.v(0.25)
    T = tones(PUMPKIN)
    rx, ry = 1.1 * s, 0.8 * s
    cy = y0 + ry
    for i in v.rng(x - rx, x + rx, 0):
        for j in v.rng(y0, y0 + 2 * ry, 1):
            for k in v.rng(z - rx, z + rx, 2):
                px, py, pz = v.centre(i, j, k)
                d = ((px - x) / rx) ** 2 + ((py - cy) / ry) ** 2 + ((pz - z) / rx) ** 2
                if d > 1.0:
                    continue
                a = math.atan2(pz - z, px - x)
                rib = math.floor((a / (2 * math.pi) + 0.5) * 10)
                col = T[0] if rib % 2 == 0 else T[1]
                if d > 0.72:
                    fx = (px - x) * -face  # carved face on the side that faces `face`
                    on_face = (pz - z) * face > rx * 0.55
                    fy = (py - cy) / ry
                    eye = on_face and 0.05 < fy < 0.5 and 0.2 < abs(fx) / rx < 0.6 and (fy - 0.05) < (0.6 - abs(abs(fx) / rx - 0.4) * 2.5) * 0.45
                    mouth = on_face and -0.55 < fy < -0.15 and abs(fx) / rx < 0.62 and not (abs(fx) / rx > 0.15 and abs(fx) / rx < 0.3 and fy > -0.3)
                    if eye or mouth:
                        g.cells[(i, j, k)] = PUMPKIN
                        continue
                v.cells[(i, j, k)] = col
    v.box(x - 0.125, y0 + 2 * ry - 0.125, z - 0.125, x + 0.125, y0 + 2 * ry + 0.5, z + 0.125, STEM)


def lamp_post(m, x, z):
    v = m.v(0.25)
    v.box(x - 0.75, 0, z - 0.75, x + 0.75, 0.5, z + 0.75, IRON)
    v.box(x - 0.5, 0.5, z - 0.5, x + 0.5, 1.25, z + 0.5, IRON)
    v.box(x - 0.25, 1.25, z - 0.25, x + 0.25, 8.5, z + 0.25, IRON)
    for t in range(6):
        a = t / 5 * math.pi
        v.put(x + math.cos(a) * 0.75 + 0.125, 7.0 + math.sin(a) * 0.75, z + 0.125, IRON)
    lantern_cage(m, x, 8.5, z, 1.125, 2.25)


def bench(m, x, z, back=1):
    v = m.v(0.25)
    T = tones(WOOD)
    for k, zz in enumerate((-0.5, 0.0, 0.5)):
        v.box(x - 2.5, 1.5, z + zz - 0.25, x + 2.5, 1.75, z + zz + 0.125, T[k % 2])
    for sx in (-2, 2):
        v.box(x + sx - 0.25, 0, z - 0.75, x + sx + 0.25, 1.5, z + 0.75, IRON)
        v.box(x + sx - 0.25, 1.75, z + back * 0.75 - 0.125, x + sx + 0.25, 3.5, z + back * 0.75 + 0.125, IRON)
    for y in (2.25, 3.0):
        v.box(x - 2.5, y, z + back * 0.75 - 0.125, x + 2.5, y + 0.5, z + back * 0.75 + 0.125, T[0])
    collider("Bench", x - 2.5, 0, z - 0.75, x + 2.5, 2.0, z + 0.75)


def build_plaza():
    m = mesh("Plaza_Statue", "Plaza")
    s = m.v(0.5)
    s.box(-6.5, 0, -6.5, 6.5, 1.0, 6.5, blocks(STONE_D, 31, 1.5, 0.5))
    s.box(-5.5, 1.0, -5.5, 5.5, 3.0, 5.5, blocks(STONE, 32, 1.5, 1.0, 2.2))
    s.box(-6.0, 2.5, -6.0, 6.0, 3.0, 6.0, STONE_L)
    gl = mesh("Plaza_Glow", "Plaza", glow=TEAL)
    ghost_dog(s, 0, 3.0, 0.5, 1.45, -1, gl.v(0.25))
    # paw print on the plinth front
    PAW = [".X.X.", "X...X", ".XXX.", "XXXXX", ".XXX."]
    for r, row in enumerate(PAW):
        for cidx, ch in enumerate(row):
            if ch == "X":
                s.box(-1.25 + cidx * 0.5, 2.5 - r * 0.33 - 0.5, -6.0, -0.75 + cidx * 0.5, 2.5 - r * 0.33, -5.5, darker(STONE, 0.5))
    collider("Statue", -3.6, 3.0, -7.5, 3.6, 20.0, 6.5)
    # a glowing teal ring around the statue, set in the paving
    gv = gl.v((0.5, 0.25, 0.5))
    for i in gv.rng(-10, 10, 0):
        for k in gv.rng(-10, 10, 2):
            x, _, z = gv.centre(i, 0, k)
            if 8.4 < math.hypot(x, z) < 9.0:
                gv.cells[(i, 1, k)] = TEAL
    LIGHTS.append(([0, 4, -8], TEAL, 30, 1.0))
    d = mesh("Plaza_Decor", "Plaza")
    fl = mesh("Plaza_Flames", "Plaza", glow=FLAME)
    for bx, bz, back in ((-18, -17, -1), (18, -17, -1), (-18, 19, 1), (18, 19, 1)):
        bench(d, bx, bz, back)
    for a in range(8):
        ang = (a + 0.5) * math.pi / 4
        x, z = math.sin(ang) * 28, math.cos(ang) * 28
        if abs(x) > 25:
            continue
        pumpkin(d, fl, x, z, 1.1, -1 if z > 0 else 1, 0.25, 40 + a)
    for (x, z) in ((-5, -6.8), (5, -6.8), (-5, 6.8), (5, 6.8)):
        candles(d, fl, x, z, 5, 1.0, int(x * 10 + z))


# ---------------------------------------------------------------- crypts
BONE_ICON = ["XX......XX", "XXX....XXX", ".XXXXXXXX.", ".XXXXXXXX.", "XXX....XXX", "XX......XX"]
HAT_ICON = ["..XXXXXX..", "..XXXXXX..", "..XXXXXX..", "..PPPPPP..", "XXXXXXXXXX"]


def build_crypt(name, cx, cz, side, glowc, icon, title):
    """A mausoleum over the builder crypt (Walls 28x16x20). side=+1: the door faces +x (west crypt). u = outward along the door normal."""
    m = mesh(f"Crypt_{name}", "Crypts")
    g = mesh(f"Crypt_{name}_Glow", "Crypts", glow=glowc)
    s = m.v(0.5)
    v = m.v(0.25)
    gv = g.v(0.25)

    def X(u):
        return cx + side * u

    def cb(vox, u0, u1, y0, y1, v0, v1, col):
        vox.box(X(u0), y0, cz + v0, X(u1), y1, cz + v1, col)

    def cc(vox, u0, u1, y0, y1, v0, v1):
        vox.clear(X(u0), y0, cz + v0, X(u1), y1, cz + v1)

    cb(s, -15, 15, 0, 1, -11, 11, blocks(STONE_D, 51, 2.0, 0.5))
    cb(s, -14, 14, 1, 16, -10, 10, blocks(STONE, 52 + side, 2.0, 1.0, 4.0))
    for uu in (-14, 13):
        for vv in (-10.5, 9):
            cb(s, uu - 0.5, uu + 1.5, 1, 15.5, vv, vv + 1.5, blocks(STONE_L, 53, 1.0, 1.0, 3.0))
    cb(s, -14.5, 14.5, 15.0, 16.5, -10.5, 10.5, STONE_L)
    # stepped gable roof, ridge along u (the gable end faces the plaza)
    T = tones(SLATE)
    for t in range(12):
        w = 11.5 - t
        y0 = 16.5 + t * 0.5
        cb(s, -15, 15, y0, y0 + 0.5, -w, w, (lambda tt: (lambda x, y, z: T[0] if hsh(61, tt, math.floor((x + z) / 1.5)) < 0.2 else (T[1] if hsh(62, x * 2, z * 2) > 0.1 else T[2])))(t))
    cb(s, -15.5, 15.5, 22.5, 23.0, -1.0, 1.0, STONE_D)
    s.blob(X(15.0), 23.75, cz, 0.75, STONE_L)
    s.blob(X(-15.0), 23.75, cz, 0.75, STONE_L)
    # door: stepped arch recess with a glowing doorway
    cc(s, 12.5, 14.5, 1, 10, -4, 4)
    cc(s, 13, 14.5, 10, 11, -3, 3)
    cc(s, 13, 14.5, 11, 11.5, -2, 2)
    cb(gv, 12.75, 13.0, 1, 11.5, -4, 4, glowc)
    for vv in (-4.5, 4.0):
        cb(s, 13.5, 15.0, 1, 11.5, vv, vv + 0.5, STONE_L)
    cb(s, 13.5, 15.0, 11.5, 12.0, -4.5, 4.5, STONE_L)
    # open iron door leaves folded back against the facade
    for vv0, vv1 in ((-8.0, -5.0), (5.0, 8.0)):
        for k in v.rng(cz + vv0, cz + vv1, 2):
            if k % 3 == 0:
                vz = (k + 0.5) * 0.25 - cz
                cb(v, 14.0, 14.25, 1.0, 9.5, vz - 0.125, vz + 0.125, IRON)
        for y in (1.0, 5.0, 9.25):
            cb(v, 14.0, 14.25, y, y + 0.25, vv0, vv1, IRON)
    # pillars flanking the door
    for vv in (-5.0, 4.0):
        cb(s, 14, 15, 1, 11.5, vv, vv + 1, blocks(STONE_L, 55, 1.0, 0.5))
        cb(s, 13.5, 15.5, 11.5, 12.0, vv - 0.5, vv + 1.5, STONE_L)
        cb(s, 13.5, 15.5, 1.0, 1.5, vv - 0.5, vv + 1.5, STONE_L)
        collider("CryptPillar", X(14) if side > 0 else X(15.5), 1, cz + vv - 0.5, X(15.5) if side > 0 else X(14), 12, cz + vv + 1.5)
    # steps
    cb(s, 15, 17, 0, 0.5, -6, 6, STONE_D)
    cb(s, 15, 16, 0.5, 1.0, -6, 6, STONE)
    # sign board above the door (an extra SurfaceGui sign goes on it in Studio)
    cb(s, 14, 14.5, 12.5, 15.0, -6.5, 6.5, (30, 26, 38))
    cb(v, 14.5, 14.75, 12.25, 12.5, -6.75, 6.75, IRON)
    cb(v, 14.5, 14.75, 15.0, 15.25, -6.75, 6.75, IRON)
    SIGNS.append((f"{name}DoorSign", [X(14.65), 13.75, cz], [0.2, 2.2, 12.6], "Right" if side > 0 else "Left", title, list(glowc)))
    # board behind the builder's side sign (z = cz - 10.3, faces the spawn)
    cb(s, -8.5, 8.5, 11.5, 15.5, -10.5, -10.0, (30, 26, 38))
    # emblem on the gable
    for r, row in enumerate(icon):
        for cidx, ch in enumerate(row):
            if ch != ".":
                col = BONE if icon is BONE_ICON else ((40, 34, 52) if ch == "X" else glowc)
                vv = -2.5 + cidx * 0.5
                cb(v, 15.0, 15.5, 20.5 - r * 0.5, 21.0 - r * 0.5, vv, vv + 0.5, col)
    # lanterns either side of the door: the builder lamp at v -6 gets a cage, the art adds its twin at v +6
    lantern_cage(m, X(15.5), 10.0, cz - 6, 0.875, 2.0)
    lantern_cage(m, X(15.5), 10.0, cz + 6, 0.875, 2.0)
    cb(gv, 14.875, 16.125, 10.25, 11.75, 5.375, 6.625, glowc)
    for vv in (-6, 6):
        cb(v, 14.0, 15.5, 12.75, 13.0, vv - 0.125, vv + 0.125, IRON)
    # barred side windows with a glow behind
    for vv in (-10.25, 10.0):
        for uu in (-7, 0):
            cb(s, uu, uu + 3, 8, 11.5, vv, vv + 0.25 if vv > 0 else vv + 0.25, (30, 26, 38))
            cc(s, uu, uu + 3, 8, 11, -10 if vv < 0 else 9.5, -9.5 if vv < 0 else 10)
            cb(gv, uu, uu + 3, 8, 11, -9.75 if vv < 0 else 9.5, -9.5 if vv < 0 else 9.75, glowc)
            for b in range(4):
                cb(v, uu + 0.375 + b * 0.75, uu + 0.625 + b * 0.75, 8, 11, -10.25 if vv < 0 else 10.0, -10.0 if vv < 0 else 10.25, IRON)
    LIGHTS.append(([X(17), 5, cz], list(glowc), 26, 1.2))
    # pumpkins and candles on the steps
    d = mesh("Crypts_Decor", "Crypts")
    fl = mesh("Crypts_Flames", "Crypts", glow=FLAME)
    pumpkin(d, fl, X(17.5), cz - 7.5, 1.0, -1, 0.0, 70 + side)
    pumpkin(d, fl, X(17.5), cz + 7.5, 0.8, -1, 0.0, 72 + side)
    candles(d, fl, X(16.5), cz + 3.2 * side, 4, 1.0, 74 + side)


# ---------------------------------------------------------------- book monument
RUNES = [["XX", "X.", "XX"], ["X.", "XX", ".X"], ["XX", ".X", "X."], [".X", "XX", "X."]]


def build_book():
    cx, cz = -26.0, 40.0
    m = mesh("Book_Obelisk", "BookMonument")
    g = mesh("Book_Glow", "BookMonument", glow=PURPLE)
    s = m.v(0.5)
    v = m.v(0.25)
    gv = g.v(0.25)
    s.box(cx - 7, 0, cz - 5, cx + 7, 1, cz + 5, blocks(STONE_D, 81, 1.5, 0.5))
    s.box(cx - 6, 1, cz - 4, cx + 6, 2, cz + 4, blocks(STONE, 82, 1.5, 0.5))
    for j in s.rng(2, 22, 1):
        y = (j + 0.5) * 0.5
        hw = 3.0 - (y - 2) * 0.04
        back = 2.0 - (y - 2) * 0.03
        s.box(cx - hw, j * 0.5, cz - 2.0, cx + hw, (j + 1) * 0.5, cz + back, blocks(STONE, 83, 1.5, 1.0, 4.0))
    for t in range(8):
        w = 2.2 - t * 0.3
        s.box(cx - w, 22 + t * 0.5, cz - 1.5 - 0.0, cx + w, 22.5 + t * 0.5, cz + 1.5, STONE_L)
    gv.box(cx - 0.5, 26.0, cz - 0.5, cx + 0.5, 27.0, cz + 0.5, PURPLE)
    # carved frame around the builder's glowing pages (BookGlow is at z 37.8)
    for (x0, y0, x1, y1) in ((-3.0, 5.0, 3.0, 5.5), (-3.0, 18.5, 3.0, 19.0), (-3.0, 5.0, -2.5, 19.0), (2.5, 5.0, 3.0, 19.0)):
        s.box(cx + x0, y0, cz - 2.5, cx + x1, y1, cz - 2.0, STONE_L)
    # glowing runes on the sides
    for sx in (-1, 1):
        for n in range(7):
            rune = RUNES[(n + (1 if sx > 0 else 0)) % 4]
            y = 6 + n * 2.0
            hw = 3.0 - (y - 2) * 0.04
            for r, row in enumerate(rune):
                for cidx, ch in enumerate(row):
                    if ch == "X":
                        xx = cx + sx * (hw + 0.125)
                        gv.box(xx - 0.125, y + (2 - r) * 0.25, cz - 0.25 + cidx * 0.25, xx + 0.125, y + (3 - r) * 0.25, cz + cidx * 0.25, PURPLE)
    # board behind the builder sign (sign face at z 37.25) on two iron brackets
    s.box(cx - 7.5, 22.0, cz - 2.5, cx + 7.5, 25.0, cz - 2.0, (30, 26, 38))
    for bx in (-5, 5):
        v.box(cx + bx - 0.125, 22.0, cz - 2.25, cx + bx + 0.125, 22.25, cz - 0.0, IRON)
    # lectern with an open glowing book
    d = m.v(0.25)
    d.box(cx - 1, 0, cz - 8, cx + 1, 0.5, cz - 6, STONE_D)
    d.box(cx - 0.5, 0.5, cz - 7.5, cx + 0.5, 3.0, cz - 6.5, STONE)
    d.box(cx - 1.25, 3.0, cz - 8, cx + 1.25, 3.25, cz - 6, (90, 40, 46))
    gv.box(cx - 1.0, 3.25, cz - 7.75, cx - 0.125, 3.5, cz - 6.25, (230, 210, 255))
    gv.box(cx + 0.125, 3.25, cz - 7.75, cx + 1.0, 3.5, cz - 6.25, (230, 210, 255))
    collider("Lectern", cx - 1, 0, cz - 8, cx + 1, 3.5, cz - 6)
    LIGHTS.append(([cx, 4, cz - 7], PURPLE, 24, 1.0))
    fl = mesh("Book_Flames", "BookMonument", glow=FLAME)
    for (x, z) in ((-5.5, -3.5), (5.5, -3.5), (-5.5, 3.5), (5.5, 3.5)):
        candles(m, fl, cx + x, cz + z, 4, 2.0, 90 + int(x))


# ---------------------------------------------------------------- portal gate
def build_portal():
    PZ = 96.0
    m = mesh("Portal_Arch", "PortalGate")
    s = m.v(0.5)
    v = m.v(0.25)
    for side in (-1, 1):
        x0, x1 = side * 9, side * 15
        s.box(x0 - side * 0.5 + side * 0.5, 0, PZ - 3.5, x1 + side * 1, 3, PZ + 3.5, blocks(STONE_D, 101, 2.0, 1.0))
        s.box(x0, 3, PZ - 2.5, x1, 25, PZ + 2.5, blocks(STONE, 102 + side, 2.0, 1.0, 6.0))
        s.box(x0 - side * 0.0, 23.5, PZ - 3.0, x1 + side * 0.5, 25.0, PZ + 3.0, STONE_L)
        # carved paw column inlay
        for n in range(4):
            y = 7 + n * 4
            s.box(side * 12 - 1.0, y, PZ - 3.0, side * 12 + 1.0, y + 2.0, PZ - 2.5, darker(STONE, 0.55))
    # lintel + round crown (behind the ENTER THE LIGHTHOUSE sign, whose face is at z 93.35)
    s.box(-15.5, 25, PZ - 2.5, 15.5, 31, PZ + 2.5, blocks(STONE, 104, 2.5, 1.5))
    for i in s.rng(-15.5, 15.5, 0):
        for j in s.rng(31, 41, 1):
            x, y, _ = s.centre(i, j, 0)
            if x * x + (y - 25) ** 2 <= 15.5 ** 2:
                for k in s.rng(PZ - 2.5, PZ + 2.5, 2):
                    s.set(i, j, k, blocks(STONE, 105, 2.0, 1.0))
    # keystone ghost dog (head only) above the sign
    gl = mesh("Portal_Glow", "PortalGate", glow=TEAL)
    T = tones(MARBLE)
    s.box(-2.5, 34, PZ - 3.5, 2.5, 38.5, PZ - 2.5, T[1])
    s.box(-1.5, 34, PZ - 4.5, 1.5, 35.5, PZ - 3.5, T[0])
    s.box(-3.0, 35, PZ - 3.5, -2.5, 38, PZ - 3.0, T[2])
    s.box(2.5, 35, PZ - 3.5, 3.0, 38, PZ - 3.0, T[2])
    gl.v(0.25).box(-1.5, 36.5, PZ - 3.75, -0.75, 37.25, PZ - 3.5, TEAL)
    gl.v(0.25).box(0.75, 36.5, PZ - 3.75, 1.5, 37.25, PZ - 3.5, TEAL)
    collider("PortalPlinth", -16, 0, PZ - 3.5, -8.5, 3, PZ + 3.5)
    collider("PortalPlinth", 8.5, 0, PZ - 3.5, 16, 3, PZ + 3.5)
    # the swirl in front of the builder's PortalTrigger (trigger front face at z 95.6)
    sw = mesh("Portal_Swirl_Glow", "PortalGate", glow=TEAL_L)
    sv = sw.v(0.5)
    for i in sv.rng(-9, 9, 0):
        for j in sv.rng(1, 25, 1):
            x, y, _ = sv.centre(i, j, 0)
            dx, dy = x, y - 13
            r = math.hypot(dx / 9, dy / 12)
            if r > 1.0:
                continue
            a = math.atan2(dy, dx)
            arm = ((a + r * 5.5) % (2 * math.pi / 3)) / (2 * math.pi / 3)
            if arm < 0.28 or r > 0.93:
                k = sv.key(0, 0, PZ - 0.75)[2]
                sv.cells[(i, j, k)] = TEAL_L
    # braziers with green fire in front of the pillars
    fire = mesh("Portal_Fire_Glow", "PortalGate", glow=GREEN)
    fv = fire.v(0.25)
    for side in (-1, 1):
        bx, bz = side * 12, PZ - 7
        v.box(bx - 0.5, 0, bz - 0.5, bx + 0.5, 3.5, bz + 0.5, IRON)
        v.box(bx - 1.0, 0, bz - 1.0, bx + 1.0, 0.5, bz + 1.0, IRON)
        for t in range(3):
            w = 1.0 + t * 0.5
            v.box(bx - w, 3.5 + t * 0.25, bz - w, bx + w, 3.75 + t * 0.25, bz + w, IRON)
        for i in fv.rng(bx - 1.5, bx + 1.5, 0):
            for k in fv.rng(bz - 1.5, bz + 1.5, 2):
                x, _, z = fv.centre(i, 0, k)
                hgt = 2.8 * (1 - math.hypot(x - bx, z - bz) / 1.6) + hsh(111, i, k) * 1.2
                for j in fv.rng(4.25, 4.25 + max(0, hgt), 1):
                    fv.cells[(i, j, k)] = GREEN
        collider("Brazier", bx - 1, 0, bz - 1, bx + 1, 4.5, bz + 1)
        LIGHTS.append(([bx, 6, bz], GREEN, 30, 1.4))
    # stone rims round the five party pads (pads are the builder's neon discs at z 80)
    pads = mesh("Portal_PadRims", "PortalGate")
    pv = pads.v((0.25, 0.25, 0.25))
    rg = mesh("Portal_Runes_Glow", "PortalGate", glow=TEAL)
    rv = rg.v((0.25, 0.25, 0.25))
    for n in range(5):
        px = (n - 2) * 11
        for i in pv.rng(px - 5.25, px + 5.25, 0):
            for k in pv.rng(80 - 5.25, 80 + 5.25, 2):
                x, _, z = pv.centre(i, 0, k)
                r = math.hypot(x - px, z - 80)
                if 4.1 < r < 5.1:
                    a = math.atan2(z - 80, x - px)
                    if abs(r - 4.6) < 0.2 and (math.sin(a * 4) > 0.97):
                        rv.cells[(i, 1, k)] = TEAL
                    else:
                        col = tones(STONE_D)[int(hsh(121, n, math.floor((a + 3.2) * 3)) * 2.99)]
                        pv.cells[(i, 0, k)] = col
                        pv.cells[(i, 1, k)] = col
    # iron fence wings either side of the arch, ending in glowing lamp pillars
    f = mesh("Portal_Fence", "PortalGate")
    iron_fence_x(f, -40, -16, PZ, 7.0, 12.0, 131)
    iron_fence_x(f, 16, 40, PZ, 7.0, 12.0, 132)
    for side in (-1, 1):
        f.v(0.5).box(side * 40 - 1.5, 0, PZ - 1.5, side * 40 + 1.5, 12, PZ + 1.5, blocks(STONE, 133, 1.5, 1.0, 3.0))
        f.v(0.5).box(side * 40 - 2.0, 12, PZ - 2.0, side * 40 + 2.0, 13, PZ + 2.0, STONE_L)
        fire.v(0.25).box(side * 40 - 1.0, 13, PZ - 1.0, side * 40 + 1.0, 15, PZ + 1.0, GREEN)
        collider("PortalPost", side * 40 - 1.5, 0, PZ - 1.5, side * 40 + 1.5, 13, PZ + 1.5)
    d = mesh("Portal_Decor", "PortalGate")
    fl = mesh("Portal_Flames", "PortalGate", glow=FLAME)
    for x in (-28, -20, 20, 28):
        pumpkin(d, fl, x, 90.5, 1.0, -1, 0.25, 140 + x)
    for x in (-6, 6):
        candles(d, fl, x * 4.5, 73, 5, 0.25, 150 + x)


# ---------------------------------------------------------------- plots
PAW = [".X.X.", "X...X", ".XXX.", "XXXXX", ".XXX."]


def build_plot(n):
    east = n > 4
    px = 92 if east else -92
    pz = (-30, 5, 40, 75)[(n - 1) % 4]
    o = -1 if east else 1  # the open side faces the plaza (+x for the west plots)
    m = mesh(f"Plot_{n}", "Plots")
    g = mesh(f"Plot_{n}_Glow", "Plots", glow=GREEN)
    gv = g.v(0.25)
    # ground: dark dirt with a grass edge
    dv = m.v((1, 0.25, 1))
    TD = tones(DIRT)
    for i in dv.rng(px - 12, px + 12, 0):
        for k in dv.rng(pz - 14, pz + 14, 2):
            x, _, z = dv.centre(i, 0, k)
            edge = abs(x - px) > 11 or abs(z - pz) > 13
            t = vnoise(x, z, 4.0, 160 + n)
            col = tones(GRASS)[1 if t > 0.4 else 2] if edge else (TD[0] if t < 0.3 else (TD[1] if t < 0.7 else TD[2]))
            if not edge and hsh(161, i, k, n) > 0.985:
                col = STONE_D
            dv.cells[(i, 0, k)] = col
            dv.cells[(i, 1, k)] = col
    # pedestals: grave plinths 4x4 with their tops exactly at y 2.7 (the builder Pedestal_N tops)
    pv = m.v((0.5, 0.3, 0.5))
    for i in range(6):
        col, row = i % 3, i // 3
        x, z = px - 7 + col * 7, pz - 5 + row * 10
        pv.box(x - 2.25, 0.3, z - 2.25, x + 2.25, 0.9, z + 2.25, blocks(STONE_D, 171 + i, 1.0, 0.3))
        pv.box(x - 1.75, 0.9, z - 1.75, x + 1.75, 2.1, z + 1.75, blocks(STONE, 172 + i, 1.0, 0.6))
        pv.box(x - 2.0, 2.1, z - 2.0, x + 2.0, 2.7, z + 2.0, STONE_L)
        for r, rowtxt in enumerate(PAW):
            for c2, ch in enumerate(rowtxt):
                if ch == "X":
                    zz = z - 1.25 + c2 * 0.5
                    m.v(0.25).box(x + o * 1.75, 1.9 - r * 0.25 - 0.25, zz, x + o * 2.0, 1.9 - r * 0.25, zz + 0.25, darker(STONE, 0.5))
    # iron fence on the back and the two ends (the builder fence parts are the collision)
    back = px - o * 12
    iron_fence_z(m, pz - 14, pz + 14, back - 0.125, 5.0, 14.0, 180 + n, collide=False)
    iron_fence_x(m, px - 12, px + 12, pz - 14.125, 5.0, 24.0, 181 + n, collide=False)
    iron_fence_x(m, px - 12, px + 12, pz + 13.875, 5.0, 24.0, 182 + n, collide=False)
    for zz in (pz - 14, pz + 14):
        for xx in (px + o * 12, back):
            gv.box(xx - 0.5, 7.5, zz - 0.5, xx + 0.5, 8.5, zz + 0.5, GREEN)
            m.v(0.25).box(xx - 0.625, 8.5, zz - 0.625, xx + 0.625, 8.75, zz + 0.625, IRON)
    # a big headstone at the back with a paw print
    hs = m.v(0.25)
    hx = px - o * 10.75
    for j in hs.rng(0.5, 7.0, 1):
        y = (j + 0.5) * 0.25
        half = 3.0 if y < 5.5 else math.sqrt(max(0.0, 3.0 ** 2 - ((y - 5.5) / 1.5 * 3.0) ** 2))
        hs.box(hx - 0.5, j * 0.25, pz - half, hx + 0.5, (j + 1) * 0.25, pz + half, blocks(STONE, 190 + n, 1.0, 0.5, 1.5))
    for r, rowtxt in enumerate(PAW):
        for c2, ch in enumerate(rowtxt):
            if ch == "X":
                zz = pz - 1.25 + c2 * 0.5
                gv.box(hx + o * 0.5, 4.5 - r * 0.5, zz, hx + o * 0.625, 5.0 - r * 0.5, zz + 0.5, GREEN)
    collider("Headstone", hx - 0.5, 0, pz - 3, hx + 0.5, 7, pz + 3)
    # posts and a board behind the builder NameSign (sign face at z pz - 14.85)
    sv = m.v(0.25)
    for sx in (-5.5, 5.25):
        sv.box(px + sx, 0, pz - 14.75, px + sx + 0.25, 10.0, pz - 14.25, IRON)
        sv.box(px + sx - 0.125, 10.0, pz - 14.75, px + sx + 0.375, 10.5, pz - 14.25, IRON)
    sv.box(px - 5.25, 6.5, pz - 14.75, px + 5.25, 9.5, pz - 14.5, (30, 26, 38))
    # candles at the headstone
    fl = mesh("Plots_Flames", "Plots", glow=FLAME)
    candles(m, fl, hx + o * 1.5, pz + 3.8, 3, 0.5, 200 + n)


# ---------------------------------------------------------------- scenery: graves, trees, tombs
GLYPHS = {
    "paw": PAW,
    "bone": ["X...X", ".XXX.", ".XXX.", "X...X"],
    "cat": ["X...X", "XX.XX", "XXXXX", "X.X.X", ".XXX."],
    "rip": ["XXX.XXX.XXX", "X.X..X..X.X", "XX...X..XXX", "X.X..X..X..", "X.X.XXX.X.."],
    "cross": [".X.", "XXX", ".X.", ".X."],
}


def gravestone(m, x, z, kind, face, seed):
    v = m.v(0.25)
    rr = random.Random(seed)
    w = rr.choice((2.0, 2.5, 3.0, 3.5))
    h = rr.choice((3.0, 3.5, 4.0, 4.5, 5.5))
    th = 0.75
    lean = rr.uniform(-0.12, 0.12)
    tilt = rr.uniform(-0.1, 0.1)
    base = rr.choice((STONE, STONE, STONE_D, (96, 100, 106), (112, 106, 100)))
    T = tones(base)
    # footing
    v.box(x - w / 2 - 0.25, 0, z - th / 2 - 0.25, x + w / 2 + 0.25, 0.5, z + th / 2 + 0.25, T[2])
    rows = int(h / 0.25)
    for j in range(rows):
        y = 0.5 + j * 0.25
        sh = math.floor(j * lean) * 0.25
        st = math.floor(j * tilt) * 0.25
        half = w / 2
        if kind == "round" and y > 0.5 + h - w / 2:
            dy = y - (0.5 + h - w / 2)
            half = math.sqrt(max(0.0, (w / 2) ** 2 - dy * dy))
        elif kind == "peak" and y > 0.5 + h - w / 2:
            half = w / 2 - (y - (0.5 + h - w / 2))
        elif kind == "cross":
            arm_y = 0.5 + h * 0.62
            half = 0.5 if not (arm_y < y < arm_y + 0.75) else w / 2
        elif kind == "broken" and y > 0.5 + h * 0.6:
            half = w / 2 - (y - 0.5 - h * 0.6) * (0.5 + rr.random())
        if half < 0.12:
            continue
        for i in v.rng(x + sh - half, x + sh + half, 0):
            for k in v.rng(z + st - th / 2, z + st + th / 2, 2):
                r = hsh(seed, j // 3)
                col = T[0] if r < 0.2 else (T[2] if r < 0.3 else T[1])
                if y < 1.6 and vnoise(i, j * 2, 3.5, seed) > 0.6:
                    col = MOSS
                v.cells[(i, j + 2, k)] = col
    # carving on the front face
    glyph = GLYPHS[rr.choice(("paw", "bone", "cat", "rip", "cross", "paw"))]
    gh, gw = len(glyph), len(glyph[0])
    if gw * 0.25 < w - 0.5 and kind != "cross":
        top = 0.5 + h * 0.72
        for r, rowtxt in enumerate(glyph):
            for c2, ch in enumerate(rowtxt):
                if ch == "X":
                    jj = int((top - r * 0.25) / 0.25)
                    sh = math.floor((jj - 2) * lean) * 0.25
                    st = math.floor((jj - 2) * tilt) * 0.25
                    xx = x + sh - gw * 0.125 + c2 * 0.25
                    zz = z + st + face * (th / 2 - 0.125)
                    key = v.key(xx + (0.125 if face < 0 else 0.125), jj * 0.25 + 0.125, zz)
                    v.cells.pop(key, None)
                    back = (key[0], key[1], key[2] - face)
                    if back in v.cells:
                        v.cells[back] = darker(base, 0.45)
    # a dirt mound in front of some graves
    if rr.random() < 0.5:
        dv = m.v(0.5)
        for i in dv.rng(x - 1.0, x + 1.0, 0):
            for k in dv.rng(z + face * 1.0 - (2.5 if face < 0 else 0), z + face * 1.0 + (0 if face < 0 else 2.5), 2):
                dv.cells[(i, 0, k)] = tones(DIRT)[int(hsh(seed, i, k) * 2.99)]
    collider("Grave", x - w / 2 - 0.3, 0, z - 0.7, x + w / 2 + 0.3, h + 0.5, z + 0.7)


def tree(m, x, z, h, seed, glowm=None):
    v = m.v(0.5)
    rr = random.Random(seed)
    T = tones(BARK)

    def col(px, py, pz):
        r = hsh(seed, math.floor(py * 1.0), math.floor(math.atan2(pz - z, px - x) * 2))
        return T[0] if r < 0.15 else (T[2] if r < 0.35 else T[1])

    lean = (rr.uniform(-1.5, 1.5), rr.uniform(-1.5, 1.5))
    pts = []
    for s in range(12):
        t = s / 11
        pts.append((x + lean[0] * t * t + math.sin(t * 5 + seed) * 0.4, t * h * 0.7, z + lean[1] * t * t + math.cos(t * 4 + seed) * 0.4))
    for a, b in zip(pts, pts[1:]):
        r0 = 1.4 - a[1] / (h * 0.7) * 0.8
        r1 = 1.4 - b[1] / (h * 0.7) * 0.8
        v.line(a, b, r0, r1, col)
    for k in range(rr.randint(3, 5)):  # roots
        ang = rr.uniform(0, 2 * math.pi)
        v.line((x, 0.4, z), (x + math.cos(ang) * 2.8, 0.0, z + math.sin(ang) * 2.8), 0.7, 0.3, col)

    def branch(p, ang, up, length, r, depth):
        end = (p[0] + math.cos(ang) * length, p[1] + up * length, p[2] + math.sin(ang) * length)
        mid = ((p[0] + end[0]) / 2 + rr.uniform(-0.8, 0.8), (p[1] + end[1]) / 2 + rr.uniform(-0.4, 0.6), (p[2] + end[2]) / 2 + rr.uniform(-0.8, 0.8))
        v.line(p, mid, r, r * 0.75, col)
        v.line(mid, end, r * 0.75, max(0.25, r * 0.45), col)
        if depth > 0:
            for _ in range(rr.randint(1, 2)):
                branch(mid if rr.random() < 0.5 else end, ang + rr.uniform(-1.1, 1.1), rr.uniform(0.1, 0.7), length * 0.55, max(0.25, r * 0.55), depth - 1)
        return end

    ends = []
    for b in range(rr.randint(3, 5)):
        t = rr.uniform(0.45, 1.0)
        p = pts[min(11, int(t * 11))]
        ends.append(branch(p, rr.uniform(0, 2 * math.pi), rr.uniform(0.2, 0.8), rr.uniform(4.5, 7.5), 0.7, 1))
    if glowm is not None and ends:
        e = min(ends, key=lambda q: q[1])
        lv = m.v(0.25)
        lv.box(e[0] - 0.125, e[1] - 2.0, e[2] - 0.125, e[0] + 0.125, e[1], e[2] + 0.125, IRON)
        glowm.v(0.25).box(e[0] - 0.5, e[1] - 3.0, e[2] - 0.5, e[0] + 0.5, e[1] - 2.0, e[2] + 0.5, glowm.glow)
        lv.box(e[0] - 0.625, e[1] - 2.0, e[2] - 0.625, e[0] + 0.625, e[1] - 1.75, e[2] + 0.625, IRON)
    collider("Tree", x - 1.3, 0, z - 1.3, x + 1.3, h * 0.6, z + 1.3)


def mushrooms(glowm, m, x, z, seed):
    rr = random.Random(seed)
    v = m.v(0.25)
    g = glowm.v(0.25)
    for _ in range(rr.randint(3, 6)):
        px, pz = x + rr.uniform(-1.6, 1.6), z + rr.uniform(-1.6, 1.6)
        hgt = rr.choice((0.25, 0.5, 0.75))
        v.box(px, 0, pz, px + 0.25, hgt, pz + 0.25, (200, 196, 210))
        g.box(px - 0.25, hgt, pz - 0.25, px + 0.5, hgt + 0.25, pz + 0.5, PURPLE)


def tomb(m, x, z, seed, face=-1):
    s = m.v(0.5)
    s.box(x - 5, 0, z - 4, x + 5, 0.5, z + 4, STONE_D)
    s.box(x - 4.5, 0.5, z - 3.5, x + 4.5, 7, z + 3.5, blocks(STONE, seed, 1.5, 1.0, 3.0))
    for t in range(5):
        s.box(x - 5 + t * 0.5, 7 + t * 0.5, z - 4 + t * 0.5, x + 5 - t * 0.5, 7.5 + t * 0.5, z + 4 - t * 0.5, tones(SLATE)[t % 2])
    s.clear(x - 1.5, 0.5, z + face * 3.5 - (0.5 if face > 0 else -0.0), x + 1.5, 5, z + face * 3.0)
    s.box(x - 1.5, 0.5, z + face * 3.0, x + 1.5, 5, z + face * 2.5, (24, 22, 30))
    s.blob(x, 10.25, z, 0.75, STONE_L)
    collider("Tomb", x - 5, 0, z - 4, x + 5, 9.5, z + 4)


def build_scenery():
    # gravestones in loose rows, lots of them, crooked
    zones = [(-70, -22, -92, -32), (22, 70, -92, -32), (-64, -40, 26, 64), (14, 64, 26, 62), (-40, 40, 40, 62), (-66, -40, -12, 24), (40, 66, 22, 62)]
    placed = []
    gi = 0
    for (x0, x1, z0, z1) in zones:
        z = z0
        while z <= z1:
            x = x0
            while x <= x1:
                jx, jz = RNG.uniform(-1.2, 1.2), RNG.uniform(-0.8, 0.8)
                gx, gz = x + jx, z + jz
                if RNG.random() < 0.62 and free(gx, gz, 2.5) and all(math.hypot(gx - a, gz - b) > 4.2 for a, b in placed):
                    placed.append((gx, gz))
                x += 6.0
            z += 7.0
    quads = {}
    for gx, gz in placed:
        q = ("W" if gx < 0 else "E") + ("S" if gz < 0 else "N")
        quads.setdefault(q, []).append((gx, gz))
    for q, lst in quads.items():
        m = mesh(f"Graves_{q}", "Scenery")
        for gx, gz in lst:
            gi += 1
            kind = RNG.choice(("round", "round", "peak", "cross", "broken", "round"))
            face = -1 if RNG.random() < 0.75 else 1
            gravestone(m, round(gx * 4) / 4, round(gz * 4) / 4, kind, face, 1000 + gi)
    # dead trees around the edge and in the grave fields
    tm = mesh("Trees", "Scenery")
    tm2 = mesh("Trees_2", "Scenery")
    lg = mesh("Trees_Lanterns_Glow", "Scenery", glow=GREEN)
    mg = mesh("Mushrooms_Glow", "Scenery", glow=PURPLE)
    md = mesh("Mushrooms", "Scenery")
    trees = []
    for a in range(26):
        ang = a / 26 * 2 * math.pi + RNG.uniform(-0.08, 0.08)
        r = RNG.uniform(100, 108)
        x, z = math.sin(ang) * r, math.cos(ang) * r
        if free(x, z, 1.0) or (abs(x) > 60 and z > -100 and math.hypot(x, z) < 112 and not (66 < abs(x) < 110 and -48 < z < 93)):
            if all(math.hypot(x - a2, z - b2) > 7 for a2, b2 in placed + trees):
                trees.append((x, z))
    for (x, z) in ((-48, -50), (48, -48), (-30, -74), (34, -70), (-52, 40), (55, 34), (-20, 58), (24, 56)):
        if free(x, z, 1.0):
            trees.append((x, z))
    for n, (x, z) in enumerate(trees):
        tree(tm if n % 2 == 0 else tm2, x, z, RNG.uniform(14, 22), 2000 + n, lg if n % 3 == 0 else None)
        if n % 2 == 1:
            mushrooms(mg, md, x + 2.5, z + 1.5, 2100 + n)
    # two little family tombs
    tb = mesh("Tombs", "Scenery")
    tomb(tb, -46, -66, 2201, -1)
    tomb(tb, 46, -66, 2202, -1)
    # pumpkins and candles all over, lamp posts on the paths
    d = mesh("Scenery_Decor", "Scenery")
    fl = mesh("Scenery_Flames", "Scenery", glow=FLAME)
    for (x, z) in ((-13, -95), (13, -95), (-15, -91), (15, -91), (-9, -60), (9, -45), (-9, 30), (9, 60)):
        pumpkin(d, fl, x, z, RNG.choice((0.8, 1.0, 1.3)), -1 if x > 0 else -1, 0.0, 2300 + int(x * 3 + z))
    for n, (gx, gz) in enumerate(placed):
        if n % 5 == 0:
            candles(d, fl, gx + 1.6, gz - 1.4, 3, 0.0, 2400 + n)
    for n, (gx, gz) in enumerate(placed):
        if n % 12 == 3:
            LIGHTS.append(([gx + 1.6, 2, gz - 1.4], FLAME, 18, 0.8))
    lp = mesh("LampPosts", "Scenery")
    for z in (-75, -40, 40, 75):
        for side in (-1, 1):
            lamp_post(lp, side * 8, z)


# ---------------------------------------------------------------- write
def main():
    build_ground()
    build_entrance()
    build_plaza()
    build_crypt("Doghouse", -42.0, 4.0, 1, WARM, BONE_ICON, "THE DOGHOUSE  (H)")
    build_crypt("Wardrobe", 42.0, 4.0, -1, PURPLE, HAT_ICON, "WARDROBE  (H)")
    build_book()
    build_portal()
    for n in range(1, 9):
        build_plot(n)
    build_scenery()
    a = mesh("Anchor_A", "_Anchors")
    a.v(1).box(-0.5, -30.5, -0.5, 0.5, -29.5, 0.5, (255, 0, 255))
    b = mesh("Anchor_B", "_Anchors")
    b.v(1).box(39.5, -30.5, -0.5, 40.5, -29.5, 0.5, (255, 0, 255))

    built = []
    for mname, me in MESHES.items():
        quads = []
        for vox in me.vox.values():
            emit(vox, quads, me.skip_down)
        if me.glow is not None:
            quads = [(q, tuple(me.glow)) for q, _ in quads]
        if not quads:
            continue
        chunks = [quads[i:i + TRI_CAP // 2] for i in range(0, len(quads), TRI_CAP // 2)]
        for ci, ch in enumerate(chunks):
            built.append((mname if len(chunks) == 1 else f"{mname}_{ci + 1}", me, ch))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = sorted({col for _, _, qs in built for _, col in qs})
    index = {col: i for i, col in enumerate(colors)}
    cols, block = 16, 16
    rows = (len(colors) + cols - 1) // cols
    img = bpy.data.images.new("LobbyPalette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                o = (yy * cols * block + xx) * 4
                px[o:o + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("LobbyPalette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9

    colls = {}
    info = {}
    for name, me, quads in built:
        if me.coll not in colls:
            c = bpy.data.collections.new(me.coll)
            bpy.context.scene.collection.children.link(c)
            colls[me.coll] = c
        pts = [v for quad, _ in quads for v in quad]
        lo = [min(pt[a] for pt in pts) for a in range(3)]
        hi = [max(pt[a] for pt in pts) for a in range(3)]
        center = [(lo[a] + hi[a]) / 2 for a in range(3)]
        verts, faces, uvs = [], [], []
        vmap = {}
        for quad, col in quads:
            i = index[col]
            u = ((i % cols + 0.5) / cols, (i // cols + 0.5) / rows)
            f = []
            for v in quad:
                bv = (round(v[0] - center[0], 4), round(-(v[2] - center[2]), 4), round(v[1] - center[1], 4))
                kk = (bv, i)
                if kk not in vmap:
                    vmap[kk] = len(verts)
                    verts.append(bv)
                f.append(vmap[kk])
            faces.append(tuple(f))
            uvs.append(u)
        mesh_data = bpy.data.meshes.new(name)
        mesh_data.from_pydata(verts, [], faces)
        mesh_data.validate()
        uvl = mesh_data.uv_layers.new(name="UVMap")
        for f, u in zip(mesh_data.polygons, uvs):
            for li in f.loop_indices:
                uvl.data[li].uv = u
        mesh_data.materials.append(mat)
        mesh_data.update()
        ob = bpy.data.objects.new(name, mesh_data)
        ob.location = (center[0], -center[2], center[1])
        colls[me.coll].objects.link(ob)
        info[name] = {"center": [round(x, 4) for x in center], "size": [round(hi[a] - lo[a], 4) for a in range(3)],
                      "tris": len(faces) * 2, "coll": me.coll, "glow": list(me.glow) if me.glow else None}
    os.makedirs(os.path.join(ART, "blender"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "lobby.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "lobby.glb"), export_format="GLB", export_yup=True)
    out = {"meshes": info, "colliders": COLLIDERS, "lights": LIGHTS, "signs": SIGNS, "origin": [LX, 0, LZ]}
    with open(os.path.join(ART, "glb", "lobby.json"), "w") as fh:
        json.dump(out, fh, indent=1)
    here = os.path.dirname(os.path.abspath(__file__))
    lua = open(os.path.join(here, "lobby_place_template.lua"), encoding="utf8").read()
    lua = lua.replace("__JSON__", json.dumps(out, separators=(",", ":")))
    lua = lua.replace("[==[__MODULE__]==]", json.dumps(open(os.path.join(here, "LobbyArt_module.luau"), encoding="utf8").read(), ensure_ascii=True))
    with open(os.path.join(ART, "blender", "lobby_place_in_studio.lua"), "w", encoding="utf8") as fh:
        fh.write(lua)
    # the same script on one line (no comment lines) for pasting into the Studio command bar
    with open(os.path.join(ART, "blender", "lobby_place_in_studio_oneline.lua"), "w", encoding="utf8") as fh:
        fh.write(" ".join(ln.strip() for ln in lua.splitlines() if ln.strip() and not ln.strip().startswith("--")))
    tot = 0
    for k, x in sorted(info.items()):
        tot += x["tris"]
        print("MAKE", k, x["coll"], x["center"], x["size"], x["tris"])
    print("MAKE total tris", tot, "meshes", len(info), "colors", len(colors), "colliders", len(COLLIDERS), "lights", len(LIGHTS))


main()
