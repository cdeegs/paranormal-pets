"""Lighthouse map extras for Paranormal Pets (Charlie picked A + B + E on 2026-12-10), same chunky voxel style as make_carnival.py:
  Island    A: a rocky island west of the lighthouse with a wrecked ship. Land at the jetty, walk into the hold through the hole in the
               hull, or take the plank up to the deck and drop through the broken deck.
  Basement  B: a boathouse level under the stilts (deck just above the water): catwalk from the lighthouse dock, a ring deck with crab
               cages, nets, rope ladders, barrels, and a hidden cellar room in the middle (door on the west side).
  Sea       E: bell buoys, floating barrels and crates, glowing jellyfish under the surface, an old broken pier, a giant tentacle wrapped
               round a stilt and another rising out of the water, low fog banks.
Run: blender --background --factory-startup --python tools/blender/make_lighthouse_extras.py -- <projectDir>
Outputs (under <projectDir>/art): blender/lighthouse_extras.blend (one collection per area, edit freely), glb/lighthouse_extras.glb,
  glb/lighthouse_extras.json (mesh centres, invisible colliders, point lights, loot markers). Then make_lighthouse_extras_studio.py.
Coordinates: Roblox world studs (the lighthouse map sits at the world origin): sea surface y = -2.5, lighthouse platform centre (0, 14, 215)
  radius 46, outer stilts r 42, inner stilts r 22, lighthouse dock (0, 0.2, 130), start dock z = 0, boat lane x ~ 0 for z 0..130.
  Anything you stand on is at y >= 0.2: a dog whose root drops below y 0.3 counts as "in the water" and is put back on the boat.
Uses make_carnival.py's voxel engine (same folder).
"""
import json
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_carnival as mc  # noqa: E402  (voxel engine + palette; its main() does not run on import)
from make_carnival import (BLACK, CREAM, DEADBULB, DKPURPLE, DKRED, G_LAMP, G_MOON, G_PURPLE, G_TEAL, G_WARM, GHOST, GLASS, GOLD,  # noqa: E402
                           IRON, LAV, MINT, MUSTARD, PINK, PURPLE, RED, RUST, STONE, TAN, TEAL, WOOD, WOOD_DK, DECK, S_ang, S_crate,
                           S_plank, S_rust, S_stripe, darker, hsh, new, tones, vary)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROJECT = os.path.abspath(argv[0] if argv else ".")
ART = os.path.join(PROJECT, "art")
SEA = -2.5
TX, TZ = 0.0, 215.0
SAND = (176, 156, 112)
ROCK = (84, 84, 92)
ROCK2 = (66, 66, 74)
KELP = (46, 84, 60)
HULL = (78, 58, 44)
HULL2 = (60, 44, 34)
ROPE = (170, 140, 96)
NET = (120, 110, 90)
TENT = (96, 52, 112)
TENT2 = (150, 90, 160)

COLLIDERS, LIGHTS, MARKERS = [], [], []  # same shapes as make_carnival.py; markers: (name, kind, x, z, fromY, tier, room)


def cbox(name, lo, hi, yaw=0):
    COLLIDERS.append(["box", name, [round((lo[a] + hi[a]) / 2, 3) for a in range(3)], [round(abs(hi[a] - lo[a]), 3) for a in range(3)], yaw])


def cobox(name, c, size, yaw_deg):
    COLLIDERS.append(["box", name, [round(v, 3) for v in c], [round(v, 3) for v in size], round(yaw_deg, 3)])


def ccyl(name, x, y0, z, h, d):
    COLLIDERS.append(["cyl", name, [round(x, 3), round(y0, 3), round(z, 3)], round(h, 3), round(d, 3)])


def cslab(name, lo, hi, w):
    COLLIDERS.append(["slab", name, [round(v, 3) for v in lo], [round(v, 3) for v in hi], w])


def light(pos, rgb, rng, bright):
    LIGHTS.append([[round(v, 2) for v in pos], list(rgb), rng, bright])


def rock_shade(x, y, z, r, lo, hi):
    n = hsh(math.floor(x / 1.5), math.floor(y / 1.5), math.floor(z / 1.5))
    if y < SEA + 0.6 and n < 0.5:
        return vary(KELP, r)
    return vary(ROCK if n < 0.6 else ROCK2, r)


def sand_shade(x, y, z, r, lo, hi):
    n = hsh(math.floor(x / 2), math.floor(z / 2), 3)
    return vary(SAND if n < 0.7 else tones(SAND)[2], r, 0.1, 0.25)


# ---------------------------------------------------------------- A: shipwreck island
IX, IZ = -82.0, 190.0
SX, SZ = -90.0, 194.0  # ship centre (hull along x, bow to the west)
SL, SW = 17.0, 6.0     # half length, half width


def hull_w(u):
    """Half width of the hull at u (0 = middle, +-SL = the ends)."""
    t = min(1.0, abs(u) / SL)
    return SW * math.sqrt(max(0.0, 1 - t ** 2.4))


