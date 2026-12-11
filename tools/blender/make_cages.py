"""More cages for Paranormal Pets (pets pass, 2026-12-11): the cage tells you how rare the pet inside is before you even see it.
  Crate     Common, lighthouse   an old wooden fish crate: plank slats, rope round the corners, a little iron padlock
  Circus    Common, carnival     a circus wagon: red and gold, striped canopy with a star on top, wagon wheels
  (Iron)    Rare                 the first iron vault cage (make_cage.py, ReplicatedStorage.Models.Cage) stays as it is
  Crystal   Epic                 a moonstone cage: dark stone, glowing purple crystal bars, a moon on the roof
  Golden    Legendary            a royal golden birdcage: domed roof, velvet cushion, glowing gems, a big jewelled lock
Moonlit pets get at least a Crystal cage and Rainbow pets a Golden one (Config/Cages.Styles).

Run:  python -I tools/blender/make_cages.py -- <projectDir>    (or blender --background --python ... -- <projectDir>)
Writes under <projectDir>/art: blender/cages/<Style>.blend, glb/cages/<Style>.glb and glb/cages/cages_all.glb (all four, side by side).
Mesh names (tools/blender/cages_template.lua finds them): <Style>_CageFrame, <Style>_CageDoor, <Style>_CageLock, <Style>_CageDial,
<Style>_CageGem (Neon), and optional <Style>_CageGlow (Neon, part of the frame).
Same contract as make_cage.py so CageService needs no new parts: floor centre (0, 0, 0), inside 5 x 5 wide and 5 tall on a 0.5 plinth, the
frame's footprint exactly 6 x 6 (x and z in -3..3, nothing below y = 0), door on the FRONT (-Z) with its hinge on the left edge (x = -2.5),
lock hanging in front of the door at about (1.5, 2.5, -3.1).
"""
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_carnival as mc  # noqa: E402  (voxel engine + palette; its main() does not run on import)
from make_carnival import IRON, RUST, S_stripe, WOOD, WOOD_DK  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROJECT = os.path.abspath(argv[0] if argv else ".")
ART = os.path.join(PROJECT, "art")

W, H, BASE = 2.5, 5.0, 0.5
TOP = BASE + H
V = 0.25
LX, LY, LZ = W - 1.0, BASE + 2.0, -W - 0.25  # lock centre x, y, and the door's front face z

ROPE = (196, 160, 104)
ROPE_DK = (150, 116, 70)
PLANK = (136, 104, 72)
PLANK_DK = (96, 72, 50)
BRASS = (196, 150, 70)
BRASS_DK = (130, 96, 46)
CREAM = (232, 220, 190)
CIRCUS_RED = (186, 40, 52)
CIRCUS_RED_DK = (128, 26, 38)
CIRCUS_GOLD = (232, 182, 64)
CIRCUS_WHITE = (240, 232, 214)
STONE = (58, 52, 76)
STONE_DK = (38, 34, 52)
CRYSTAL = (178, 120, 255)
CRYSTAL_LT = (226, 196, 255)
SILVER = (196, 206, 224)
GOLD = (240, 190, 70)
GOLD_DK = (178, 128, 40)
VELVET = (150, 30, 70)
G_PURPLE = (190, 120, 255)
G_TEAL = (90, 255, 210)
G_WARM = (255, 214, 100)
G_RUBY = (255, 70, 110)
G_MOON = (214, 232, 255)


def snap(a):
    return round(a / V) * V


def bars_x(o, z0, z1, x0, x1, y0, y1, col, shade="speck", step=0.75):
    x = x0 + 0.5
    while x < x1 - 0.3:
        lo = snap(x)
        o.box((lo + 0.01, y0, z0), (lo + V - 0.01, y1, z1), col, shade)
        x += step


def bars_z(o, x0, x1, z0, z1, y0, y1, col, shade="speck", step=0.75):
    z = z0 + 0.5
    while z < z1 - 0.3:
        lo = snap(z)
        o.box((x0, y0, lo + 0.01), (x1, y1, lo + V - 0.01), col, shade)
        z += step


