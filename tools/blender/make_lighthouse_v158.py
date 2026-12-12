"""Lighthouse map fix-up art (Charlie's v157 playtest notes, 2026-12-12). Same voxel engine and palette as make_lighthouse_extras.py.
  Island2    the shipwreck island rebuilt: bigger (radius 27 sand), one ground mesh (sand, rocks and jetty share one voxel grid, so no
             two surfaces sit on the same plane: no z-fighting), an OPEN wreck (bow and stern halves with a rib gap between, no deck,
             no ramp, wide broken ends: you can't get stuck in it), props pushed to the edges, no lantern post in the middle of the jetty.
  Basement2  Basement_Props without the crab cages and barrels on the ring dock (nets, rope ladders, rowboat, lanterns stay up high).
  Stacks     the 18 sea stacks as 0.5-stud voxel rock meshes (they were 2-stud Parts), on the same footprints as Yard.SeaStack_N.
Run: blender --background --factory-startup --python tools/blender/make_lighthouse_v158.py -- <projectDir>
Writes art/glb/lighthouse_v158.glb + .json (mesh centres, colliders, lights). Upload the GLB as a Model and place with
tools/blender/lighthouse_v158_place.lua (meshes go to their json centre, colliders replace the old island ones).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_lighthouse_extras as mle  # noqa: E402
from make_lighthouse_extras import (ROCK, ROCK2, KELP, SAND, HULL, HULL2, ROPE, NET, SEA, TX, TZ, cbox, ccyl, cobox, light)  # noqa: E402
import make_carnival as mc  # noqa: E402
from make_carnival import (BLACK, CREAM, DEADBULB, DKRED, G_LAMP, G_TEAL, GHOST, GLASS, GOLD, IRON, WOOD, WOOD_DK, DECK, S_crate,  # noqa: E402
                           S_plank, S_stripe, hsh, new, tones, vary)

MOSS = (58, 92, 66)
WETSAND = (132, 116, 86)

IX, IZ, IR = -86.0, 190.0, 27.0   # island centre and walkable sand radius (top y = 1.0)
SX, SZ = -97.0, 203.0             # wreck centre (hull along x, bow west)
SL, SW = 16.0, 6.0


def hull_w(u):
    t = min(1.0, abs(u) / SL)
    return SW * math.sqrt(max(0.0, 1 - t ** 2.6))


def cell_r(x, y, z):
    return hsh(math.floor(x), math.floor(y), math.floor(z), 11)  # one colour per 1-stud cube: 1-stud pixels, fewer triangles


def ground_shade(x, y, z, r, lo, hi):
    r = cell_r(x, y, z)
    d = math.hypot(x - IX, z - IZ)
    n = hsh(math.floor(x), math.floor(z), 7)
    if y > 0.6 and d <= IR + 0.3:
        c = SAND if n < 0.72 else tones(SAND)[2]
        return vary(c, r, 0.04, 0.12)
    if y < SEA + 0.8 and n < 0.55:
        return vary(KELP, r)
    return vary(WETSAND if n < 0.6 else tones(WETSAND)[2], r, 0.05, 0.12)


def rock_shade(x, y, z, r, lo, hi):
    r = cell_r(x, y, z)
    n = hsh(math.floor(x), math.floor(y), math.floor(z), 3)
    if y < SEA + 0.7 and n < 0.6:
        return vary(KELP, r)
    if y > hi[1] - 0.9 and n < 0.55:
        return vary(MOSS, r)
    return vary(ROCK if n < 0.62 else ROCK2, r, 0.04, 0.14)


BOULDERS = [  # (x, z, half x, height, half z): the rocky west / north rim; the east (jetty) and south-east stay open beach
    (-111, 182, 4.5, 6.5, 4.0), (-113, 192, 3.5, 4.5, 3.5), (-108, 172, 4.0, 4.0, 3.5), (-98, 166, 3.5, 3.0, 3.0),
    (-110, 211, 3.0, 3.5, 3.0), (-86, 215, 3.5, 3.0, 3.0), (-72, 212, 3.0, 2.5, 2.5), (-66, 172, 2.5, 2.0, 2.5),
]


def build_island():
    g = new("Island2_Ground", "Island2", 0.5)
    g.cone(IX, IZ, -6.0, 1.0, IR + 5.0, IR, SAND, ground_shade)          # sand plateau with a sloped shore
    g.cyl((IX, 0, IZ), IR, -6.0, 1.0, SAND, ground_shade)
    for k, (x, z, hx, h, hz) in enumerate(BOULDERS):
        g.ell((x, 0.5, z), (hx, h, hz), ROCK, rock_shade, yaw=hsh(k, 5) * 2)
        g.ell((x + hx * 0.5, 0.5 + h * 0.55, z - hz * 0.3), (hx * 0.6, h * 0.55, hz * 0.6), ROCK, rock_shade)
        ccyl("IslandBoulder", x, -3, z, 3 + 0.5 + h * 0.9, 2 * min(hx, hz) * 0.95)
    for k in range(12):  # little rocks in the surf all round (not walkable)
        a = k * 2 * math.pi / 12 + 0.2
        r = IR + 3.5
        g.ell((IX + r * math.cos(a), SEA + 0.4, IZ + r * math.sin(a)), (1.6 + hsh(k) * 1.5, 1.2 + hsh(k, 2) * 1.4, 1.4 + hsh(k, 3)), ROCK,
              rock_shade)
    # jetty (same grid as the sand: the planks run straight onto the beach)
    g.box((-62, 0.0, 187), (-44, 0.5, 193), DECK, S_plank(DECK, "z"))
    for x in (-60, -53, -46):
        for z in (187.3, 192.7):
            g.cyl((x, 0, z), 0.5, -6, 1.5, WOOD_DK, "wood")
            ccyl("JettyPile", x, -6, z, 7.5, 1.0)
    g.box((-46.5, 1.5, 192.2), (-45.5, 2.5, 193.2), G_LAMP, "glow")  # lantern sitting on the end pile, at the edge, not in the way
    g.box((-46.5, 1.5, 186.8), (-45.5, 2.5, 187.8), G_LAMP, "glow")
    light((-46, 3, 190), (255, 200, 120), 22, 1.3)
    cbox("Jetty", (-62, -1, 187), (-44, 0.5, 193))
    ccyl("IslandGround", IX, -6, IZ, 7.0, 2 * IR)


def build_wreck():
    h = new("Island2_Wreck", "Island2", 0.5)
    for u in [x * 0.5 for x in range(int(-SL * 2), int(SL * 2) + 1)]:
        w = hull_w(u)
        if w < 0.6:
            continue
        x = SX + u
        bow = u <= -5
        stern = u >= 3
        if not (bow or stern):
            continue
        top = 9.5 - max(0.0, u + 16) * 0.05 if bow else 6.5 + (u - 3) * 0.12  # bow stands tall, the stern is sunk lower
        ragged = top - (hsh(int(u * 2), 4) * 1.8 if (-6.5 <= u <= -5 or 3 <= u <= 4.5) else 0)  # broken ends
        for side in (-1, 1):
            if stern and side < 0 and 6 <= u <= 11:  # big hole in the south side of the stern
                h.box((x - 0.25, ragged - 1.6, SZ - w), (x + 0.25, ragged, SZ - w + 1.0), HULL, S_plank(HULL, "x"))
                continue
            h.box((x - 0.25, -1.0, SZ + side * (w - 1.0) - 0.5), (x + 0.25, ragged, SZ + side * w), HULL, S_plank(HULL, "x"))
            h.box((x - 0.25, ragged, SZ + side * w - (0.8 if side > 0 else 0.2)), (x + 0.25, ragged + 0.6, SZ + side * w + (0.2 if side > 0 else 0.8)),
                  WOOD_DK, "flat")  # gunwale
            if hsh(int(u * 2), side + 9) < 0.1:
                h.box((x - 0.25, 1.5, SZ + side * w - 0.3), (x + 0.25, 2.5, SZ + side * w + 0.3), MOSS, "flat")
        if u <= -15:  # the bow tip is closed
            h.box((x - 0.25, -1.0, SZ - w), (x + 0.25, top, SZ + w), HULL, S_plank(HULL, "z"))
        if stern and u >= 15.5:  # stern transom with the captain's window
            h.box((x - 0.25, -1.0, SZ - w), (x + 0.25, top, SZ + w), HULL, S_plank(HULL, "z"))
    h.box((SX + 16.0, 3.5, SZ - 1.2), (SX + 16.6, 5.5, SZ + 1.2), (255, 200, 90), "glow")
    # ribs across the gap: curved posts rising out of the sand on each side, like an old whale skeleton
    for u in (-3.5, -1.0, 1.5):
        x = SX + u
        for side in (-1, 1):
            pts = [(x, 0.0, SZ + side * SW), (x, 3.0, SZ + side * SW * 1.02), (x, 6.0, SZ + side * SW * 0.9), (x, 8.0, SZ + side * SW * 0.6)]
            for a, b in zip(pts, pts[1:]):
                h.seg(a, b, 0.45, HULL2, "speck")
            ccyl("WreckRib", x, -1, SZ + side * SW, 7.0, 1.0)
    # the keel showing through the sand in the gap (low, you step over it)
    h.box((SX - 5, 0.5, SZ - 0.5), (SX + 3, 1.0, SZ + 0.5), HULL2, "speck")
    # the mast, snapped, lying out over the north rocks into the sea (high up: nothing to walk into)
    h.seg((SX - 4, 9.5, SZ), (SX + 6, 4.0, SZ + 16), 0.6, WOOD, "flat")
    h.obox((SX + 2, 6.5, SZ + 10), (0.2, 3.0, 3.5), 0.9, CREAM, "speck")  # torn sail
    h.carve((SX + 1, 5.5, SZ + 9), (SX + 3, 7.0, SZ + 11))
    # bow figure and a pirate flag on a short pole at the bow tip
    h.ell((SX - SL - 0.6, 7, SZ), (1.2, 1.6, 0.8), GOLD, "speck")
    h.ell((SX - SL - 1.4, 8.6, SZ), (0.7, 0.7, 0.6), GOLD, "speck")
    h.seg((SX - 14, 9, SZ), (SX - 14, 15, SZ), 0.2, IRON, "flat")
    h.box((SX - 14, 13.2, SZ), (SX - 11, 15, SZ + 0.2), BLACK, "flat")
    h.box((SX - 13, 13.8, SZ - 0.05), (SX - 12, 14.6, SZ + 0.25), GHOST, "flat")
    # colliders: hull side walls in 2-stud steps (bow + stern only), the closed bow tip and stern transom
    for u0 in range(int(-SL), int(SL), 2):
        um = u0 + 1
        if -5 < um < 3:
            continue
        w = hull_w(um)
        if w < 0.8:
            continue
        x0, x1 = SX + u0, SX + u0 + 2
        top = 10.0 if um <= -5 else 7.5
        for side in (-1, 1):
            if side < 0 and um >= 3 and 6 <= um <= 11:
                continue  # the hole
            zz = (SZ + side * (w - 1.0), SZ + side * w)
            cbox("HullWall", (x0, -1, min(zz)), (x1, top, max(zz)))
    cbox("HullWall", (SX - SL - 0.5, -1, SZ - 2.5), (SX - SL + 1.5, 10, SZ + 2.5))
    cbox("HullWall", (SX + SL - 0.5, -1, SZ - 2.5), (SX + SL + 0.5, 7.5, SZ + 2.5))
    light((SX - 10, 7, SZ), (255, 190, 110), 20, 1.1)
    light((SX + 10, 5, SZ), (255, 190, 110), 18, 1.1)


def build_props():
    d = new("Island2_Props", "Island2", 0.5)
    # crates stacked against the outside of the bow (south side), out of the walkway
    for x, z, y in ((-110.5, 195.2, 1.0), (-107.7, 195.6, 1.0), (-109.2, 195.4, 3.6)):
        d.box((x, y, z - 1.3), (x + 2.6, y + 2.6, z + 1.3), WOOD, S_crate(WOOD))
    cbox("Cargo", (-110.5, 0, 193.9), (-105.1, 6.2, 196.9))
    # treasure chest, lid open, on the north-east beach
    cx, cz = -72.0, 205.0
    d.box((cx - 1.5, 1.0, cz - 1), (cx + 1.5, 2.6, cz + 1), WOOD_DK, S_crate(WOOD_DK))
    d.obox((cx, 3.2, cz + 1.3), (1.5, 0.15, 1.0), 0.0, WOOD_DK, "flat")
    d.box((cx - 1.1, 2.4, cz - 0.7), (cx + 1.1, 2.9, cz + 0.7), GOLD, "glow")
    cbox("Chest", (cx - 1.5, 0, cz - 1), (cx + 1.5, 2.6, cz + 1))
    light((cx, 4, cz), (255, 200, 90), 14, 1.0)
    # a friendly pirate skeleton sitting against the stern, by the hole, with his hat
    kx, kz = -82.5, 195.6
    d.ell((kx, 3.4, kz), (0.8, 0.9, 0.8), GHOST, "speck")
    d.box((kx - 0.6, 3.2, kz - 0.8), (kx - 0.2, 3.6, kz - 0.6), BLACK, "flat")
    d.box((kx + 0.2, 3.2, kz - 0.8), (kx + 0.6, 3.6, kz - 0.6), BLACK, "flat")
    for k in range(4):
        d.box((kx - 0.8, 1.6 + k * 0.4, kz - 0.3), (kx + 0.8, 1.8 + k * 0.4, kz + 0.3), GHOST, "flat")
    d.box((kx - 0.5, 3.8, kz - 0.6), (kx + 0.5, 4.6, kz + 0.6), DKRED, "flat")
    # ghost campfire ringed with stones (teal flames), south-east beach
    fx, fz = -76.0, 176.0
    for k in range(8):
        a = k * math.pi / 4
        d.ell((fx + 1.7 * math.cos(a), 1.3, fz + 1.7 * math.sin(a)), (0.6, 0.45, 0.6), ROCK, "speck")
    d.cyl((fx, 0, fz), 1.0, 1.0, 1.5, WOOD_DK, "flat")
    d.cone(fx, fz, 1.5, 4.2, 0.9, 0.15, G_TEAL, "glow")
    ccyl("Campfire", fx, 0, fz, 2.0, 4.4)
    light((fx, 4, fz), (110, 255, 220), 20, 1.4)
    # a dead tree on the west rim
    mc.tree(d, -104.0, 178.0, 11.0, 41)
    cbox("DeadTree", (-105, 0, 177), (-103, 10, 179))
    # lifebuoy and an oar in the sand (flat, decor)
    d.cyl((-66, 1.05, 0), 1.3, 181, 181.5, (156, 36, 44), "speck", axis="z", rin=0.7)
    d.obox((-92, 1.2, 182), (2.5, 0.15, 0.35), 0.6, WOOD, "flat")


def build_basement_props():
    """Basement_Props from make_lighthouse_extras.py, minus the crab cages and barrels on the ring dock (they blocked dogs and him)."""
    p = new("Basement2_Props", "Basement2", 0.5)
    for i in range(12):
        if i % 3:
            continue
        a0, a1 = math.radians((i + 0.5) * 30), math.radians((i + 1.5) * 30)
        A = (TX + 38 * math.sin(a0), TZ + 38 * math.cos(a0))
        B = (TX + 38 * math.sin(a1), TZ + 38 * math.cos(a1))
        for k in range(6):
            t = k / 5
            x, z = A[0] + (B[0] - A[0]) * t, A[1] + (B[1] - A[1]) * t
            p.seg((x, 12.5, z), (x, 6 + 2 * math.sin(t * math.pi), z), 0.08, NET, "flat")
        for y in (12, 10, 8):
            p.seg((A[0], y, A[1]), (B[0], y - 1.2, B[1]), 0.08, NET, "flat")
    for a in (45, 135, 285):  # rope ladders down the outside edge (215 deg was by the island bridge: gone)
        ra = math.radians(a)
        x, z = TX + 37.6 * math.cos(ra), TZ + 37.6 * math.sin(ra)
        tx_, tz_ = -math.sin(ra) * 0.7, math.cos(ra) * 0.7
        p.seg((x + tx_, 13.6, z + tz_), (x + tx_, 0.4, z + tz_), 0.1, ROPE, "flat")
        p.seg((x - tx_, 13.6, z - tz_), (x - tx_, 0.4, z - tz_), 0.1, ROPE, "flat")
        for y in range(2, 14, 1):
            p.seg((x + tx_, y, z + tz_), (x - tx_, y, z - tz_), 0.1, WOOD, "flat")
    bx, bz = TX, TZ + 33
    p.ell((bx, 10, bz), (5, 1.2, 1.8), (90, 120, 150), "speck")
    p.ell((bx, 10.4, bz), (4.6, 1.0, 1.4), None)
    for s in (-3.5, 3.5):
        p.seg((bx + s, 10.8, bz), (bx + s, 13.6, bz), 0.1, ROPE, "flat")
    for k in range(6):
        a = k * math.pi / 3
        x, z = TX + 23.8 * math.sin(a), TZ + 23.8 * math.cos(a)
        dead = k == 4
        p.box((x - 0.5, 5.5, z - 0.5), (x + 0.5, 6.7, z + 0.5), DEADBULB if dead else G_LAMP, "flat" if dead else "glow")
        p.box((x - 0.6, 6.7, z - 0.6), (x + 0.6, 7.0, z + 0.6), BLACK, "flat")


# (name, centre x, centre y, centre z, size x, size y, size z) of Workspace.Map.Yard.SeaStack_N (the invisible colliders)
STACKS = [
    ("SeaStack_0", 19.4, -0.5, 280.2, 8, 10, 6.4), ("SeaStack_1", 60.5, 2, 274.7, 12, 15, 9.6), ("SeaStack_2", 99.5, 4.5, 253.5, 16, 20, 12.8),
    ("SeaStack_3", 130.6, 7, 217.5, 8, 25, 6.4), ("SeaStack_4", 112, 9.5, 170, 12, 30, 9.6), ("SeaStack_5", 113.7, -0.5, 128.6, 16, 10, 12.8),
    ("SeaStack_6", 99.5, 2, 86.4, 8, 15, 6.4), ("SeaStack_7", 69.5, 4.5, 49.6, 12, 20, 9.6), ("SeaStack_8", 19.4, 7, 59.7, 16, 25, 12.8),
    ("SeaStack_9", -21.1, 9.5, 50.8, 8, 30, 6.4), ("SeaStack_10", -65, -0.5, 57.4, 12, 10, 9.6), ("SeaStack_11", -106.5, 2, 80.6, 16, 15, 12.8),
    ("SeaStack_12", -105.3, 4.5, 131.6, 8, 20, 6.4), ("SeaStack_13", -121, 7, 170, 12, 25, 9.6), ("SeaStack_14", -122.2, 9.5, 214.4, 16, 30, 12.8),
    ("SeaStack_15", -106.5, -0.5, 259.3, 8, 10, 6.4), ("SeaStack_16", -56, 2, 266.9, 12, 15, 9.6), ("SeaStack_17", -21.1, 4.5, 289.1, 16, 20, 12.8),
]


def build_stacks():
    for n, (name, cx, cy, cz, sx, sy, sz) in enumerate(STACKS):
        o = new(name + "_Rock", "Stacks", 1.0)  # 1-stud voxels (were 2-stud Parts); 0.5 would cost ~4x the triangles on phones
        rng = random.Random(100 + n)
        y0, y1 = cy - sy / 2 - 3.0, cy + sy / 2
        layers = max(3, int(sy / 4.5))
        for k in range(layers):  # stacked, slightly offset ledges that narrow toward the top
            t = k / max(1, layers - 1)
            yc = y0 + (y1 - y0) * (k + 0.5) / layers
            hx = sx / 2 * (1.05 - 0.35 * t) * rng.uniform(0.9, 1.08)
            hz = sz / 2 * (1.05 - 0.35 * t) * rng.uniform(0.9, 1.08)
            ox, oz = rng.uniform(-0.8, 0.8), rng.uniform(-0.8, 0.8)
            o.ell((cx + ox, yc, cz + oz), (hx, (y1 - y0) / layers * 0.85, hz), ROCK, rock_shade, yaw=rng.uniform(0, 1))
            o.box((cx + ox - hx * 0.8, yc - 0.6, cz + oz - hz * 0.8), (cx + ox + hx * 0.8, yc + 0.6, cz + oz + hz * 0.8), ROCK, rock_shade)
        o.ell((cx, y1 - 0.6, cz), (sx * 0.3, 1.0, sz * 0.3), MOSS, "speck")  # mossy cap
        for k in range(3):  # a few boulders at the foot
            a = rng.uniform(0, 2 * math.pi)
            o.ell((cx + math.cos(a) * sx * 0.55, SEA, cz + math.sin(a) * sz * 0.55), (1.6, 1.2, 1.4), ROCK, rock_shade)


if __name__ == "__main__":
    mle.COLLIDERS.clear()
    mle.LIGHTS.clear()
    build_island()
    build_wreck()
    build_props()
    build_basement_props()
    build_stacks()
    mle.export("lighthouse_v158")