def build_island():
    g = new("Island_Rock", "Island", 1.0)
    rng = random.Random(4)
    g.ell((IX, -6, IZ), (29, 7.5, 24), ROCK, rock_shade)
    for k in range(14):
        a = k * 2 * math.pi / 14 + rng.uniform(-0.2, 0.2)
        r = rng.uniform(21, 26)
        h = rng.uniform(1.5, 6)
        g.ell((IX + r * math.cos(a), -1 + h * 0.4, IZ + r * 0.8 * math.sin(a)), (rng.uniform(3, 5), h, rng.uniform(3, 4.5)), ROCK, rock_shade)
    g.ell((IX + 10, 3, IZ - 12), (4, 6, 3.5), ROCK, rock_shade)  # a tall rock the beach curls round
    s = new("Island_Beach", "Island", 1.0, skip_down=True)
    s.cyl((IX, 0, IZ), 22, -3, 1.0, SAND, sand_shade)
    ccyl("IslandGround", IX, -6, IZ, 7.0, 44)
    cslab("JettyRamp", (-58, 0.4, 190), (-63, 1.0, 190), 6)
    ccyl("IslandRock", IX + 10, -3, IZ - 12, 12, 7)
    # jetty on the east side, toward the lighthouse (the boat stops against its end)
    j = new("Island_Jetty", "Island", 0.5)
    j.box((-62, -0.2, 187), (-44, 0.4, 193), DECK, S_plank(DECK, "z"))
    for x in (-60, -53, -46):
        for z in (187.3, 192.7):
            j.cyl((x, 0, z), 0.5, -6, 2.0, WOOD_DK, "wood")
            ccyl("JettyPile", x, -6, z, 8.0, 1.0)
    j.seg((-46, 2.0, 187.3), (-46, 2.0, 192.7), 0.15, ROPE, "flat")
    j.box((-46.6, 2.0, 189.3), (-45.4, 5.5, 190.7), WOOD_DK, "wood")  # lantern post at the end
    j.box((-46.5, 5.5, 189.4), (-45.5, 6.7, 190.6), G_LAMP, "glow")
    cbox("Jetty", (-62, -1, 187), (-44, 0.4, 193))
    light((-46, 6, 190), (255, 200, 120), 24, 1.4)
    # a skeleton sitting against the tall rock, a dead tree, a half-buried chest, a lifebuoy
    d = new("Island_Props", "Island", 0.5)
    sx_, sz_ = IX + 8.5, IZ - 8.5
    d.ell((sx_, 3.4, sz_), (0.8, 0.9, 0.8), GHOST, "speck")
    d.box((sx_ - 0.6, 3.2, sz_ + 0.6), (sx_ - 0.2, 3.6, sz_ + 0.8), BLACK, "flat")
    d.box((sx_ + 0.2, 3.2, sz_ + 0.6), (sx_ + 0.6, 3.6, sz_ + 0.8), BLACK, "flat")
    for k in range(4):
        d.box((sx_ - 0.8, 1.6 + k * 0.4, sz_ - 0.3), (sx_ + 0.8, 1.8 + k * 0.4, sz_ + 0.3), GHOST, "flat")
    d.seg((sx_ - 0.4, 1.5, sz_ + 0.2), (sx_ - 0.8, 1.2, sz_ + 2.6), 0.2, GHOST, "flat")
    d.seg((sx_ + 0.4, 1.5, sz_ + 0.2), (sx_ + 0.9, 1.2, sz_ + 2.6), 0.2, GHOST, "flat")
    d.box((sx_ - 0.5, 3.8, sz_ - 0.6), (sx_ + 0.5, 4.6, sz_ + 0.6), DKRED, "flat")  # a pirate hat
    mc.tree(d, IX - 4, IZ - 12, 12, 33)
    cbox("DeadTree", (IX - 5, 0, IZ - 13), (IX - 3, 10, IZ - 11))
    d.box((IX + 3, 1.0, IZ + 9), (IX + 6, 2.6, IZ + 11), WOOD_DK, S_crate(WOOD_DK))  # chest, lid open
    d.obox((IX + 4.5, 3.2, IZ + 11.3), (1.5, 0.15, 1.0), 0.0, WOOD_DK, "flat")
    d.box((IX + 3.4, 2.4, IZ + 9.3), (IX + 5.6, 2.9, IZ + 10.7), GOLD, "glow")
    cbox("Chest", (IX + 3, 0, IZ + 9), (IX + 6, 2.6, IZ + 11))
    d.cyl((IX + 12, 2.0, 0), 1.3, IZ + 2, IZ + 2.6, RED, S_ang(RED, CREAM, IX + 12, 0, 4, axis="z", cy=2.0), axis="z", rin=0.7)
    # the wreck: hull upright but sunk to its waterline, broken behind the middle, the stern a few studs away in the water
    h = new("Island_Wreck", "Island", 0.5)
    for u in [x * 0.5 for x in range(int(-SL * 2), int(SL * 2) + 1)]:
        w = hull_w(u)
        if w < 0.6 or 7.5 <= u <= 9.5:
            continue
        x = SX + u
        # ribs: outer shell from the keel up to the deck, a one-stud wall
        for side in (-1, 1):
            h.box((x - 0.25, -4, SZ + side * (w - 1.0) - 0.5), (x + 0.25, 9.0, SZ + side * w), HULL, S_plank(HULL, "x") if True else "speck")
        h.box((x - 0.25, -4.5, SZ - w * 0.6), (x + 0.25, -3.5, SZ + w * 0.6), HULL2, "speck")  # keel / bottom
        if u < 7.5:
            h.box((x - 0.25, 0.5, SZ - w + 1.0), (x + 0.25, 1.0, SZ + w - 1.0), HULL2, S_plank(HULL2, "x"))  # hold floor (y 1)
            if not (-8 <= u <= -4):  # deck, with a broken hole you can drop through
                h.box((x - 0.25, 8.5, SZ - w + 1.0), (x + 0.25, 9.0, SZ + w - 1.0), DECK, S_plank(DECK, "x"))
        h.box((x - 0.25, 9.0, SZ - w - 0.2), (x + 0.25, 10.2, SZ - w + 0.6), WOOD_DK, "flat")  # gunwale
        h.box((x - 0.25, 9.0, SZ + w - 0.6), (x + 0.25, 10.2, SZ + w + 0.2), WOOD_DK, "flat")
        if hsh(int(u * 2), 9) < 0.12:
            h.box((x - 0.25, 3, SZ - w - 0.3), (x + 0.25, 3.8, SZ - w + 0.2), (60, 90, 70), "flat")  # weed on the planks
    h.carve((SX - 2, 9.0, SZ - SW - 1), (SX + 2, 10.5, SZ - SW + 1.5))  # gangway gap in the gunwale
    h.carve((SX + 2, 1.0, SZ - SW - 1), (SX + 7, 7.0, SZ - SW + 2))  # the hole in the hull (south side), you walk in here
    for k in range(5):  # splintered edges
        h.box((SX + 2 + k, 7.0 - hsh(k, 1) * 1.5, SZ - SW - 0.3), (SX + 2.5 + k, 7.2, SZ - SW + 0.5), HULL2, "flat")
    # broken mast + torn sail + crow's nest lying on the beach
    h.cyl((SX - 2, 0, SZ), 0.7, 9, 18, WOOD, "wood")
    h.seg((SX - 2, 18, SZ), (SX + 12, 2, SZ - 14), 0.55, WOOD, "flat")
    h.obox((SX + 5, 9, SZ - 7), (0.2, 4, 4), 0.8, CREAM, "speck")
    h.carve((SX + 4, 7, SZ - 9), (SX + 6, 9, SZ - 7))
    h.cyl((SX + 12, 0, SZ - 14), 1.6, 1.0, 2.6, WOOD_DK, "flat", rin=1.1)
    # the bow figure (a mermaid-dog) and a flag
    h.ell((SX - SL - 0.5, 7, SZ), (1.2, 1.6, 0.8), GOLD, "speck")
    h.ell((SX - SL - 1.3, 8.6, SZ), (0.7, 0.7, 0.6), GOLD, "speck")
    h.seg((SX - 10, 9, SZ), (SX - 10, 15, SZ), 0.2, IRON, "flat")
    h.box((SX - 10, 13.2, SZ), (SX - 7, 15, SZ + 0.2), BLACK, "flat")
    h.box((SX - 9, 13.8, SZ - 0.05), (SX - 8, 14.6, SZ + 0.25), GHOST, "flat")
    # the stern, broken off, tipped in the water
    st = new("Island_WreckStern", "Island", 0.5)
    for u in [x * 0.5 for x in range(20, 35)]:
        w = hull_w(u)
        x = SX + u + 4
        top = 7 - (u - 10) * 0.4
        for side in (-1, 1):
            st.box((x - 0.25, -4, SZ + 1 + side * (w - 1.0) - 0.5), (x + 0.25, top, SZ + 1 + side * w), HULL, S_plank(HULL, "x"))
        st.box((x - 0.25, -4, SZ + 1 - w), (x + 0.25, -3.5, SZ + 1 + w), HULL2, "speck")
    st.box((SX + 18, 3, SZ - 1), (SX + 19, 6, SZ + 3), GLASS, "flat")  # captain's window
    st.box((SX + 18.2, 4, SZ), (SX + 18.6, 5, SZ + 2), (255, 200, 90), "glow")
    # inside the hold: crates, barrels, a lantern, cargo nets
    ins = new("Island_Hold", "Island", 0.5)
    for x, z in ((SX - 12, SZ - 2), (SX - 12, SZ + 1.2), (SX - 9, SZ + 2.5)):
        ins.box((x, 1.0, z), (x + 2.6, 3.6, z + 2.6), WOOD, S_crate(WOOD))
        cbox("Cargo", (x, 1.0, z), (x + 2.6, 3.6, z + 2.6))
    for x, z in ((SX + 4, SZ + 3), (SX + 6, SZ + 2.5)):
        ins.cyl((x, 0, z), 1.0, 1.0, 3.4, WOOD_DK, S_stripe(WOOD_DK, IRON, 0.8, "y"))
        ccyl("Barrel", x, 1.0, z, 2.4, 2.0)
    ins.seg((SX - 2, 8.4, SZ), (SX - 2, 6.6, SZ), 0.08, IRON, "flat")
    ins.box((SX - 2.5, 5.6, SZ - 0.5), (SX - 1.5, 6.6, SZ + 0.5), (255, 190, 90), "glow")
    light((SX - 2, 6, SZ), (255, 190, 110), 18, 1.4)
    light((SX - 6, 12, SZ - 2), (255, 190, 110), 20, 0.8)
    # plank ramp up the south side to the deck
    pl = new("Island_Plank", "Island", 0.5)
    pl.ramp((SX + 2, 0, SZ - SW - 3.2), (SX + 18, 0, SZ - SW - 1.2), "x", 9.0, 1.0, WOOD, S_plank(WOOD, "x"))
    pl.box((SX - 2, 8.4, SZ - SW - 3.2), (SX + 2, 9.0, SZ - SW + 1.2), WOOD, S_plank(WOOD, "z"))
    cslab("WreckPlank", (SX + 18, 1.0, SZ - SW - 2.2), (SX + 2, 9.0, SZ - SW - 2.2), 2)
    cbox("WreckLanding", (SX - 2, 8.0, SZ - SW - 3.2), (SX + 2, 9.0, SZ - SW + 1.2))
    # wreck colliders: hull side walls in 2-stud steps, the hold floor, deck pieces round the hole, gunwales (low)
    for u0 in range(int(-SL), int(SL), 2):
        if 7 <= u0 <= 9:
            continue
        um = u0 + 1
        w = hull_w(um)
        if w < 0.8:
            continue
        x0, x1 = SX + u0, SX + u0 + 2
        for side in (-1, 1):
            if side < 0 and 1 <= u0 <= 6:  # the hole: no wall below the deck here
                cbox("HullWall", (x0, 7.0, SZ - w), (x1, 10.2, SZ - w + 1.0))
                continue
            if side < 0 and u0 in (-2, 0):  # the gangway from the plank: no gunwale here
                cbox("HullWall", (x0, -4, SZ - w), (x1, 8.5, SZ - w + 1.0))
                continue
            zz = (SZ + side * (w - 1.0), SZ + side * w)
            cbox("HullWall", (x0, -4, min(zz)), (x1, 10.2, max(zz)))
        if u0 < 7:
            cbox("HoldFloor", (x0, -4, SZ - w + 1.0), (x1, 1.0, SZ + w - 1.0))
            if not (-8 <= u0 <= -5):
                cbox("Deck", (x0, 8.5, SZ - w + 1.0), (x1, 9.0, SZ + w - 1.0))
    cbox("SternRock", (SX + 13, -4, SZ - 4), (SX + 22, 6, SZ + 6))
    MARKERS.append(("X01", "Creature", SX - 4, SZ + 2, 7, 2, "Shipwreck hold"))
    MARKERS.append(("X02", "Relic", SX + 4, SZ - 1, 14, 2, "Shipwreck deck"))
    MARKERS.append(("X03", "Relic", IX + 4, IZ + 5, 6, 2, "Shipwreck island"))
    MARKERS.append(("X04", "Creature", -74, 180, 6, 2, "Shipwreck island"))