def padlock(name, body, body_dk, shackle, dial_face, dial_mid, notch, gem_col, big=1.0):
    """The lock, dial and gem meshes every style needs (sizes match make_cage.py so the unlock animation lines up)."""
    lk = mc.new(name + "_CageLock", "Cage", V)
    s = big
    lk.box((LX - 1.1 * s, LY - 1.1 * s, LZ - 0.75), (LX + 1.1 * s, LY + 0.9 * s, LZ), body, "speck")
    lk.box((LX - 1.1 * s, LY - 1.1 * s, LZ - 0.75), (LX + 1.1 * s, LY - 0.85 * s, LZ), body_dk, "flat")
    lk.cyl((LX, LY + 0.9 * s, LZ - 0.375), 0.9 * s, LZ - 0.5, LZ - 0.25, shackle, "flat", axis="z", rin=0.55 * s, ang=(0, 180))
    dial = mc.new(name + "_CageDial", "Cage", V)
    dial.cyl((LX, LY - 0.1, 0), 0.75, LZ - 1.0, LZ - 0.75, dial_face, "flat", axis="z", rin=0.5)
    dial.cyl((LX, LY - 0.1, 0), 0.5, LZ - 1.0, LZ - 0.75, dial_mid, "flat", axis="z")
    dial.box((LX, LY + 0.15, LZ - 1.25), (LX + 0.25, LY + 0.6, LZ - 1.0), notch, "flat")
    gem = mc.new(name + "_CageGem", "Cage", V)
    gy = snap(LY + 0.5 * s)
    gem.box((LX - 0.25, gy, LZ - 1.0), (LX + 0.25, gy + 0.25, LZ - 0.75), gem_col, "flat")


def door_frame(d, col, shade="speck"):
    z0, z1 = -W - 0.25, -W
    d.box((-W, BASE, z0), (-W + 0.5, TOP - 0.25, z1), col, shade)
    d.box((W - 0.5, BASE, z0), (W, TOP - 0.25, z1), col, shade)
    d.box((-W, BASE, z0), (W, BASE + 0.5, z1), col, shade)
    d.box((-W, TOP - 0.75, z0), (W, TOP - 0.25, z1), col, shade)
    return z0, z1


# ---------------------------------------------------------------- Crate (Common, lighthouse)
def crate():
    f = mc.new("Crate_CageFrame", "Cage", V)
    f.box((-3, 0, -3), (3, BASE, 3), PLANK, S_stripe(PLANK, PLANK_DK, 0.5, "x"))
    for sx in (-1, 1):  # corner posts: thick planks
        for sz in (-1, 1):
            cx, cz = sx * 2.75, sz * 2.75
            f.box((cx - 0.25, BASE, cz - 0.25), (cx + 0.25, TOP, cz + 0.25), PLANK_DK, "wood")
            for y in (BASE + 0.6, TOP - 0.9):  # rope lashings round each post
                f.box((cx - 0.25 - 0.01, y, cz - 0.25 - 0.01), (cx + 0.25 + 0.01, y + 0.5, cz + 0.25 + 0.01), ROPE, S_stripe(ROPE, ROPE_DK, 0.25, "xz"))
    # roof: planks running front to back, with a gap, and a coil of rope on top
    x = -3.0
    while x < 3.0:
        f.box((x, TOP, -3), (min(x + 0.75, 3), TOP + 0.5, 3), PLANK if int((x + 3) / 0.75) % 2 else PLANK_DK, "wood")
        x += 0.75
    f.cyl((0.8, TOP + 0.5, 0.6), 0.9, TOP + 0.5, TOP + 0.75, ROPE, "speck", rin=0.4)
    f.cyl((0.8, TOP + 0.75, 0.6), 0.6, TOP + 0.75, TOP + 1.0, ROPE_DK, "speck", rin=0.3)
    # three slatted walls: horizontal planks with see-through gaps
    for y in [BASE + 0.25 + n * 1.0 for n in range(5)]:
        f.box((-W, y, W), (W, y + 0.5, W + 0.25), PLANK, "wood")
        f.box((-W - 0.25, y, -W), (-W, y + 0.5, W), PLANK, "wood")
        f.box((W, y, -W), (W + 0.25, y + 0.5, W), PLANK, "wood")
    f.box((-W, TOP - 0.25, -W - 0.25), (W, TOP, -W), PLANK_DK, "wood")

    d = mc.new("Crate_CageDoor", "Cage", V)  # slatted door: vertical planks with gaps
    z0, z1 = door_frame(d, PLANK_DK, "wood")
    bars_x(d, z0, z1, -W + 0.25, W - 0.25, BASE + 0.5, TOP - 0.75, PLANK, "wood", step=1.0)
    d.box((-W, BASE + 2.2, z0), (W, BASE + 2.45, z1), PLANK_DK, "wood")
    for y in (BASE + 0.8, TOP - 1.4):  # leather strap hinges
        d.box((-W - 0.25, y, z0 - 0.1), (-W + 0.75, y + 0.5, z1 + 0.1), (90, 56, 40), "flat")
    padlock("Crate", IRON, (30, 28, 36), RUST, (180, 150, 110), IRON, (230, 200, 90), G_TEAL, big=0.8)
    g = mc.new("Crate_CageGlow", "Cage", V)  # a little ship's lantern hanging from the roof corner
    g.box((-2.5, TOP - 1.5, -2.5), (-2.0, TOP - 1.0, -2.0), G_WARM, "glow")


