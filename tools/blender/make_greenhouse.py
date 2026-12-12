"""Map 3 "Overgrown Greenhouse" for Paranormal Pets: authored here in the same voxel engine and look as make_carnival.py
(imported from it): each object is a list of primitives voxelized at the object's cell size, 0.5 stud cells for the map
(2 for the ground, 0.25 for small things), 0.1 for the Gardener like the Lamplighter and the Ringmaster.
Run: blender --background --factory-startup --python tools/blender/make_greenhouse.py -- <projectDir>
Out (under <projectDir>/art):
  blender/greenhouse/greenhouse.blend, greenhouse_portal.blend, gardener.blend   one collection per area
  glb/greenhouse/greenhouse_a.glb (ground + building), greenhouse_b.glb (plants + props), greenhouse_portal.glb, gardener.glb
  glb/greenhouse/greenhouse.json   per mesh: root (G map / P portal / M monster), center + size in studs, tris, glow hex,
                                   limb (Gardener: the rig part it is welded to), vine (the vine wall model it belongs to)
Coordinates: Roblox studs, y up, ground top y = 0. Map: greenhouse x -60..60, z -50..50, door in the south wall (z = 50, x 4..12),
front garden z 50..104 with the cart. North = -Z. The layout (walls, hedges, beds, posts) is the same as the collision parts that
ServerStorage.GreenhouseArt builds (tools/blender/GreenhouseArt_module.luau): change one, change the other.
Portal: relative to the portal centre, faces -Z. Gardener: feet on y = 0, front = -Z, top of hat 9.8.
Place each MeshPart at CFrame.new(origin + center) * CFrame.Angles(0, math.pi, 0). Meshes named *_Glow_<hex> are Neon.
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402

import make_carnival as mc  # noqa: E402  (the engine; its main() only runs as a script)

ART = mc.ART
TRI_CAP = mc.TRI_CAP
hsh, tones, vary, darker = mc.hsh, mc.tones, mc.vary, mc.darker

# ---------------------------------------------------------------- palette
STONE = (92, 98, 110)
STONE2 = (74, 80, 92)
MOSS = (66, 100, 78)
SOIL = (70, 48, 36)
IRON = (36, 40, 44)
WOOD = (110, 78, 50)
BARK = (88, 64, 46)
GRASS = (38, 62, 46)
GRASS2 = (30, 52, 42)
LEAF = (52, 108, 62)
LEAF2 = (38, 86, 56)
LEAF3 = (72, 132, 76)
VINE = (44, 96, 70)
STRAW = (214, 186, 120)
DRESS = (88, 122, 100)
SKIN = (196, 220, 204)
APRON = (232, 226, 200)
CAN = (96, 150, 160)
PETALS = [(226, 130, 170), (232, 204, 120), (176, 140, 226), (232, 232, 240)]

G_PINK = (255, 130, 190)
G_YEL = (255, 220, 110)
G_LIL = (190, 140, 255)
G_WHITE = (240, 240, 255)
G_TEAL = (120, 240, 230)
G_WATER = (70, 200, 190)
G_EYE = (150, 255, 140)
G_BLOOMS = [G_PINK, G_YEL, G_LIL, G_WHITE, G_TEAL]


def S_brick(col, axis, moss=0.3):
    """Bricks 2 long, 1 high, every other row shifted; a tone per brick; moss creeping over the top row and in patches."""
    T = tones(col)

    def f(x, y, z, r, lo, hi):
        along = x if axis == "x" else z
        row = math.floor(y)
        b = math.floor((along + (row % 2)) / 2.0)
        if moss and (y > hi[1] - 0.5 and hsh(b, row, 3) < moss * 1.6 or mc.value_noise(along, y * 3, 5, 9) < moss * 0.6):
            return MOSS if r > 0.2 else tones(MOSS)[2]
        t = hsh(b, row, 11)
        return T[0] if t < 0.2 else (T[2] if t < 0.45 else T[1])
    return f


def S_leaf(seed, flowers=0.012):
    """Leafy: clumps of three greens, a little speckle, now and then a petal."""
    def f(x, y, z, r, lo, hi):
        if r > 1 - flowers:
            return PETALS[int(hsh(seed, int(x * 2), int(z * 2)) * 3.99)]
        n = hsh(seed, math.floor(x / 1.5), math.floor(y / 1.5), math.floor(z / 1.5))
        col = LEAF if n < 0.45 else (LEAF2 if n < 0.75 else LEAF3)
        if y - lo[1] < 0.5:
            col = LEAF2
        return vary(col, r, 0.06, 0.14)
    return f


def S_vine(seed, axis):
    """Twisting vine stems: diagonal bands of two greens, lighter knots, a few petals."""
    def f(x, y, z, r, lo, hi):
        along = x if axis == "x" else z
        if r > 0.985:
            return PETALS[int(hsh(seed, int(along * 2), int(y * 2)) * 3.99)]
        k = math.floor(along + y * 0.5 + math.sin(y * 0.9 + seed) * 0.8)
        col = VINE if k % 2 == 0 else LEAF2
        if hsh(seed, k, math.floor(y / 2)) < 0.18:
            col = LEAF3
        return vary(col, r, 0.05, 0.12)
    return f


def S_bark(x, y, z, r, lo, hi):
    k = math.floor((x + z) / 0.5 + math.sin(y * 0.4) * 1.2)
    col = BARK if k % 3 else darker(BARK, 0.72)
    return tones(col)[0] if r < 0.06 else col


IRONS = mc.S_rust_block(IRON)

# ---------------------------------------------------------------- objects
OBJS = []


def new(name, section, v, **kw):
    o = mc.Obj(name, section, v, **kw)
    OBJS.append(o)
    return o


BLOCKED = []  # x0, z0, x1, z1: footprints the loose decorations must stay off


def blocked(x, z, pad=1.0):
    return any(x0 - pad <= x <= x1 + pad and z0 - pad <= z <= z1 + pad for x0, z0, x1, z1 in BLOCKED)


def runs(a, b, gaps):
    at = a
    for g0, g1 in sorted(gaps):
        if g0 > at:
            yield at, g0
        at = max(at, g1)
    if at < b:
        yield at, b


def bloom(o, x, y, z, seed, s=0.5):
    col = G_BLOOMS[int(hsh(seed, 77) * 4.99)]
    o.box((x - s / 2, y, z - s / 2), (x + s / 2, y + s, z + s / 2), col, "glow")


# ----- ground: the dark lawn, the greenhouse's stone floor, the garden path (2 stud cells like the carnival's ground)
def ground_shade(x, y, z, r, lo, hi):
    if abs(x) <= 60 and abs(z) <= 50:
        t = hsh(math.floor(x / 4), math.floor(z / 4), 5)
        n = mc.value_noise(x, z, 12, 4)
        if n < 0.3:
            return MOSS if t > 0.3 else tones(MOSS)[2]
        return STONE2 if t < 0.55 else (STONE if t < 0.8 else tones(STONE2)[2])
    if 4 <= x <= 12 and 50 <= z <= 104:
        t = hsh(math.floor(x / 2), math.floor(z / 2), 7)
        return STONE if t < 0.5 else (tones(STONE)[0] if t < 0.65 else STONE2)
    n = mc.value_noise(x, z, 16, 3)
    if abs(x) > 80 or z < -70 or z > 120:  # far lawn: big calm patches
        return GRASS2 if n < 0.5 else GRASS
    if n < 0.3:
        return tones(GRASS2)[2] if r > 0.25 else GRASS2
    if n < 0.58:
        return GRASS2
    return GRASS if r > 0.1 else tones(GRASS)[0]


def build_ground():
    g = new("Ground", "Grounds", 2.0, skip_down=True)
    g.box((-160, -2, -150), (160, 0, 180), GRASS, ground_shade)


# ----- outer walls: low mossy brick wall, rusty iron posts and bars above it (the glass panes stay Roblox parts), the door frame
def build_walls():
    w = new("Walls", "Walls", 0.5)
    for axis, fixed, a, b, gaps in (("x", 50, -60, 60, [(4, 12)]), ("x", -50, -60, 60, []), ("z", -60, -50, 50, []), ("z", 60, -50, 50, [])):
        def bx(s0, s1, y0, y1, half, col, shade):
            if axis == "x":
                w.box((s0, y0, fixed - half), (s1, y1, fixed + half), col, shade)
            else:
                w.box((fixed - half, y0, s0), (fixed + half, y1, s1), col, shade)
        for s0, s1 in runs(a, b, gaps):
            bx(s0, s1, 0, 3, 1.0, STONE, S_brick(STONE, axis))
            bx(s0, s1, 3, 3.5, 0.5, IRON, IRONS)  # sill
            bx(s0, s1, 9.5, 10, 0.25, IRON, IRONS)  # middle bar
            bx(s0, s1, 16, 17, 0.5, IRON, IRONS)  # top rail
            at = s0
            while at <= s1:
                bx(at - 0.5, at + 0.5, 3, 16, 0.5, IRON, IRONS)
                if at + 4 < s1:
                    bx(at + 3.75, at + 4.25, 10, 16, 0.25, IRON, IRONS)  # a thin glazing bar in the top half of each pane
                at += 8
    for x in (3, 12):  # door frame
        w.box((x, 0, 49), (x + 1, 12, 51), IRON, IRONS)
    w.box((3, 12, 49), (13, 13.5, 51), IRON, IRONS)
    w.cyl((8, 13.5, 50), 5, 49.5, 50.5, IRON, IRONS, axis="z", rin=4.5, ang=(0, 180))  # fan arch over the door
    for a in (45, 90, 135):
        ra = math.radians(a)
        w.seg((8, 13.5, 50), (8 + 4.6 * math.cos(ra), 13.5 + 4.6 * math.sin(ra), 50), 0.25, IRON, "flat")
    # ivy climbing the low wall here and there
    rng = random.Random(31)
    for n in range(46):
        side = n % 4
        t = rng.uniform(-56, 56) if side < 2 else rng.uniform(-46, 46)
        s = rng.uniform(1.2, 2.4)
        h = rng.uniform(1.5, 5.5)
        if side == 0 and 0 <= t <= 16:
            continue
        c = {0: (t, h, 50), 1: (t, h, -50), 2: (-60, h, t), 3: (60, h, t)}[side]
        r = (s, s * 0.9, 1.4) if side < 2 else (1.4, s * 0.9, s)
        w.ell(c, r, LEAF, S_leaf(40 + n))


# ----- the roof: open iron ribs and purlins, hanging vines with glowing buds
def build_roof():
    r = new("Roof", "Roof", 0.5)
    for x in range(-60, 61, 12):
        for sz in (1, -1):
            r.seg((x, 16.5, sz * 50), (x, 26, 0), 0.45, IRON, IRONS)
    r.seg((-60, 26, 0), (60, 26, 0), 0.55, IRON, IRONS)
    for sz in (1, -1):
        r.seg((-60, 21.25, sz * 25), (60, 21.25, sz * 25), 0.3, IRON, IRONS)
    v = new("RoofVines", "Roof", 0.5)
    rng = random.Random(7)
    for n in range(34):
        x, z = rng.randint(-58, 58) + 0.25, rng.randint(-48, 48) + 0.25
        top = 26 - abs(z) * 0.19
        ln = rng.randint(2, 7)
        v.box((x - 0.25, top - ln, z - 0.25), (x + 0.25, top + 0.5, z + 0.25), VINE, S_vine(n, "x"))
        for k in range(ln // 2):
            y = top - 1 - k * 2 - rng.random()
            dx, dz = rng.choice(((0.5, 0), (-0.5, 0), (0, 0.5), (0, -0.5)))
            v.box((x - 0.25 + dx, y, z - 0.25 + dz), (x + 0.25 + dx, y + 0.5, z + 0.25 + dz), LEAF3, "speck")
        v.ell((x, top - ln, z), (0.8, 0.8, 0.8), LEAF, S_leaf(n, 0))
        if rng.random() < 0.5:
            bloom(v, x, top - ln - 1.25, z, n)


# ----- hedges: a brick planter with a clipped, lumpy hedge on it
def hedge(o, fl, axis, fixed, a, b, gaps, seed):
    rng = random.Random(seed)
    for s0, s1 in runs(a, b, gaps):
        def bx(t0, t1, y0, y1, half, col, shade):
            if axis == "x":
                o.box((t0, y0, fixed - half), (t1, y1, fixed + half), col, shade)
            else:
                o.box((fixed - half, y0, t0), (fixed + half, y1, t1), col, shade)
        BLOCKED.append((s0, fixed - 1.5, s1, fixed + 1.5) if axis == "x" else (fixed - 1.5, s0, fixed + 1.5, s1))
        bx(s0, s1, 0, 1.5, 1.5, STONE2, S_brick(STONE2, axis, 0.2))
        bx(s0, s1, 1.5, 2, 1.5, STONE, "speck")
        bx(s0, s1, 2, 6, 1.0, LEAF, S_leaf(seed))
        t = s0 + 2
        while t <= s1 - 2:
            h = rng.uniform(0.2, 1.6)
            c = (t, 5.6 + h * 0.4, fixed) if axis == "x" else (fixed, 5.6 + h * 0.4, t)
            rr = (2.2, 1.0 + h, 1.45) if axis == "x" else (1.45, 1.0 + h, 2.2)
            o.ell(c, rr, LEAF, S_leaf(seed + 1))
            if rng.random() < 0.6:  # a side bulge
                y = rng.uniform(3.2, 4.6)
                o.ell((t + 1.2, y, fixed) if axis == "x" else (fixed, y, t + 1.2), (1.7, 1.3, 1.45) if axis == "x" else (1.45, 1.3, 1.7),
                      LEAF, S_leaf(seed + 2))
            if rng.random() < 0.4:
                bloom(fl, c[0], c[1] + rr[1] - 0.25, c[2], seed * 31 + int(t))
            t += rng.choice((2.5, 3.0, 3.5))


HEDGES = [
    ("z", -20, -50, 50, [(20, 28), (-30, -22)]), ("z", 20, -50, 50, [(20, 28), (-30, -22)]),
    ("x", 0, -60, 60, [(-44, -36), (-12, -4), (36, 44)]),
    ("x", 38, -60, -48, [(-57, -51)]), ("z", -48, 38, 50, []),
    ("x", 38, 48, 60, [(51, 57)]), ("z", 48, 38, 50, []),
    ("x", -38, -60, -48, [(-57, -51)]), ("z", -48, -50, -38, []),
    ("x", -38, 48, 60, [(51, 57)]), ("z", 48, -50, -38, []),
    ("z", 2, -50, -38, []), ("z", 14, -50, -38, []), ("x", -38, 2, 14, [(5, 11)]),
]
VINES = [("Vine_WestDoor", "x", 0, -44, -36), ("Vine_NookSW", "x", 38, -57, -51), ("Vine_NookSE", "x", 38, 51, 57),
         ("Vine_NookNW", "x", -38, -57, -51), ("Vine_NookNE", "x", -38, 51, 57), ("Vine_NookN", "x", -38, 5, 11)]


def build_hedges(fl):
    for n, (axis, fixed, a, b, gaps) in enumerate(HEDGES):
        o = new("Hedge_%02d" % (n + 1), "Hedges", 0.5)
        hedge(o, fl, axis, fixed, a, b, gaps, 60 + n)


# ----- vine walls: one mesh each (they shrink into the floor near a lantern, so each is its own piece)
def build_vines():
    for n, (name, axis, fixed, a, b) in enumerate(VINES):
        o = new(name, "Vines", 0.5, meta={"vine": name})
        o.box((a, 0, fixed - 1), (b, 7, fixed + 1), VINE, S_vine(n + 3, axis))
        rng = random.Random(90 + n)
        t = a + 1
        while t <= b - 1:
            o.ell((t, 7 + rng.uniform(-0.2, 0.5), fixed), (1.0, 0.9, 1.0), LEAF, S_leaf(n + 20, 0.03))
            t += 1.5
        for k in range(5):  # thick stems across the front and back
            y0 = rng.uniform(0.5, 5.5)
            for sz in (-1, 1):
                o.seg((a + 0.3, y0, fixed + sz * 1.0), (b - 0.3, y0 + rng.uniform(-1.5, 1.5), fixed + sz * 1.0), 0.3, LEAF2, "speck")


# ----- planting beds
BEDS = [(-16, -10, 34, 46), (14, 18, 6, 16), (-46, -28, 12, 16), (-46, -28, 30, 34), (28, 46, 12, 16), (28, 46, 30, 34),
        (28, 46, -16, -12), (38, 44, -46, -34), (-46, -28, -16, -12), (-44, -38, -46, -34), (6, 16, -16, -10)]


def build_beds(fl):
    o = new("Beds", "Beds", 0.5)
    p = new("BedPlants", "Beds", 0.25)
    for n, (x0, x1, z0, z1) in enumerate(BEDS):
        BLOCKED.append((x0, z0, x1, z1))
        long_axis = "x" if x1 - x0 >= z1 - z0 else "z"
        o.box((x0, 0, z0), (x1, 1.5, z1), STONE, S_brick(STONE, long_axis, 0.25))
        o.box((x0 + 0.5, 1.0, z0 + 0.5), (x1 - 0.5, 2.0, z1 - 0.5), SOIL, "speck")
        rng = random.Random(200 + n)
        x = x0 + 1.25
        while x < x1 - 1:
            z = z0 + 1.25
            while z < z1 - 1:
                k = rng.random()
                if k < 0.3:  # a tall flower: stem, two leaves, a glowing head
                    h = rng.choice((1.5, 2.0, 2.5, 3.0))
                    p.box((x - 0.125, 2, z - 0.125), (x + 0.125, 2 + h, z + 0.125), LEAF2, "flat")
                    p.box((x + 0.125, 2 + h * 0.4, z - 0.125), (x + 0.625, 2.25 + h * 0.4, z + 0.125), LEAF3, "flat")
                    p.box((x - 0.625, 2 + h * 0.6, z - 0.125), (x - 0.125, 2.25 + h * 0.6, z + 0.125), LEAF3, "flat")
                    bloom(fl, x, 2 + h, z, n * 100 + int(x * 7 + z))
                elif k < 0.55:  # a round bush
                    s = rng.uniform(0.7, 1.0)
                    p.ell((x, 2 + s * 0.8, z), (s, s, s), LEAF, S_leaf(n))
                elif k < 0.72:  # a cabbage
                    p.ell((x, 2.3, z), (0.9, 0.5, 0.9), LEAF3, "speck")
                    p.ell((x, 2.6, z), (0.45, 0.35, 0.45), tones(LEAF3)[0], "flat")
                elif k < 0.8:  # a bean pole
                    p.box((x - 0.125, 2, z - 0.125), (x + 0.125, 5, z + 0.125), WOOD, "flat")
                    for y in (2.75, 3.5, 4.25):
                        p.ell((x, y, z), (0.45, 0.3, 0.45), LEAF, S_leaf(n + 5, 0.06))
                z += 2
            x += 2


# ----- the pond, the old tree, lantern posts, mushrooms
def build_props(fl):
    pd = new("Pond", "Props", 0.5)
    BLOCKED.append((-5, 20, 5, 30))
    pd.box((-5, 0, 20), (5, 1, 30), STONE, S_brick(STONE, "x", 0.35))
    pd.box((-5, 1, 20), (5, 1.5, 30), STONE2, "speck")
    pd.carve((-4, 0.5, 21), (4, 1.5, 29))
    pd.box((-4, 0.5, 21), (4, 1.0, 29), G_WATER, "glow")
    pd.box((-2.5, 1.0, 22.5), (-0.5, 1.5, 24.5), LEAF3, "speck")
    pd.carve((-1.5, 1.0, 22.5), (-1.0, 1.5, 23.5))
    pd.box((1, 1.0, 26), (3, 1.5, 28), LEAF, "speck")
    pd.box((-3.5, 1.0, 26.5), (-2.5, 1.5, 27.5), LEAF3, "flat")
    for x, z, h in ((3.25, 21.75, 3.5), (3.75, 22.25, 2.5), (-3.75, 28.25, 3.0), (2.75, 22.25, 2.0)):  # reeds
        pd.box((x - 0.25, 1.0, z - 0.25), (x + 0.25, 1.0 + h, z + 0.25), LEAF2, "flat")
        pd.box((x - 0.25, 0.5 + h, z - 0.25), (x + 0.25, 1.0 + h, z + 0.25), BARK, "flat")
    bloom(fl, 2, 1.5, 27, 5)

    t = new("Tree", "Props", 0.5)
    BLOCKED.append((-16, -46, -8, -38))
    t.cyl((-12, 0, -42), 2.0, 0, 25, BARK, S_bark)
    rng = random.Random(12)
    for k in range(6):
        a = k * math.pi / 3 + 0.4
        t.seg((-12, 2.0, -42), (-12 + math.cos(a) * 4.6, 0.3, -42 + math.sin(a) * 4.6), 0.9, BARK, S_bark)
    tips = []
    for k in range(6):
        a = k * math.pi / 3 + rng.uniform(-0.3, 0.3)
        y0 = rng.uniform(17, 23)
        e = (-12 + math.cos(a) * rng.uniform(5, 8), y0 + rng.uniform(3, 6), -42 + math.sin(a) * rng.uniform(4, 7))
        t.seg((-12, y0, -42), e, 0.8, BARK, S_bark)
        tips.append(e)
    c = new("TreeLeaves", "Props", 0.5)
    for n, e in enumerate(tips + [(-12, 30, -42), (-14, 27, -45), (-9, 28, -40)]):
        s = rng.uniform(4.0, 5.5)
        c.ell((e[0], e[1] + 1, e[2]), (s, s * 0.75, s), LEAF, S_leaf(300 + n, 0.006))
        if n % 2 == 0:
            bloom(fl, e[0] + s * 0.5, e[1] - s * 0.6, e[2], 300 + n)

    lp = new("LanternPosts", "Props", 0.5)
    ch = new("LanternChains", "Props", 0.25)
    for x, z in ((14, 42), (40, -25), (-40, -22), (-34, 22)):
        BLOCKED.append((x - 0.5, z - 1, x + 2.5, z + 1))
        lp.box((x + 1, 0, z - 0.75), (x + 2.5, 0.5, z + 0.75), STONE2, "speck")
        lp.box((x + 1.5, 0, z - 0.25), (x + 2, 7.5, z + 0.25), IRON, IRONS)
        lp.box((x - 0.5, 6.5, z - 0.25), (x + 2, 7, z + 0.25), IRON, IRONS)
        lp.box((x + 1.25, 7.5, z - 0.5), (x + 2.25, 8, z + 0.5), IRON, "flat")
        ch.box((x - 0.125, 3.5, z - 0.125), (x + 0.125, 6.5, z + 0.125), IRON, "flat")
        ch.seg((x + 1.5, 5.25, z), (x + 0.5, 6.5, z), 0.13, IRON, "flat")

    m = new("Mushrooms", "Props", 0.25)
    rng = random.Random(5)
    made = 0
    while made < 30:
        x, z = rng.randint(-57, 56) + 0.5, rng.randint(-47, 46) + 0.5
        if blocked(x, z, 0.5):
            continue
        near = blocked(x, z, 2.5) or abs(x) > 56 or abs(z) > 46
        doorway = any(abs(x - gx) < 6 and abs(z - gz) < 6 for gx, gz in ((-20, 24), (-20, -26), (20, 24), (20, -26), (-40, 0), (-8, 0),
                                                                          (40, 0), (-54, 38), (54, 38), (-54, -38), (54, -38), (8, -38), (8, 50)))
        if not near or doorway:
            continue  # mushrooms grow at the foot of things, never in a path or a doorway
        made += 1
        for k in range(rng.choice((1, 2, 3))):
            mx, mz = x + (k % 2) * 0.75, z + (k // 2) * 0.75 - (k % 2) * 0.25
            h = 0.5 + 0.25 * ((made + k) % 3)
            m.box((mx - 0.125, 0, mz - 0.125), (mx + 0.125, h, mz + 0.125), (230, 230, 220), "flat")
            m.box((mx - 0.375, h, mz - 0.375), (mx + 0.375, h + 0.25, mz + 0.375), G_TEAL, "glow")
            m.box((mx - 0.125, h + 0.25, mz - 0.125), (mx + 0.125, h + 0.5, mz + 0.125), G_TEAL, "glow")


# ----- the front garden: iron fence, the gate, the garden cart, bushes
def build_garden(fl):
    f = new("Fence", "Garden", 0.5)

    def line(axis, fixed, a, b, skip=None):
        def bx(t0, t1, y0, y1, half=0.25):
            if axis == "x":
                f.box((t0, y0, fixed - half), (t1, y1, fixed + half), IRON, IRONS)
            else:
                f.box((fixed - half, y0, t0), (fixed + half, y1, t1), IRON, IRONS)
        for s0, s1 in runs(a, b, [skip] if skip else []):
            bx(s0, s1, 1, 1.5)
            bx(s0, s1, 4, 4.5)
            t = s0
            while t <= s1:
                tall = int(t - a) % 8 == 0
                bx(t - 0.25, t + 0.25, 0, 6.5 if tall else 5.5)
                if tall:
                    bx(t - 0.5, t + 0.5, 0, 1, 0.5)
                    bx(t - 0.5, t + 0.5, 6.5, 7, 0.5)
                t += 2
    line("z", -16, 51, 104)
    line("z", 32, 51, 104)
    line("x", 104, -16, 32, (2, 14))
    g = new("Gate", "Garden", 0.5)
    for x in (2, 12):
        g.box((x, 0, 103), (x + 2, 9, 105), STONE, S_brick(STONE, "x", 0.3))
        g.box((x - 0.5, 9, 102.5), (x + 2.5, 9.5, 105.5), STONE2, "speck")
        g.ell((x + 1, 10.25, 104), (0.9, 0.9, 0.9), STONE, "speck")
    g.cyl((8, 9, 104), 5.0, 103.75, 104.25, IRON, IRONS, axis="z", rin=4.5, ang=(0, 180))
    for x in range(4, 13):  # the closed gate: bars under a curved top
        top = 6.0 + math.sqrt(max(0.0, 16 - (x - 8) ** 2)) * 0.5
        g.box((x - 0.25, 0, 103.75), (x + 0.25, top, 104.25), IRON, IRONS)
    g.box((4, 1, 103.75), (12, 1.5, 104.25), IRON, IRONS)
    g.box((4, 5, 103.75), (12, 5.5, 104.25), IRON, IRONS)
    g.ell((2.5, 7.5, 103), (1.6, 1.8, 1.0), LEAF, S_leaf(71))
    g.ell((13.5, 3, 105), (1.5, 2.2, 1.0), LEAF, S_leaf(72))

    c = new("Cart", "Garden", 0.25)
    c.box((4, 1.5, 95), (12, 2, 101), WOOD, mc.S_plank(WOOD, "x"))
    for lo, hi in (((4, 2, 100.5), (12, 3.5, 101)), ((4, 2, 95), (4.5, 3.5, 101)), ((11.5, 2, 95), (12, 3.5, 101))):
        c.box(lo, hi, mc.WOOD, mc.S_crate(mc.WOOD))
    c.box((4.75, 2, 95.5), (11.25, 2.25, 100.25), (190, 90, 110), mc.S_stripe((190, 90, 110), APRON, 1.0, "x"))
    c.ell((10, 2.5, 99), (1.0, 0.4, 0.8), APRON, "speck")  # a pillow
    for x0 in (3.5, 12):
        for z in (96, 100):
            c.cyl((0, 1, z), 1.0, x0, x0 + 0.5, IRON, "flat", axis="x", rin=0.75)
            c.cyl((0, 1, z), 0.75, x0 + 0.125, x0 + 0.375, mc.WOOD_DK, "flat", axis="x")
            c.cyl((0, 1, z), 0.3, x0 - 0.125, x0 + 0.625, IRON, "flat", axis="x")
    c.box((7.75, 1.5, 91), (8.25, 1.75, 95), mc.WOOD_DK, "flat")
    c.box((6.5, 1.5, 90.75), (9.5, 1.75, 91.25), mc.WOOD_DK, "flat")

    b = new("Bushes", "Garden", 0.5)
    rng = random.Random(14)
    made = 0
    while made < 16:
        x, z = rng.randint(-13, 29), rng.randint(54, 101)
        if 0 <= x <= 16:
            continue
        made += 1
        s = rng.uniform(1.3, 2.2)
        h = rng.uniform(1.0, 1.8)
        b.ell((x, h * 0.7, z), (s, h, s), LEAF, S_leaf(400 + made))
        if rng.random() < 0.5:
            b.ell((x + s * 0.6, h * 0.5, z + 0.5), (s * 0.7, h * 0.7, s * 0.7), LEAF, S_leaf(430 + made))
        if rng.random() < 0.6:
            bloom(fl, x, h * 1.7 - 0.25, z, 400 + made)


def build_map():
    fl = new("Blooms", "Blooms", 0.5)
    build_ground()
    build_walls()
    build_roof()
    build_hedges(fl)
    build_vines()
    build_beds(fl)
    build_props(fl)
    build_garden(fl)


# ----- the lobby portal: a mossy stone doorway under a little iron gable, ivy, a green swirl
def build_portal():
    a = new("GHPortal_Arch", "Portal", 0.5)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 9, sx * 13))
        a.box((x0, 0, -2), (x1, 1, 2), STONE2, "speck")
        p0, p1 = sorted((sx * 9.5, sx * 12.5))
        a.box((p0, 1, -1.5), (p1, 23, 1.5), STONE, S_brick(STONE, "x", 0.35))
    a.box((-13.5, 23, -2), (13.5, 26, 2), STONE2, S_brick(STONE2, "x", 0.4))
    a.box((-14, 26, -2), (14, 26.5, 2), STONE, "speck")
    for sx in (-1, 1):  # the gable: iron ribs like the greenhouse roof
        a.seg((sx * 13.5, 26.5, 0), (0, 32, 0), 0.45, IRON, IRONS)
        a.seg((sx * 6.75, 26.5, 0), (sx * 6.75, 29.25, 0), 0.3, IRON, IRONS)
    a.seg((0, 26.5, 0), (0, 32, 0), 0.3, IRON, IRONS)
    a.ell((0, 32.6, 0), (0.8, 0.8, 0.8), IRON, "flat")
    st = new("GHPortal_Step", "Portal", 0.25)
    st.box((-11, 0, -5), (11, 0.25, -1), STONE2, S_brick(STONE2, "x", 0.3))
    iv = new("GHPortal_Ivy", "Portal", 0.5)
    fl = new("GHPortal_Blooms", "Portal", 0.5)
    rng = random.Random(21)
    for n in range(40):
        side = -1 if rng.random() < 0.5 else 1
        if rng.random() < 0.6:
            x, y = side * rng.uniform(9.5, 12.5), rng.uniform(1, 24)
        else:
            x, y = rng.uniform(-13, 13), rng.uniform(23.5, 26)
        z = -1.75 if rng.random() < 0.6 else 1.75
        s = rng.uniform(1.0, 2.0)
        iv.ell((x, y, z), (s, s * rng.uniform(0.8, 1.2), 0.9), LEAF, S_leaf(500 + n, 0.02))
        if rng.random() < 0.3:
            bloom(fl, x, y + 0.25, z + (-0.9 if z < 0 else 0.6), 500 + n)
    for n in range(9):  # strands hanging from the lintel, clear of the doorway's middle
        x = rng.choice((-1, 1)) * rng.uniform(6.5, 9.0)
        x = math.floor(x * 2) / 2 + 0.25
        ln = rng.randint(2, 6)
        iv.box((x - 0.25, 23 - ln, -1.75), (x + 0.25, 23, -1.25), VINE, S_vine(n, "x"))
        if n % 3 == 0:
            bloom(fl, x, 23 - ln - 0.5, -1.5, 540 + n)
    sw = new("GHPortal_Swirl", "Portal", 0.5)
    v = 0.5
    for i in range(int(-9 / v), int(9 / v)):
        for j in range(int(1 / v), int(21 / v)):
            x, y = (i + 0.5) * v, (j + 0.5) * v
            dx, dy = x, y - 11
            r = math.hypot(dx / 9, dy / 10)
            if r > 1.0:
                continue
            arm = ((math.atan2(dy, dx) + r * 5.5) % (2 * math.pi / 3)) / (2 * math.pi / 3)
            if arm < 0.28 or r > 0.93:
                sw.box((x - 0.24, y - 0.24, -0.99), (x + 0.24, y + 0.24, -0.51), G_EYE, "glow")


# ----- the Gardener: a tall thin lady in a wide straw hat with a watering can (0.1 cells, one mesh per limb)
def build_gardener():
    def limb(name):
        return new("Gardener_" + name, "Gardener", 0.1, meta={"limb": name})
    stocking, boot = (52, 60, 56), (40, 44, 40)
    for sx, nm in ((-1, "Art_LegL"), (1, "Art_LegR")):
        o = limb(nm)
        o.box((sx * 0.65 - 0.4, 0.7, -0.4), (sx * 0.65 + 0.4, 3.0, 0.4), stocking, mc.S_stripe(stocking, darker(stocking, 0.8), 0.3, "y"))
        o.box((sx * 0.65 - 0.5, 0, -1.0), (sx * 0.65 + 0.5, 0.8, 0.5), boot, "auto")
        o.box((sx * 0.65 - 0.55, 0, -1.05), (sx * 0.65 + 0.55, 0.2, 0.55), darker(boot, 0.7), "flat")
        o.box((sx * 0.65 - 0.5, 0.8, -0.5), (sx * 0.65 + 0.5, 1.0, 0.5), MOSS, "flat")
    t = limb("Art_Torso")
    dk = darker(DRESS, 0.8)
    t.cone(0, 0, 1.6, 3.6, 1.7, 1.25, DRESS, mc.S_ang(DRESS, dk, 0, 0, 14))
    t.cyl((0, 1.6, 0), 1.75, 1.6, 1.8, APRON, "flat")  # petticoat hem
    t.box((-1.3, 3.4, -0.8), (1.3, 6.3, 0.8), DRESS, "auto")
    t.box((-1.35, 3.4, -0.85), (1.35, 3.7, 0.85), dk, "flat")  # waist band
    for sx in (-1, 1):
        t.ell((sx * 1.35, 6.0, 0), (0.65, 0.6, 0.75), DRESS, "speck")  # puffed shoulders
    t.box((-0.5, 6.1, -0.6), (0.5, 6.5, 0.6), SKIN, "flat")  # neck
    t.box((-0.8, 5.9, -0.9), (0.8, 6.2, -0.7), APRON, "flat")  # collar
    t.box((-0.9, 3.7, -0.92), (0.9, 5.6, -0.8), APRON, "speck")  # apron bib
    for k in range(9):  # apron skirt follows the dress
        y = 1.8 + k * 0.2
        r = 1.7 - (y - 1.6) * 0.225
        t.box((-0.85, y, -r - 0.1), (0.85, y + 0.2, -r + 0.15), APRON, "speck")
    t.box((-0.5, 2.6, -1.72), (0.5, 3.3, -1.45), (200, 190, 160), "flat")  # pocket
    t.box((-0.2, 3.2, -1.78), (0.0, 3.6, -1.6), LEAF3, "flat")  # a sprig in the pocket
    for sx in (-1, 1):
        t.box((sx * 0.7 - 0.1, 5.6, -0.9), (sx * 0.7 + 0.1, 6.3, -0.75), APRON, "flat")  # apron straps
    for k in range(14):  # a vine winding up her back and over the left shoulder
        y = 3.4 + k * 0.22
        x = math.sin(k * 0.8) * 0.5
        t.box((x - 0.15, y, 0.8), (x + 0.15, y + 0.25, 1.05), LEAF2 if k % 2 else LEAF3, "flat")
    t.ell((-1.0, 6.55, 0), (0.6, 0.3, 0.55), LEAF, S_leaf(1, 0))
    t.box((-1.3, 6.8, -0.3), (-0.8, 7.2, 0.2), G_PINK, "glow")
    h = limb("Art_Head")
    h.box((-1, 6.4, -1), (1, 8.4, 1), SKIN, "auto")
    h.box((-1.1, 7.5, -0.3), (1.1, 8.5, 1.15), (170, 176, 180), "speck")  # grey hair
    h.ell((0, 7.4, 1.2), (0.6, 0.6, 0.5), (170, 176, 180), "speck")  # bun
    for sx in (-1, 1):
        h.box((sx * 0.5 - 0.2, 7.3, -1.1), (sx * 0.5 + 0.2, 7.8, -0.9), G_EYE, "glow")
        h.box((sx * 0.5 - 0.3, 7.9, -1.1), (sx * 0.5 + 0.3, 8.0, -1.0), (120, 130, 126), "flat")  # brows
        h.box((sx * 0.75 - 0.15, 6.9, -1.1), (sx * 0.75 + 0.15, 7.1, -1.0), (214, 200, 204), "flat")  # cheeks
    h.box((-0.1, 7.0, -1.2), (0.1, 7.3, -1.0), darker(SKIN, 0.88), "flat")  # nose
    h.box((-0.4, 6.7, -1.1), (0.4, 6.8, -1.0), (90, 110, 100), "flat")  # mouth
    for x in (-0.3, 0.0, 0.3):
        h.box((x - 0.05, 6.6, -1.1), (x + 0.05, 6.9, -1.0), (90, 110, 100), "flat")  # stitches
    straw2 = darker(STRAW, 0.82)
    h.cyl((0, 8.4, 0), 2.4, 8.4, 8.6, STRAW, mc.S_ang(STRAW, straw2, 0, 0, 24))
    h.cyl((0, 8.2, 0), 2.5, 8.2, 8.4, STRAW, mc.S_ang(straw2, STRAW, 0, 0, 24), rin=2.1)  # drooping rim
    h.cyl((0, 8.6, 0), 1.2, 8.6, 9.7, STRAW, mc.S_stripe(STRAW, straw2, 0.2, "y"))
    h.cyl((0, 9.7, 0), 1.0, 9.7, 9.8, straw2, "flat")
    h.cyl((0, 8.6, 0), 1.26, 8.6, 8.95, LEAF, "speck")  # hat band
    h.box((0.6, 8.95, -1.5), (1.2, 9.5, -1.15), G_YEL, "glow")
    h.box((0.3, 8.7, -1.45), (0.6, 9.0, -1.2), LEAF3, "flat")
    al = limb("Art_ArmL")
    ar = limb("Art_ArmR")
    for o, sx in ((al, -1), (ar, 1)):
        x0, x1 = sorted((sx * 1.3, sx * 2.2))
        o.box((x0, 3.5, -0.45), (x1, 6.3, 0.45), DRESS, "auto")
        o.box((x0 - 0.05, 3.4, -0.5), (x1 + 0.05, 3.7, 0.5), APRON, "flat")  # cuff
        o.box((x0 + 0.1, 2.8, -0.35), (x1 - 0.1, 3.4, 0.35), SKIN, "speck")  # hand
    al.cyl((-1.75, 0, 0), 0.75, 1.4, 2.7, CAN, mc.S_stripe(CAN, darker(CAN, 0.82), 0.45, "y"))
    al.cyl((-1.75, 0, 0), 0.8, 2.5, 2.7, darker(CAN, 0.7), "flat", rin=0.6)
    al.seg((-1.75, 1.9, -0.7), (-1.75, 2.7, -1.7), 0.14, CAN, "flat")
    al.box((-2.0, 2.55, -1.9), (-1.5, 2.9, -1.7), darker(CAN, 0.7), "flat")  # rose


# ---------------------------------------------------------------- export
def mesh_all(objs, seed0):
    meshes = []
    for n, o in enumerate(objs):
        grid = mc.voxelize(o, n + seed0)
        plain = {k for k, (pp, _) in grid.items() if not pp}
        by_part = {}
        for key, (part, col) in grid.items():
            by_part.setdefault(part, {})[key] = col
        for part in sorted(by_part):
            cells = by_part[part]
            full = set(cells) if part else plain
            quads = mc.emit(cells, full, o.v, o.skip_down)
            base = o.name + ("_" + part if part else "")
            if len(quads) * 2 <= TRI_CAP:
                meshes.append((base, o, part, quads))
                continue
            ax = max((0, 2), key=lambda a: max(k[a] for k in cells) - min(k[a] for k in cells))
            ks = sorted({k[ax] for k in cells})
            nch = 2
            while True:
                bounds = [ks[int(len(ks) * c / nch)] for c in range(nch)] + [ks[-1] + 1]
                chunks = [mc.emit({k: col for k, col in cells.items() if bounds[c] <= k[ax] < bounds[c + 1]}, full, o.v, o.skip_down)
                          for c in range(nch)]
                if all(len(q) * 2 <= TRI_CAP for q in chunks):
                    break
                nch += 1
            for c, q in enumerate(chunks):
                if q:
                    meshes.append((f"{base}_{c + 1}", o, part, q))
        print("BUILT", o.name, len(grid), "cells")
    return meshes


def export(meshes, root, blend, glbs):
    """glbs: [(file name, set of sections or None for all)]. Returns the json entries."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = sorted({col for _, _, part, qs in meshes if not part for _, col in qs})
    index = {col: i for i, col in enumerate(colors)}
    cols, block = 16, 16
    rows = max(1, (len(colors) + cols - 1) // cols)
    img = bpy.data.images.new(blend + "Palette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                o = (yy * cols * block + xx) * 4
                px[o:o + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new(blend + "Palette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    glow_mats, colls, info = {}, {}, {}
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
        if o.section not in colls:
            c = bpy.data.collections.new(o.section)
            bpy.context.scene.collection.children.link(c)
            colls[o.section] = c
        colls[o.section].objects.link(ob)
        ent = {"root": root, "section": o.section, "center": [round(c, 4) for c in center],
               "size": [round(hi[a] - lo[a], 4) for a in range(3)], "tris": len(faces) * 2}
        if part:
            ent["glow"] = part[5:]
        ent.update(o.meta)
        info[name] = ent
    outb = os.path.join(ART, "blender", "greenhouse")
    outg = os.path.join(ART, "glb", "greenhouse")
    os.makedirs(outb, exist_ok=True)
    os.makedirs(outg, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(outb, blend + ".blend"))
    for fname, sections in glbs:
        for ob in bpy.data.objects:
            ob.select_set(sections is None or info[ob.name]["section"] in sections)
        bpy.ops.export_scene.gltf(filepath=os.path.join(outg, fname + ".glb"), export_format="GLB", export_yup=True, use_selection=True)
    return info


def main():
    info = {}
    build_map()
    info.update(export(mesh_all(OBJS, 701), "G", "greenhouse",
                       [("greenhouse_a", {"Grounds", "Walls", "Roof", "Garden"}), ("greenhouse_b", {"Hedges", "Vines", "Beds", "Props", "Blooms"})]))
    OBJS.clear()
    build_portal()
    info.update(export(mesh_all(OBJS, 801), "P", "greenhouse_portal", [("greenhouse_portal", None)]))
    OBJS.clear()
    build_gardener()
    info.update(export(mesh_all(OBJS, 901), "M", "gardener", [("gardener", None)]))
    with open(os.path.join(ART, "glb", "greenhouse", "greenhouse.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    for k, x in info.items():
        print("MAKE", k, x["center"], x["size"], x["tris"])
    print("MAKE total tris", sum(x["tris"] for x in info.values()), "meshes", len(info))


main()