# ---------------------------------------------------------------- B: basement under the stilts
def build_basement():
    d = new("Basement_Deck", "Basement", 1.0)
    d.cyl((TX, 0, TZ), 38, -0.6, 0.2, DECK, S_plank(DECK, "x"), rin=25)
    d.cyl((TX, 0, TZ), 38.5, 0.2, 0.6, WOOD_DK, "flat", rin=37.5)
    for k in range(18):  # pilings under the ring
        a = k * 2 * math.pi / 18
        for r in (26.5, 36.5):
            d.cyl((TX + r * math.cos(a), 0, TZ + r * math.sin(a)), 0.6, -9, -0.6, WOOD_DK, "wood")
    cw = new("Basement_Catwalk", "Basement", 0.5)
    cw.box((-17, -0.4, 126), (-13, 0.2, 183), DECK, S_plank(DECK, "x"))
    cw.box((-13, -0.4, 126), (-7, 0.2, 132), DECK, S_plank(DECK, "z"))
    for z in range(126, 178, 4):
        for x in (-17, -13):
            if x == -13 and z < 132:
                continue
            cw.cyl((x, 0, z), 0.35, -8, 2.6, WOOD_DK, "wood")
    for x in (-17, -13):
        cw.seg((x, 2.3, 132 if x == -13 else 126), (x, 2.3, 176), 0.12, ROPE, "flat")
    cbox("Catwalk", (-17, -1, 126), (-13, 0.2, 183))
    cbox("CatwalkJoin", (-13, -1, 126), (-7, 0.2, 132))
    cbox("CatwalkRail", (-17.4, 0.2, 126), (-17, 2.6, 176))
    cbox("CatwalkRail", (-13, 0.2, 132), (-12.6, 2.6, 176))
    ring_cols = 28
    for k in range(ring_cols):
        a = 360 * (k + 0.5) / ring_cols
        ra = math.radians(a)
        r = 31.5
        cobox("BasementDeck", (TX + r * math.cos(ra), -0.4, TZ + r * math.sin(ra)), (2 * math.pi * r / ring_cols * 1.1, 1.2, 13.5), -(a + 90))
        # rail on the outside edge, open where the catwalk comes in (south-west, around x -15)
        if not (238 <= a <= 262):
            cobox("BasementRail", (TX + 38.2 * math.cos(ra), 1.4, TZ + 38.2 * math.sin(ra)), (2 * math.pi * 38.2 / ring_cols * 1.08, 2.4, 0.4), -(a + 90))
    # cellar: a closed room in the middle, door on the west, a short bridge from the ring
    c = new("Basement_Cellar", "Basement", 0.5)
    W = (88, 70, 58)
    c.box((-14, -0.4, 201), (14, 0.2, 229), WOOD_DK, S_plank(WOOD_DK, "x"))
    c.box((-26, -0.4, 211), (-14, 0.2, 219), DECK, S_plank(DECK, "x"))
    for lo, hi in (((-14, 0.2, 201), (14, 13.6, 202)), ((-14, 0.2, 228), (14, 13.6, 229)), ((13, 0.2, 201), (14, 13.6, 229)),
                   ((-14, 0.2, 201), (-13, 13.6, 229))):
        c.box(lo, hi, W, S_plank(W, "y") if lo[1] < 1 else "speck")
    c.carve((-14.2, 0.2, 211), (-12.8, 9.5, 219))
    c.box((-14.6, 9.5, 210.4), (-14.0, 10.2, 219.6), WOOD, "wood")
    c.obox((-14.8, 4.6, 208.6), (0.15, 4.4, 2.2), 0.35, WOOD, "wood")  # the door, hanging open
    for lo, hi in (((-14, 0, 201), (14, 13.6, 202)), ((-14, 0, 228), (14, 13.6, 229)), ((13, 0, 201), (14, 13.6, 229)),
                   ((-14, 0, 201), (-13, 13.6, 211)), ((-14, 0, 219), (-13, 13.6, 229)), ((-14, 9.5, 211), (-13, 13.6, 219))):
        cbox("CellarWall", lo, hi)
    cbox("CellarFloor", (-14, -1, 201), (14, 0.2, 229))
    cbox("CellarBridge", (-26, -1, 211), (-14, 0.2, 219))
    # inside: the old lighthouse lens (huge, glowing faintly), shelves of glowing bottles, barrels, coiled rope, an anchor
    c.ell((6, 4.2, 222), (3.2, 4.0, 3.2), GLASS, "speck")
    for y in (1.6, 3.2, 4.8, 6.4):
        c.cyl((6, 0, 222), 3.4, y, y + 0.3, GOLD, "flat", rin=3.0)
    c.ell((6, 4.2, 222), (1.2, 1.4, 1.2), G_LAMP, "glow")
    c.box((4, 0.2, 220), (8, 0.8, 224), IRON, "flat")
    ccyl("Lens", 6, 0, 222, 8.2, 7)
    for y in (2.0, 4.5, 7.0):
        c.box((11, y, 203), (13, y + 0.3, 215), WOOD, "wood")
        for k in range(6):
            z = 203.8 + k * 1.9
            col = (G_TEAL, G_PURPLE, (120, 255, 140))[(k + int(y)) % 3]
            if hsh(k, int(y * 10)) < 0.3:
                c.box((11.6, y + 0.3, z), (12.4, y + 1.3, z + 0.8), GLASS, "flat")
            else:
                c.box((11.6, y + 0.3, z), (12.4, y + 1.3, z + 0.8), col, "glow")
    cbox("Shelf", (11, 0, 203), (13, 7.5, 215))
    for x, z in ((-10, 204), (-7.6, 204), (-10, 206.4), (8, 204.5)):
        c.cyl((x, 0, z), 1.1, 0.2, 3.0, WOOD_DK, S_stripe(WOOD_DK, IRON, 0.7, "y"))
        ccyl("Barrel", x, 0, z, 3.0, 2.2)
    c.cyl((-9, 0, 225), 1.6, 0.2, 1.0, ROPE, "speck", rin=0.6)
    c.seg((-4, 0.6, 225), (-4, 5, 226), 0.35, IRON, "flat")  # anchor
    c.seg((-6.5, 1.2, 225.2), (-1.5, 1.2, 225.2), 0.3, IRON, "flat")
    c.cyl((-4, 5.6, 0), 0.8, 225.8, 226.2, IRON, "flat", axis="z", rin=0.4)
    cbox("Anchor", (-6.5, 0, 224.5), (-1.5, 5, 226.5))
    light((0, 9, 215), (150, 255, 220), 26, 1.2)
    light((6, 5, 222), (255, 200, 120), 16, 1.2)
    # on the ring: crab cages, nets hung between the stilts, rope ladders down from the platform, barrels, a hanging rowboat, lanterns
    p = new("Basement_Props", "Basement", 0.5)
    rng = random.Random(7)
    for k, a in enumerate((20, 70, 120, 165, 300, 335)):
        ra = math.radians(a)
        x, z = TX + 33 * math.cos(ra), TZ + 33 * math.sin(ra)
        for n in range(2 + k % 2):
            ox = n * 2.4 - 2
            p.box((x + ox, 0.2, z - 1), (x + ox + 2.2, 1.8, z + 1), IRON, "flat")
            p.carve((x + ox + 0.25, 0.45, z - 1.1), (x + ox + 1.95, 1.55, z + 1.1))
            p.carve((x + ox - 0.1, 0.45, z - 0.75), (x + ox + 2.3, 1.55, z + 0.75))
            if rng.random() < 0.5:
                p.ell((x + ox + 1.1, 0.7, z), (0.6, 0.35, 0.45), (200, 80, 50), "speck")  # a crab
        cbox("CrabCages", (x - 2, 0.2, z - 1), (x - 2 + 2.4 * (2 + k % 2), 1.8, z + 1))
    for i in range(12):  # nets between outer-ish points (decor only, high up)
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
    for a in (45, 135, 215, 285):  # rope ladders from the platform edge
        ra = math.radians(a)
        x, z = TX + 37 * math.cos(ra), TZ + 37 * math.sin(ra)
        tx_, tz_ = -math.sin(ra) * 0.7, math.cos(ra) * 0.7
        p.seg((x + tx_, 13.6, z + tz_), (x + tx_, 0.4, z + tz_), 0.1, ROPE, "flat")
        p.seg((x - tx_, 13.6, z - tz_), (x - tx_, 0.4, z - tz_), 0.1, ROPE, "flat")
        for y in range(2, 14, 1):
            p.seg((x + tx_, y, z + tz_), (x - tx_, y, z - tz_), 0.1, WOOD, "flat")
    for k, a in enumerate((95, 190, 230, 260, 280)):
        ra = math.radians(a)
        x, z = TX + 29 * math.cos(ra), TZ + 29 * math.sin(ra)
        p.cyl((x, 0, z), 1.0, 0.2, 2.8, WOOD_DK, S_stripe(WOOD_DK, IRON, 0.7, "y"))
        ccyl("Barrel", x, 0, z, 2.8, 2.0)
    # rowboat hanging on ropes over the deck (north side)
    bx, bz = TX, TZ + 33
    p.ell((bx, 10, bz), (5, 1.2, 1.8), (90, 120, 150), "speck")
    p.ell((bx, 10.4, bz), (4.6, 1.0, 1.4), None)
    for s in (-3.5, 3.5):
        p.seg((bx + s, 10.8, bz), (bx + s, 13.6, bz), 0.1, ROPE, "flat")
    for k in range(6):  # lanterns on the inner stilts
        a = k * math.pi / 3
        x, z = TX + 23.8 * math.sin(a), TZ + 23.8 * math.cos(a)
        dead = k == 4
        p.box((x - 0.5, 5.5, z - 0.5), (x + 0.5, 6.7, z + 0.5), DEADBULB if dead else G_LAMP, "flat" if dead else "glow")
        p.box((x - 0.6, 6.7, z - 0.6), (x + 0.6, 7.0, z + 0.6), BLACK, "flat")
        if not dead and k % 2 == 0:
            light((x, 6, z), (255, 200, 120), 22, 1.2)
    MARKERS.append(("X05", "Creature", -30, 215, 6, 2, "Basement"))
    MARKERS.append(("X06", "Relic", 31, 205, 6, 2, "Basement"))
    MARKERS.append(("X07", "Relic", 0, 248, 6, 2, "Basement"))
    MARKERS.append(("X08", "Creature", 2, 209, 6, 3, "Cellar"))
    MARKERS.append(("X09", "Relic", -6, 220, 6, 3, "Cellar"))