# ---------------------------------------------------------------- Circus wagon (Common, carnival)
def circus():
    f = mc.new("Circus_CageFrame", "Cage", V)
    f.box((-3, 0, -3), (3, BASE, 3), CIRCUS_RED_DK, "speck")
    f.box((-3, BASE - 0.25, -3), (3, BASE, 3), CIRCUS_GOLD, "speck")
    for sx in (-1, 1):  # wagon wheels on the sides (inside the footprint, above the floor)
        for wz in (-1.75, 1.75):
            x0, x1 = (2.75, 3.0) if sx > 0 else (-3.0, -2.75)
            f.cyl((0, 0.9, wz), 0.9, x0, x1, CIRCUS_GOLD, "flat", axis="x", rin=0.6)
            f.cyl((0, 0.9, wz), 0.25, x0, x1, CIRCUS_RED, "flat", axis="x")
            for a in range(4):
                ang = a * math.pi / 4
                f.seg(((x0 + x1) / 2, 0.9 - math.sin(ang) * 0.65, wz - math.cos(ang) * 0.65),
                      ((x0 + x1) / 2, 0.9 + math.sin(ang) * 0.65, wz + math.cos(ang) * 0.65), 0.1, CIRCUS_GOLD, "flat")
    for sx in (-1, 1):  # twisty red-and-gold corner poles
        for sz in (-1, 1):
            cx, cz = sx * 2.75, sz * 2.75
            f.box((cx - 0.25, BASE, cz - 0.25), (cx + 0.25, TOP, cz + 0.25), CIRCUS_RED, S_stripe(CIRCUS_RED, CIRCUS_GOLD, 0.5, "y"))
    # golden bars on three sides, with a red top and bottom rail
    bars_x(f, W, W + 0.25, -W, W, BASE, TOP, CIRCUS_GOLD)
    bars_z(f, -W - 0.25, -W, -W, W, BASE + 1.4, TOP, CIRCUS_GOLD)  # sides start above the wheels
    bars_z(f, W, W + 0.25, -W, W, BASE + 1.4, TOP, CIRCUS_GOLD)
    for x0, x1 in ((-W - 0.25, -W), (W, W + 0.25)):
        f.box((x0, BASE, -W), (x1, BASE + 1.4, W), CIRCUS_RED, "speck")
    for y in (BASE + 1.4, TOP - 0.5):
        f.box((-W, y, W), (W, y + 0.25, W + 0.25), CIRCUS_RED, "speck")
        f.box((-W - 0.25, y, -W), (-W, y + 0.25, W), CIRCUS_RED, "speck")
        f.box((W, y, -W), (W + 0.25, y + 0.25, W), CIRCUS_RED, "speck")
    # striped canopy roof: a flat lid, then a peaked tent, scalloped edge
    f.box((-3, TOP, -3), (3, TOP + 0.25, 3), CIRCUS_RED, "speck")
    f.cone(0, 0, TOP + 0.25, TOP + 2.25, 3.0, 0.3, CIRCUS_RED, mc.S_ang(CIRCUS_RED, CIRCUS_WHITE, 0, 0, 8))
    for a in range(16):
        ang = a / 16 * 2 * math.pi
        if a % 2 == 0:
            f.box((math.cos(ang) * 2.5 - 0.25, TOP - 0.25, math.sin(ang) * 2.5 - 0.25), (math.cos(ang) * 2.5 + 0.25, TOP, math.sin(ang) * 2.5 + 0.25), CIRCUS_WHITE, "flat")
    f.box((-W, TOP - 0.25, -W - 0.25), (W, TOP, -W), CIRCUS_RED, "speck")

    d = mc.new("Circus_CageDoor", "Cage", V)
    z0, z1 = door_frame(d, CIRCUS_RED)
    bars_x(d, z0, z1, -W + 0.25, W - 0.25, BASE + 0.5, TOP - 0.75, CIRCUS_GOLD)
    d.box((-W, BASE + 2.2, z0), (W, BASE + 2.45, z1), CIRCUS_RED, "speck")
    d.box((-1.0, TOP - 1.25, z0 - 0.05), (1.0, TOP - 0.75, z1), CIRCUS_GOLD, "flat")  # name plate
    for y in (BASE + 0.8, TOP - 1.4):
        d.box((-W - 0.25, y, z0 - 0.1), (-W + 0.25, y + 0.5, z1 + 0.1), CIRCUS_GOLD, "flat")
    padlock("Circus", CIRCUS_GOLD, (170, 120, 40), CIRCUS_RED_DK, CIRCUS_WHITE, CIRCUS_RED, CIRCUS_RED_DK, G_RUBY)
    g = mc.new("Circus_CageGlow", "Cage", V)  # star on the tent peak + a ring of bulbs round the canopy
    g.box((-0.25, TOP + 2.25, -0.25), (0.25, TOP + 3.25, 0.25), G_WARM, "glow")
    g.box((-0.75, TOP + 2.5, -0.25), (0.75, TOP + 3.0, 0.25), G_WARM, "glow")
    for a in range(16):
        ang = a / 16 * 2 * math.pi + math.pi / 16
        g.box((math.cos(ang) * 2.75 - 0.13, TOP + 0.25, math.sin(ang) * 2.75 - 0.13), (math.cos(ang) * 2.75 + 0.13, TOP + 0.5, math.sin(ang) * 2.75 + 0.13), G_WARM, "glow")