# ---------------------------------------------------------------- E: spooky sea
def buoy(o, x, z, col):
    o.cyl((x, 0, z), 2.0, SEA - 1.0, SEA + 1.2, col, S_stripe(col, CREAM, 0.8, "y"))
    o.cone(x, z, SEA + 1.2, SEA + 5.5, 1.6, 0.6, col, S_stripe(col, CREAM, 1.0, "y"))
    for k in range(4):
        a = k * math.pi / 2
        o.seg((x + 1.2 * math.cos(a), SEA + 3, z + 1.2 * math.sin(a)), (x + 0.6 * math.cos(a), SEA + 7.5, z + 0.6 * math.sin(a)), 0.15, IRON, "flat")
    o.cone(x, z, SEA + 5.6, SEA + 7.0, 0.9, 0.3, GOLD, "speck")  # the bell
    o.box((x - 0.4, SEA + 7.6, z - 0.4), (x + 0.4, SEA + 8.4, z + 0.4), (255, 90, 90), "glow")
    ccyl("Buoy", x, SEA - 1, z, 9.0, 4.0)
    light((x, SEA + 8, z), (255, 110, 100), 24, 1.2)


def jelly(o, x, z, y, col, s):
    o.ell((x, y, z), (1.0 * s, 0.6 * s, 1.0 * s), col, "glow")
    for k in range(5):
        a = k * 2 * math.pi / 5
        o.seg((x + 0.5 * s * math.cos(a), y - 0.4 * s, z + 0.5 * s * math.sin(a)), (x + 0.7 * s * math.cos(a), y - 2.2 * s, z + 0.7 * s * math.sin(a)),
              0.12, col, "glow")


def tentacle(o, pts, r0, r1):
    n = len(pts) - 1
    for k, (p, q) in enumerate(zip(pts, pts[1:])):
        r = r0 + (r1 - r0) * k / n
        o.seg(p, q, r, TENT, "speck")
        if k % 2 == 0 and k < n - 1:  # suckers on one side
            o.ell(((p[0] + q[0]) / 2, (p[1] + q[1]) / 2 - r * 0.6, (p[2] + q[2]) / 2), (r * 0.45, r * 0.35, r * 0.45), TENT2, "flat")


def build_sea():
    b = new("Sea_Buoys", "Sea", 0.5)
    for x, z, col in ((38, 60, RED), (-36, 100, RED), (52, 150, TEAL), (-40, 30, TEAL)):
        buoy(b, x, z, col)
    f = new("Sea_Floating", "Sea", 0.5)
    rng = random.Random(12)
    spots = [(-60, 120), (-30, 150), (60, 110), (75, 180), (-55, 240), (50, 260), (-25, 60), (30, 20), (-60, 160), (-48, 205)]
    for n, (x, z) in enumerate(spots):
        if n % 3 == 2:  # crate
            f.obox((x, SEA + 0.2, z), (1.3, 1.1, 1.3), rng.uniform(0, 3), WOOD, S_crate(WOOD))
            cobox("FloatCrate", (x, SEA + 0.2, z), (2.6, 2.2, 2.6), 0)
        else:  # barrel lying on its side
            ax = "x" if n % 2 else "z"
            if ax == "x":
                f.cyl((0, SEA + 0.1, z), 1.0, x - 1.4, x + 1.4, WOOD_DK, S_stripe(WOOD_DK, IRON, 0.8, "x"), axis="x")
            else:
                f.cyl((x, SEA + 0.1, 0), 1.0, z - 1.4, z + 1.4, WOOD_DK, S_stripe(WOOD_DK, IRON, 0.8, "z"), axis="z")
            cbox("FloatBarrel", (x - 1.4, SEA - 1, z - 1.4), (x + 1.4, SEA + 1.1, z + 1.4))
    f.cyl((-64, SEA + 0.2, 0), 1.3, 176, 176.6, RED, S_ang(RED, CREAM, -64, 0, 4, axis="z", cy=SEA + 0.2), axis="z", rin=0.7)  # lifebuoy
    j = new("Sea_Jellyfish", "Sea", 0.5)
    for n in range(16):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(55, 110)
        x, z = r * math.sin(a), 170 + r * math.cos(a)
        if abs(x) < 14 and z < 140:
            x += 30
        jelly(j, x, z, SEA - rng.uniform(1.4, 3.0), (G_TEAL, G_PURPLE, (255, 140, 220))[n % 3], rng.uniform(0.8, 1.5))
    # the old pier: two rows of rotten posts running out from nowhere, a few planks left, a sign
    pr = new("Sea_OldPier", "Sea", 0.5)
    for k in range(9):
        t = k / 8
        x, z = 58 + 30 * t, 25 + 50 * t
        for s in (-2.5, 2.5):
            h = 2 + hsh(k, int(s)) * 5
            if hsh(k, int(s), 3) < 0.15:
                continue
            pr.cyl((x + s * 0.86, 0, z - s * 0.5), 0.6, -8, SEA + h, WOOD_DK, "wood")
            ccyl("PierPost", x + s * 0.86, -8, z - s * 0.5, 8 + SEA + h, 1.2)
        if k in (1, 2, 5):
            pr.obox((x, SEA + 1.6, z), (3.2, 0.25, 1.0), math.atan2(30, 50) + math.pi / 2 + 0.1 * k, DECK, "speck")
    pr.box((86.6, SEA, 77), (87.0, SEA + 7, 77.4), WOOD_DK, "flat")
    pr.obox((86.8, SEA + 6, 77.2), (2.2, 1.0, 0.15), 0.4, CREAM, "speck")
    # tentacle wrapped round the east outer stilt (theta 105 deg) and one rising from the water further out
    tn = new("Sea_Tentacles", "Sea", 0.5)
    th = math.radians(105)
    sx_, sz_ = TX + 42 * math.sin(th), TZ + 42 * math.cos(th)
    pts = []
    for k in range(29):
        a = k * 0.55
        pts.append((sx_ + 2.6 * math.cos(a), SEA - 1 + k * 0.55, sz_ + 2.6 * math.sin(a)))
    pts.append((sx_ + 4, SEA + 16, sz_ - 1))
    pts.append((sx_ + 5.5, SEA + 15, sz_ - 2.5))
    tentacle(tn, pts, 1.3, 0.35)
    pts = []
    for k in range(16):
        t = k / 15
        pts.append((70 + 6 * t, SEA - 1 + 18 * math.sin(t * math.pi * 0.85), 120 + 14 * t))
    pts += [(77, SEA + 8, 135.5), (75.5, SEA + 9.5, 134), (76, SEA + 10.5, 132.5)]
    tentacle(tn, pts, 2.0, 0.4)
    cbox("Tentacle", (68, SEA - 1, 118), (74, SEA + 12, 128))
    tn.ell((66, SEA + 0.2, 113), (5, 0.4, 3), darker(TENT, 0.6), "flat")  # a dark shape under the water
    # fog banks: low flat clouds sitting on the water near the edges (Studio makes them see-through: names containing "Fog")
    fg = new("Sea_Fog", "Sea", 2.0)
    for n in range(9):
        a = (n + 0.3) * 2 * math.pi / 9
        r = 150 + (n % 3) * 12
        x, z = r * math.sin(a), 170 + r * math.cos(a)
        fg.ell((x, SEA + 3, z), (rng.uniform(16, 26), rng.uniform(4, 6), rng.uniform(10, 16)), (190, 200, 214), "flat")
        fg.ell((x + 6, SEA + 6, z + 3), (rng.uniform(8, 12), 3, rng.uniform(6, 9)), (190, 200, 214), "flat")