# ---------------------------------------------------------------- Crystal (Epic)
def crystal():
    f = mc.new("Crystal_CageFrame", "Cage", V)
    f.box((-3, 0, -3), (3, BASE, 3), STONE, "speck")
    f.box((-3, BASE - 0.25, -3), (3, BASE, 3), STONE_DK, "speck")
    for sx in (-1, 1):  # stone pillars topped with crystal points
        for sz in (-1, 1):
            cx, cz = sx * 2.75, sz * 2.75
            f.box((cx - 0.25, BASE, cz - 0.25), (cx + 0.25, TOP, cz + 0.25), STONE, "speck")
            f.box((cx - 0.25, BASE, cz - 0.25), (cx + 0.25, BASE + 0.5, cz + 0.25), STONE_DK, "speck")
    f.box((-3, TOP, -3), (3, TOP + 0.5, 3), STONE, "speck")
    f.box((-2.5, TOP + 0.5, -2.5), (2.5, TOP + 0.75, 2.5), STONE_DK, "speck")
    f.box((-W, TOP - 0.25, -W - 0.25), (W, TOP, -W), STONE, "speck")
    for y in (BASE + 0.25, TOP - 0.5):  # stone rails top and bottom of each wall
        f.box((-W, y, W), (W, y + 0.25, W + 0.25), STONE_DK, "speck")
        f.box((-W - 0.25, y, -W), (-W, y + 0.25, W), STONE_DK, "speck")
        f.box((W, y, -W), (W + 0.25, y + 0.25, W), STONE_DK, "speck")
    d = mc.new("Crystal_CageDoor", "Cage", V)
    z0, z1 = door_frame(d, STONE)
    bars_x(d, z0, z1, -W + 0.25, W - 0.25, BASE + 0.5, TOP - 0.75, CRYSTAL_LT, "flat")
    d.box((-W, BASE + 2.2, z0), (W, BASE + 2.45, z1), STONE_DK, "speck")
    for y in (BASE + 0.8, TOP - 1.4):
        d.box((-W - 0.25, y, z0 - 0.1), (-W + 0.25, y + 0.5, z1 + 0.1), SILVER, "flat")
    padlock("Crystal", SILVER, (130, 140, 170), STONE_DK, STONE_DK, CRYSTAL, G_PURPLE, G_PURPLE)
    g = mc.new("Crystal_CageGlow", "Cage", V)  # glowing crystal bars, pillar tips, roof moon, floor runes
    bars_x(g, W, W + 0.25, -W, W, BASE + 0.5, TOP - 0.5, G_PURPLE, "glow")
    bars_z(g, -W - 0.25, -W, -W, W, BASE + 0.5, TOP - 0.5, G_PURPLE, "glow")
    bars_z(g, W, W + 0.25, -W, W, BASE + 0.5, TOP - 0.5, G_PURPLE, "glow")
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * 2.75, sz * 2.75
            g.box((cx - 0.25, TOP + 0.5, cz - 0.25), (cx + 0.25, TOP + 1.25, cz + 0.25), G_PURPLE, "glow")
            g.box((cx - 0.13, TOP + 1.25, cz - 0.13), (cx + 0.13, TOP + 1.75, cz + 0.13), G_PURPLE, "glow")
    cy = TOP + 2.3  # a crescent moon standing on the roof, facing out the front
    for i in range(-5, 6):
        for j in range(-5, 6):
            x, y = (i + 0.5) * V, (round(cy / V) + j + 0.5) * V
            if math.hypot(x, y - cy) <= 1.2 and math.hypot(x - 0.55, y - cy - 0.2) > 0.95:
                g.box((x - V / 2 + 0.01, y - V / 2 + 0.01, -0.24), (x + V / 2 - 0.01, y + V / 2 - 0.01, 0.24), G_MOON, "glow")
    g.box((-0.5, TOP + 0.75, -0.25), (0.25, TOP + 1.25, 0.25), G_MOON, "glow")