def export():
    for nm, (x, z) in (("Anchor_A", (-150, -150)), ("Anchor_B", (150, 400))):
        a = new(nm, "Anchors", 1.0)
        a.box((x, 0, z), (x + 1, 1, z + 1), (255, 0, 255), "flat")
    meshes = []
    for n, o in enumerate(mc.OBJS):
        grid = mc.voxelize(o, n + 301)
        plain = {k for k, (pp, _) in grid.items() if not pp}
        by_part = {}
        for key, (part, col) in grid.items():
            by_part.setdefault(part, {})[key] = col
        for part in sorted(by_part):
            cells = by_part[part]
            quads = mc.emit(cells, set(cells) if part else plain, o.v, o.skip_down)
            base = o.name + ("_" + part if part else "")
            if len(quads) * 2 <= mc.TRI_CAP:
                meshes.append((base, o, part, quads))
                continue
            ks = sorted({k[0] for k in cells})
            nch = 2
            while True:
                bounds = [ks[int(len(ks) * c / nch)] for c in range(nch)] + [ks[-1] + 1]
                chunks = [mc.emit({k: col for k, col in cells.items() if bounds[c] <= k[0] < bounds[c + 1]}, set(cells) if part else plain, o.v,
                                  o.skip_down) for c in range(nch)]
                if all(len(q) * 2 <= mc.TRI_CAP for q in chunks):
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
    img = bpy.data.images.new("LighthouseExtrasPalette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        cx, cy = (i % cols) * block, (i // cols) * block
        for yy in range(cy, cy + block):
            for xx in range(cx, cx + block):
                q = (yy * cols * block + xx) * 4
                px[q:q + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("LighthouseExtrasPalette")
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

    colls, info = {}, {}
    for name, o, part, quads in meshes:
        pts = [v for quad, _ in quads for v in quad]
        lo = [min(pt[a] for pt in pts) for a in range(3)]
        hi = [max(pt[a] for pt in pts) for a in range(3)]
        center = [(lo[a] + hi[a]) / 2 for a in range(3)]
        verts, faces, uvs = [], [], []
        for quad, col in quads:
            u = (0.5, 0.5) if part else ((index[col] % cols + 0.5) / cols, (index[col] // cols + 0.5) / rows)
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
        ent = {"section": o.section, "object": o.name, "center": [round(x, 4) for x in center], "size": [round(hi[a] - lo[a], 4) for a in range(3)],
               "tris": len(faces) * 2}
        if part:
            ent["glow"] = part[5:]
        info[name] = ent
    os.makedirs(os.path.join(ART, "blender"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "lighthouse_extras.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "lighthouse_extras.glb"), export_format="GLB", export_yup=True)
    with open(os.path.join(ART, "glb", "lighthouse_extras.json"), "w") as fh:
        json.dump({"meshes": info, "colliders": COLLIDERS, "lights": LIGHTS, "markers": [list(m) for m in MARKERS],
                   "notes": "Roblox world studs (the lighthouse map is at the origin). Meshes whose name contains Fog are see-through."}, fh, indent=1)
    tot = 0
    for k, x in info.items():
        tot += x["tris"]
        print("MAKE", k, x["center"], x["size"], x["tris"])
    print("MAKE total tris", tot, "meshes", len(info), "colliders", len(COLLIDERS), "lights", len(LIGHTS), "markers", len(MARKERS))


if __name__ == "__main__":
    build_island()
    build_basement()
    build_sea()
    export()