# ---------------------------------------------------------------- Golden birdcage (Legendary)
def golden():
    f = mc.new("Golden_CageFrame", "Cage", V)
    f.box((-3, 0, -3), (3, BASE, 3), GOLD_DK, "speck")
    f.box((-3, BASE - 0.25, -3), (3, BASE, 3), GOLD, "speck")
    f.box((-2.25, BASE, -2.25), (2.25, BASE + 0.25, 2.25), VELVET, "speck")  # velvet cushion
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * 2.75, sz * 2.75
            f.box((cx - 0.25, BASE, cz - 0.25), (cx + 0.25, TOP, cz + 0.25), GOLD, "speck")
            f.ell((cx, BASE + 0.35, cz), (0.35, 0.35, 0.35), GOLD_DK, "speck")
    bars_x(f, W, W + 0.25, -W, W, BASE, TOP, GOLD, step=0.6)
    bars_z(f, -W - 0.25, -W, -W, W, BASE, TOP, GOLD, step=0.6)
    bars_z(f, W, W + 0.25, -W, W, BASE, TOP, GOLD, step=0.6)
    for y in (BASE + 1.0, BASE + 3.0, TOP - 0.5):
        f.box((-W, y, W), (W, y + 0.25, W + 0.25), GOLD_DK, "speck")
        f.box((-W - 0.25, y, -W), (-W, y + 0.25, W), GOLD_DK, "speck")
        f.box((W, y, -W), (W + 0.25, y + 0.25, W), GOLD_DK, "speck")
    f.box((-3, TOP, -3), (3, TOP + 0.25, 3), GOLD, "speck")
    f.box((-W, TOP - 0.25, -W - 0.25), (W, TOP, -W), GOLD, "speck")
    for n in range(6):  # birdcage dome: stepped golden rings ...
        r = 2.75 * math.cos(math.asin(n / 6.0))
        y = TOP + 0.25 + n * 0.35
        f.cyl((0, 0, 0), r, y, y + 0.25, GOLD if n % 2 else GOLD_DK, "speck", rin=max(r - 0.3, 0.0))
    for a in range(8):  # ... held by eight curved ribs
        ang = a / 8 * 2 * math.pi
        for n in range(6):
            r0, r1 = 2.75 * math.cos(math.asin(n / 6.0)), 2.75 * math.cos(math.asin(min(n + 1, 6) / 6.0))
            f.seg((math.cos(ang) * r0, TOP + 0.37 + n * 0.35, math.sin(ang) * r0), (math.cos(ang) * r1, TOP + 0.37 + (n + 1) * 0.35, math.sin(ang) * r1), 0.13, GOLD, "speck")
    f.cyl((0, TOP + 2.25, 0), 0.75, TOP + 2.0, TOP + 2.5, GOLD_DK, "speck")
    f.cyl((0, TOP + 3.2, 0), 0.6, -0.13, 0.13, GOLD, "flat", axis="z", rin=0.35)  # hanging ring
    d = mc.new("Golden_CageDoor", "Cage", V)
    z0, z1 = door_frame(d, GOLD)
    bars_x(d, z0, z1, -W + 0.25, W - 0.25, BASE + 0.5, TOP - 0.75, GOLD, step=0.6)
    d.box((-W, BASE + 2.2, z0), (W, BASE + 2.45, z1), GOLD_DK, "speck")
    d.cyl((0, TOP - 1.6, 0), 0.6, z0 - 0.05, z1, GOLD_DK, "flat", axis="z", rin=0.35)  # curl ornament
    for y in (BASE + 0.8, TOP - 1.4):
        d.box((-W - 0.25, y, z0 - 0.1), (-W + 0.25, y + 0.5, z1 + 0.1), GOLD_DK, "flat")
    padlock("Golden", GOLD, GOLD_DK, GOLD_DK, CREAM, VELVET, GOLD_DK, G_RUBY, big=1.1)
    g = mc.new("Golden_CageGlow", "Cage", V)  # gems on the corner knobs, the crown, and round the plinth
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.box((sx * 2.75 - 0.25, TOP + 0.25, sz * 2.75 - 0.25), (sx * 2.75 + 0.25, TOP + 0.75, sz * 2.75 + 0.25), G_RUBY, "glow")
    g.box((-0.25, TOP + 2.5, -0.25), (0.25, TOP + 2.75, 0.25), G_WARM, "glow")


STYLES = [("Crate", crate), ("Circus", circus), ("Crystal", crystal), ("Golden", golden)]


def export_style(objs, offset_x=0.0):
    """Voxelizes the style's objects and links them into the scene (Blender coords), each object's origin at its box centre."""
    meshes = []
    for n, o in enumerate(objs):
        grid = mc.voxelize(o, n + 951)
        if o.name.endswith("_CageGlow"):  # one Neon mesh per glow colour: <Style>_CageGlow_<hex>
            groups = {}
            for k, (pp, col) in grid.items():
                groups.setdefault(o.name + "_" + mc.hexof(col), {})[k] = col
        else:
            groups = {o.name: {k: col for k, (_, col) in grid.items()}}
        for name, cells in sorted(groups.items()):
            meshes.append((name, mc.emit(cells, set(cells), o.v, o.skip_down)))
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
        xs = [p[0] for q, _ in quads for p in q]
        ys = [p[1] for q, _ in quads for p in q]
        zs = [p[2] for q, _ in quads for p in q]
        c = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (min(zs) + max(zs)) / 2)
        verts, faces, uvs = [], [], []
        for quad, col in quads:
            u = ((index[col] % cols + 0.5) / cols, (index[col] // cols + 0.5) / rows)
            base = len(verts)
            for p in quad:
                verts.append((p[0] - c[0], -(p[2] - c[2]), p[1] - c[1]))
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
        ob = bpy.data.objects.new(name, me)
        ob.location = (c[0] + offset_x, -c[2], c[1])
        bpy.context.scene.collection.objects.link(ob)
        tris = len(faces) * 2
        assert tris < 19000, f"{name}: {tris} triangles"
        print("MAKE", name, tris, "tris")


def main():
    os.makedirs(os.path.join(ART, "blender", "cages"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb", "cages"), exist_ok=True)
    built = []
    for style, fn in STYLES:
        mc.OBJS.clear()
        fn()
        objs = list(mc.OBJS)
        built.append(objs)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        export_style(objs)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "cages", style + ".blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "cages", style + ".glb"), export_format="GLB", export_yup=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n, objs in enumerate(built):
        export_style(objs, offset_x=n * 10.0)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "cages", "cages_all.glb"), export_format="GLB", export_yup=True)


if __name__ == "__main__":
    main()
