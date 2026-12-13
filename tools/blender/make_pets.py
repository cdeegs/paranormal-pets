"""The big pet roster for Paranormal Pets (pets pass, 2026-12-11): 14 new voxel pets (7 for the lighthouse, 7 for the carnival) plus two
rare variants of every pet (Moonlit and Rainbow), all built from code in the same chunky voxel style as make_creatures.py.

Run:  blender --background --factory-startup --python tools/blender/make_pets.py -- <projectDir> [--only Id,Id]
 (or with pip bpy:  python -I tools/blender/make_pets.py -- <projectDir>)
Writes, under <projectDir>/art:
  blender/pets/<Id>.blend   one file per pet (edit freely, then re-export that pet's glb from Blender)
  glb/pets/<Id>.glb         one pet per file
  glb/pets/pets_all.glb     every new pet and variant in one file (one Studio import: ServerStorage.PetArt)
  glb/pets/pets_all.json    each mesh's box in Roblox studs (center, size), triangle count, and each pet's height

Meshes are named <Id>_Body and <Id>_Glow_<hex> (Glow = Neon in Studio, one colour each). Every pet stands on y = 0, centred on x = z = 0,
facing -Z (Roblox front), 1 unit = 1 stud. tools/blender/pets_template.lua turns them into ReplicatedStorage.Models.Creatures.<Id>.

Variants (the ids must match Config/Creatures):
  Moonlit<Id>   icy moon-blue fur, pale glowing sparkles floating round it
  Rainbow<Id>   rainbow bands from paws to ears, rainbow sparkles
The four first pets (Sheet Pup, Moth Bunny, Pumpkin Hound, GL1TCH Kitten) keep their rigged art in Studio: only their variants are made
here (the GL1TCH Kitten has none, it is the Secret). Art direction: dark, spooky but kid-friendly; big shiny eyes, rosy cheeks.
"""
import colorsys
import json
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_creatures as cr  # noqa: E402  (prims + voxelizer; its main() only runs as a script)
import make_carnival as mc  # noqa: E402  (merged-face mesher)
from make_creatures import box, ell, rbox  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = None
if "--only" in argv:
    i = argv.index("--only")
    ONLY = set(argv[i + 1].split(","))
    argv = argv[:i] + argv[i + 2:]
PROJECT = os.path.abspath(argv[0] if argv else ".")
ART = os.path.join(PROJECT, "art")

cr.COLORS.update({
    "JELLY": (120, 225, 225), "JELLYDK": (70, 160, 190), "DUCK": (255, 214, 90), "BEAK": (255, 150, 40), "WAX": (245, 236, 214),
    "SHELL": (238, 196, 170), "SHELLDK": (196, 128, 110), "HAMSTER": (232, 172, 112), "FOG": (205, 210, 222), "FOGDK": (140, 146, 166),
    "SEAL": (214, 222, 236), "SEALDK": (150, 166, 190), "TURTLE": (110, 180, 120), "TSHELL": (64, 112, 84), "IRONK": (70, 70, 88),
    "WEED": (60, 150, 90), "KRAKEN": (150, 86, 206), "KRAKENLT": (214, 160, 244), "NAVY": (40, 46, 90), "BALLOON": (236, 64, 76),
    "BALLOONLT": (255, 140, 150), "POPCORN": (255, 246, 214), "STRIPE": (226, 52, 60), "CANDY": (255, 176, 214), "CANDYBLUE": (150, 210, 255),
    "POODLE": (246, 244, 252), "RUFF": (120, 210, 255), "CLOWNRED": (240, 40, 50), "BAT": (98, 70, 140), "BATLT": (150, 120, 196),
    "TICKET": (250, 214, 110), "PONY": (196, 240, 226), "MANE": (255, 150, 200), "POLE": (226, 176, 60), "LION": (244, 186, 92),
    "LIONMANE": (206, 104, 44), "HATRED": (180, 36, 60), "GOLDC": (255, 206, 70), "TEALC": (60, 220, 210), "MOONC": (220, 236, 255),
    "SOFTBLACK": (54, 48, 72),
})


# ---------------------------------------------------------------- shared bits
def face(P, part, y, z, spread=0.16, w=0.16, h=0.2, cheeks=True, mouth=True):
    """Big shiny eyes (2 highlights each), rosy cheeks and a tiny mouth on a face whose front is at z."""
    for sx in (-1, 1):
        P += [box(part, (sx * spread, y, z), (w, h, 0.1), "INK", "flat"),
              box(part, (sx * spread - w * 0.22, y + h * 0.22, z - 0.05), (w * 0.4, w * 0.4, 0.05), "WHITE", "flat"),
              box(part, (sx * spread + w * 0.25, y - h * 0.25, z - 0.05), (w * 0.2, w * 0.2, 0.05), "WHITE", "flat")]
        if cheeks:
            P.append(box(part, (sx * (spread + w * 0.9), y - h * 0.55, z + 0.01), (w * 0.7, h * 0.3, 0.08), "PINK", "flat"))
    if mouth:
        P.append(box(part, (0, y - h * 0.75, z), (w * 0.5, 0.05, 0.06), "INK", "flat"))
    return P


# ---------------------------------------------------------------- lighthouse pets
def jelly_kitty():
    """Common. A kitten whose head is a glowing jellyfish bell; wiggly tentacles for legs."""
    P = []
    P += [ell("Body", (0, 0.72, 0), (0.42, 0.34, 0.42), "JELLY"),
          ell("Body", (0, 0.55, 0), (0.4, 0.1, 0.4), "JELLYDK", "flat")]
    for sx in (-1, 1):  # cat ears on the bell
        P += [box("Body", (sx * 0.24, 1.04, -0.02), (0.16, 0.14, 0.14), "JELLY"), box("Body", (sx * 0.26, 1.13, -0.02), (0.09, 0.08, 0.1), "JELLY")]
    face(P, "Body", 0.72, -0.41, spread=0.15, w=0.15, h=0.18)
    for a in range(8):  # dangly tentacles
        ang = a / 8 * 2 * math.pi
        x, z = math.sin(ang) * 0.26, math.cos(ang) * 0.26
        for n in range(4):
            wig = 0.04 * math.sin(n * 1.7 + a)
            P.append(box("Body", (x + wig, 0.42 - n * 0.11, z + wig), (0.08, 0.12, 0.08), "JELLY" if n % 2 else "JELLYDK", "flat"))
    P += [box("Glow_78ffe6", (sx * 0.18, 0.9, 0.18), (0.08, 0.08, 0.08), "TEALC", "flat") for sx in (-1, 1)]
    P.append(box("Glow_78ffe6", (0, 0.98, 0.08), (0.1, 0.1, 0.1), "TEALC", "flat"))
    return P, 0.05


def lantern_duckling():
    """Common. A fluffy ghost duckling wearing a little candle lantern hat."""
    P = []
    P += [ell("Body", (0, 0.34, 0.08), (0.36, 0.3, 0.4), "DUCK"),
          ell("Body", (0, 0.76, -0.12), (0.27, 0.26, 0.26), "DUCK"),
          ell("Body", (0, 0.3, 0.5), (0.14, 0.12, 0.1), "DUCK")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.34, 0.4, 0.12), (0.06, 0.18, 0.24), "DUCK"),
              rbox("Body", (sx * 0.14, 0.04, -0.06), (0.18, 0.08, 0.26), 0.03, "BEAK", "flat")]
    P += [rbox("Body", (0, 0.68, -0.42), (0.24, 0.1, 0.18), 0.04, "BEAK", "flat")]
    face(P, "Body", 0.82, -0.36, spread=0.12, w=0.12, h=0.15, mouth=False)
    # tiny lantern hat: iron cap, glass, candle flame
    P += [box("Body", (0, 1.02, -0.1), (0.26, 0.05, 0.26), "IRONK", "flat"),
          box("Body", (0, 1.22, -0.1), (0.2, 0.05, 0.2), "IRONK", "flat"),
          box("Body", (0, 1.3, -0.1), (0.06, 0.1, 0.06), "IRONK", "flat")]
    for sx in (-1, 1):
        for sz in (-1, 1):
            P.append(box("Body", (sx * 0.09, 1.12, -0.1 + sz * 0.09), (0.04, 0.16, 0.04), "IRONK", "flat"))
    P += [box("Body", (0, 1.08, -0.1), (0.07, 0.07, 0.07), "WAX", "flat"), box("Glow_ffc850", (0, 1.15, -0.1), (0.06, 0.09, 0.06), "GOLDC", "flat")]
    return P, 0.05


def hermit_hamster():
    """Common. A round hamster living in a spiral sea shell."""
    P = []
    P += [ell("Body", (0, 0.5, 0.2), (0.4, 0.42, 0.42), "SHELL", "ridge"),
          ell("Body", (0, 0.86, 0.32), (0.22, 0.2, 0.22), "SHELL", "ridge"),
          ell("Body", (0, 1.05, 0.4), (0.1, 0.1, 0.1), "SHELLDK"),
          ell("Body", (0, 0.42, -0.18), (0.32, 0.3, 0.28), "HAMSTER"),
          ell("Body", (0, 0.36, -0.36), (0.2, 0.16, 0.1), "CREAM", "flat")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.22, 0.7, -0.22), (0.08, 0.08, 0.05), "HAMSTER"), ell("Body", (sx * 0.22, 0.7, -0.25), (0.05, 0.05, 0.03), "PINK", "flat"),
              rbox("Body", (sx * 0.14, 0.04, -0.34), (0.12, 0.08, 0.12), 0.03, "PINK", "flat"),
              box("Body", (sx * 0.1, 0.3, -0.44), (0.08, 0.06, 0.06), "PINK", "flat")]  # little hands
    face(P, "Body", 0.5, -0.44, spread=0.12, w=0.12, h=0.14, mouth=False)
    P.append(box("Body", (0, 0.42, -0.47), (0.06, 0.04, 0.04), "PINK", "flat"))
    return P, 0.05


def fog_fox():
    """Rare. A misty grey fox with a big wispy tail that fades into fog."""
    P = []
    P += [ell("Body", (0, 0.5, 0.1), (0.3, 0.28, 0.46), "FOG"),
          ell("Body", (0, 0.42, -0.06), (0.2, 0.16, 0.34), "WHITE", "flat"),
          ell("Body", (0, 0.92, -0.38), (0.3, 0.27, 0.27), "FOG"),
          rbox("Body", (0, 0.82, -0.66), (0.2, 0.14, 0.2), 0.05, "WHITE", "flat"),
          box("Body", (0, 0.86, -0.77), (0.08, 0.06, 0.04), "INK", "flat")]
    for sx in (-1, 1):
        P += [box("Body", (sx * 0.2, 1.24, -0.34), (0.16, 0.2, 0.1), "FOG"), box("Body", (sx * 0.21, 1.36, -0.34), (0.08, 0.1, 0.08), "FOG"),
              box("Body", (sx * 0.2, 1.22, -0.39), (0.08, 0.12, 0.04), "PINK", "flat")]
        for z in (-0.18, 0.36):
            P += [rbox("Body", (sx * 0.15, 0.17, z), (0.12, 0.34, 0.12), 0.04, "FOGDK"), rbox("Body", (sx * 0.15, 0.03, z - 0.02), (0.13, 0.07, 0.15), 0.03, "WHITE", "flat")]
    face(P, "Body", 0.98, -0.62, spread=0.13, w=0.12, h=0.15, mouth=False)
    # wispy tail, getting paler and puffier toward the tip
    for n, (y, z, r) in enumerate(((0.6, 0.58, 0.12), (0.74, 0.76, 0.16), (0.92, 0.9, 0.2), (1.1, 0.98, 0.21), (1.26, 1.0, 0.17))):
        P.append(ell("Body", (0, y, z), (r, r, r), "FOG" if n < 3 else "WHITE"))
    P += [box("Glow_cfe8ff", (0.16, 1.42, 1.05), (0.07, 0.07, 0.07), "MOONC", "flat"), box("Glow_cfe8ff", (-0.12, 1.5, 0.9), (0.06, 0.06, 0.06), "MOONC", "flat")]
    return P, 0.055


def moon_seal():
    """Rare. A chubby ghost seal pup with a glowing star on its forehead."""
    P = []
    P += [ell("Body", (0, 0.36, 0.12), (0.4, 0.34, 0.52), "SEAL"),
          ell("Body", (0, 0.62, -0.32), (0.3, 0.3, 0.28), "SEAL"),
          ell("Body", (0, 0.55, -0.54), (0.16, 0.1, 0.08), "WHITE", "flat"),
          box("Body", (0, 0.6, -0.6), (0.1, 0.06, 0.04), "INK", "flat")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.38, 0.12, -0.18), (0.2, 0.05, 0.12), "SEALDK"),
              ell("Body", (sx * 0.14, 0.12, 0.66), (0.14, 0.05, 0.12), "SEALDK")]
        P += [box("Body", (sx * 0.1, 0.52, -0.6), (0.12, 0.02, 0.02), "SEALDK", "flat")]  # whiskers
    face(P, "Body", 0.72, -0.57, spread=0.13, w=0.14, h=0.16, mouth=False)
    for c, s in (((0, 0.95, -0.42), (0.14, 0.05, 0.05)), ((0, 0.95, -0.42), (0.05, 0.14, 0.05)), ((0, 0.95, -0.42), (0.08, 0.08, 0.06))):
        P.append(box("Glow_ffe678", c, s, "GOLDC", "flat"))
    return P, 0.05


def anchor_turtle():
    """Epic. A big gentle sea turtle; its shell has an anchor on top and seaweed hanging off."""
    P = []
    P += [ell("Body", (0, 0.62, 0.1), (0.72, 0.46, 0.8), "TSHELL", "ridge"),
          ell("Body", (0, 0.3, 0.1), (0.76, 0.14, 0.84), "TURTLE", "flat"),
          ell("Body", (0, 0.66, -0.92), (0.34, 0.3, 0.3), "TURTLE"),
          ell("Body", (0, 0.58, -1.16), (0.2, 0.12, 0.08), "CREAM", "flat")]
    for sx in (-1, 1):
        for z in (-0.5, 0.66):
            P.append(rbox("Body", (sx * 0.58, 0.16, z), (0.3, 0.32, 0.34), 0.08, "TURTLE"))
    face(P, "Body", 0.76, -1.2, spread=0.15, w=0.15, h=0.18)
    # shell plates
    for x, z in ((0, 0.1), (-0.34, -0.2), (0.34, -0.2), (-0.34, 0.42), (0.34, 0.42)):
        P.append(ell("Body", (x, 0.98 if x == 0 else 0.88, z), (0.2, 0.08, 0.2), "TURTLE", "flat"))
    # anchor standing on the shell: ring, stock, shank, and a curved bottom with upturned flukes
    P += [box("Body", (0, 1.36, 0.1), (0.1, 0.56, 0.1), "IRONK", "flat"), box("Body", (0, 1.52, 0.1), (0.34, 0.08, 0.1), "IRONK", "flat")]
    for a in range(9):
        ang = math.radians(-160 + a * 140 / 8)
        P.append(box("Body", (math.cos(ang) * 0.26, 1.42 + math.sin(ang) * 0.26, 0.1), (0.09, 0.09, 0.1), "IRONK", "flat"))
    for sx in (-1, 1):
        P.append(box("Body", (sx * 0.27, 1.3, 0.1), (0.13, 0.08, 0.1), "IRONK", "flat"))
        P.append(box("Body", (sx * 0.31, 1.37, 0.1), (0.07, 0.12, 0.1), "IRONK", "flat"))
    for a in range(10):
        ang = a / 10 * 2 * math.pi
        P.append(box("Body", (math.sin(ang) * 0.09, 1.76 + math.cos(ang) * 0.09, 0.1), (0.06, 0.06, 0.08), "IRONK", "flat"))
    for x, z in ((-0.6, 0.3), (0.55, -0.3), (0.2, 0.86)):  # seaweed
        for n in range(4):
            P.append(box("Body", (x + 0.04 * (n % 2), 0.5 - n * 0.09, z), (0.07, 0.1, 0.07), "WEED", "flat"))
    P += [box("Glow_78ffe6", (sx * 0.3, 1.02, 0.62), (0.07, 0.07, 0.07), "TEALC", "flat") for sx in (-1, 1)]
    return P, 0.07


def kraken_kitten():
    """Legendary. A purple kitten in a tiny captain's hat, with little octopus tentacles curling behind it."""
    P = []
    P += [ell("Body", (0, 0.42, 0.1), (0.36, 0.32, 0.4), "KRAKEN"),
          ell("Body", (0, 0.36, -0.08), (0.22, 0.2, 0.28), "KRAKENLT", "flat"),
          ell("Body", (0, 0.9, -0.2), (0.36, 0.32, 0.32), "KRAKEN")]
    for sx in (-1, 1):
        P += [box("Body", (sx * 0.22, 1.2, -0.2), (0.18, 0.14, 0.14), "KRAKEN"), box("Body", (sx * 0.24, 1.3, -0.2), (0.1, 0.08, 0.1), "KRAKEN"),
              box("Body", (sx * 0.22, 1.2, -0.27), (0.08, 0.08, 0.03), "PINK", "flat"),
              rbox("Body", (sx * 0.17, 0.05, -0.2), (0.14, 0.1, 0.18), 0.04, "KRAKENLT", "flat")]
    face(P, "Body", 0.92, -0.5, spread=0.14, w=0.15, h=0.18)
    # captain's hat
    P += [rbox("Body", (0, 1.24, -0.2), (0.5, 0.1, 0.42), 0.04, "NAVY", "flat"), rbox("Body", (0, 1.36, -0.2), (0.36, 0.16, 0.3), 0.05, "NAVY", "flat"),
          box("Body", (0, 1.24, -0.42), (0.4, 0.05, 0.08), "SOFTBLACK", "flat"), box("Glow_ffd23c", (0, 1.36, -0.36), (0.1, 0.08, 0.04), "GOLDC", "flat")]
    # six curly tentacles fanning out behind, with suckers
    for a in range(6):
        ang = math.radians(-75 + a * 30)
        for n in range(6):
            d = 0.3 + n * 0.1
            curl = 0.06 * n * n * 0.25
            x, z = math.sin(ang) * d, 0.3 + math.cos(ang) * d * 0.8
            P.append(box("Body", (x, 0.08 + curl, z), (0.11 - n * 0.008, 0.1, 0.11 - n * 0.008), "KRAKEN" if n % 2 else "KRAKENLT", "flat"))
    P += [box("Glow_dca0ff", (sx * 0.5, 0.6, 0.55), (0.07, 0.07, 0.07), "KRAKENLT", "flat") for sx in (-1, 1)]
    return P, 0.05


# ---------------------------------------------------------------- carnival pets
def balloon_pup():
    """Common. A shiny balloon-animal puppy that floats a little, with its string trailing."""
    P = []
    P += [ell("Body", (0, 0.62, 0.12), (0.22, 0.2, 0.36), "BALLOON"), ell("Body", (0, 0.98, -0.26), (0.24, 0.24, 0.24), "BALLOON"),
          ell("Body", (0, 0.9, -0.5), (0.12, 0.1, 0.12), "BALLOON")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.2, 1.24, -0.22), (0.08, 0.16, 0.08), "BALLOON")]
        for z in (-0.06, 0.36):
            P.append(ell("Body", (sx * 0.14, 0.26, z), (0.08, 0.24, 0.08), "BALLOON"))
    P.append(ell("Body", (0, 0.9, 0.56), (0.07, 0.07, 0.2), "BALLOON"))  # tail
    P += [box("Body", (sx * 0.08 - 0.05, 1.08, -0.4), (0.08, 0.1, 0.06), "BALLOONLT", "flat") for sx in (-1, 1)]  # shine
    face(P, "Body", 0.98, -0.49, spread=0.1, w=0.1, h=0.13, mouth=False)
    P.append(box("Body", (0, 0.92, -0.62), (0.08, 0.06, 0.04), "INK", "flat"))
    for n in range(6):  # curly string
        P.append(box("Body", (0.04 * math.sin(n), 0.5 - n * 0.08, 0.66 + n * 0.02), (0.03, 0.08, 0.03), "WHITE", "flat"))
    return P, 0.05


def popcorn_hamster():
    """Common. A hamster peeking out of a red-and-white striped popcorn box."""
    P = []
    for x in range(-3, 4):  # striped box, wider at the top
        col = "STRIPE" if x % 2 else "POPCORN"
        P.append(box("Body", (x * 0.09, 0.32, -0.27), (0.09, 0.64, 0.04), col, "flat"))
        P.append(box("Body", (x * 0.09, 0.32, 0.27), (0.09, 0.64, 0.04), col, "flat"))
        P.append(box("Body", (-0.31, 0.32, x * 0.08), (0.04, 0.64, 0.08), col, "flat"))
        P.append(box("Body", (0.31, 0.32, x * 0.08), (0.04, 0.64, 0.08), col, "flat"))
    P.append(box("Body", (0, 0.03, 0), (0.6, 0.06, 0.52), "POPCORN", "flat"))
    rng = random.Random(4)
    for _ in range(14):  # popcorn heaped up round the hamster
        x, z = rng.uniform(-0.25, 0.25), rng.uniform(-0.2, 0.22)
        P.append(ell("Body", (x, 0.66 + rng.uniform(0, 0.08), z), (0.07, 0.06, 0.07), "POPCORN"))
    P += [ell("Body", (0, 0.86, -0.02), (0.26, 0.24, 0.22), "HAMSTER"), ell("Body", (0, 0.8, -0.18), (0.15, 0.12, 0.08), "CREAM", "flat")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.18, 1.08, -0.04), (0.07, 0.07, 0.05), "HAMSTER"), ell("Body", (sx * 0.18, 1.08, -0.07), (0.04, 0.04, 0.03), "PINK", "flat"),
              box("Body", (sx * 0.12, 0.7, -0.27), (0.08, 0.06, 0.06), "PINK", "flat")]
    face(P, "Body", 0.92, -0.22, spread=0.1, w=0.1, h=0.12, mouth=False)
    P.append(ell("Body", (0, 0.78, -0.28), (0.06, 0.06, 0.05), "POPCORN"))  # holding a kernel
    return P, 0.04


def cotton_candy_lamb():
    """Common. A puffy lamb whose wool is pink-and-blue cotton candy."""
    P = []
    rng = random.Random(9)
    for _ in range(16):
        x, y, z = rng.uniform(-0.28, 0.28), rng.uniform(0.42, 0.72), rng.uniform(-0.2, 0.42)
        P.append(ell("Body", (x, y, z), (0.17, 0.15, 0.17), "CANDY" if rng.random() < 0.6 else "CANDYBLUE"))
    P += [ell("Body", (0, 0.72, -0.38), (0.2, 0.2, 0.18), "CREAM"), ell("Body", (0, 0.96, -0.32), (0.18, 0.1, 0.14), "CANDY")]
    for sx in (-1, 1):
        P.append(ell("Body", (sx * 0.24, 0.78, -0.34), (0.12, 0.05, 0.07), "CREAM"))
        for z in (-0.1, 0.32):
            P += [box("Body", (sx * 0.14, 0.16, z), (0.09, 0.32, 0.09), "CREAM"), box("Body", (sx * 0.14, 0.03, z), (0.1, 0.06, 0.1), "SOFTBLACK", "flat")]
    face(P, "Body", 0.74, -0.55, spread=0.09, w=0.09, h=0.12)
    P.append(box("Body", (0, 0.3, 0.6), (0.04, 0.4, 0.04), "WAX", "flat"))  # paper cone stick out the back
    return P, 0.045


def clown_poodle():
    """Rare. A fluffy white poodle with a big ruffle collar, a red nose and pom-pom paws."""
    P = []
    P += [ell("Body", (0, 0.62, 0.14), (0.24, 0.22, 0.34), "POODLE"), ell("Body", (0, 0.66, 0.42), (0.2, 0.2, 0.18), "POODLE"),
          ell("Body", (0, 1.08, -0.24), (0.22, 0.22, 0.22), "POODLE"), ell("Body", (0, 1.3, -0.22), (0.18, 0.14, 0.18), "POODLE"),
          rbox("Body", (0, 0.98, -0.44), (0.16, 0.14, 0.18), 0.05, "POODLE")]
    P.append(ell("Body", (0, 1.02, -0.55), (0.07, 0.07, 0.06), "CLOWNRED", "flat"))  # clown nose
    for a in range(12):  # ruffle collar
        ang = a / 12 * 2 * math.pi
        P.append(ell("Body", (math.sin(ang) * 0.24, 0.84 + 0.03 * (a % 2), -0.18 + math.cos(ang) * 0.22), (0.09, 0.06, 0.09), "RUFF" if a % 2 else "WHITE", "flat"))
    for sx in (-1, 1):
        P.append(ell("Body", (sx * 0.24, 1.0, -0.2), (0.08, 0.16, 0.1), "POODLE"))  # puffy ears
        for z in (-0.08, 0.36):
            P += [box("Body", (sx * 0.12, 0.26, z), (0.07, 0.44, 0.07), "POODLE", "flat"), ell("Body", (sx * 0.12, 0.08, z), (0.09, 0.08, 0.09), "CLOWNRED")]
    P += [ell("Body", (0, 0.98, 0.64), (0.09, 0.09, 0.09), "CLOWNRED")]
    P += [box("Body", (0, 0.88, 0.6), (0.05, 0.2, 0.05), "POODLE", "flat")]
    face(P, "Body", 1.12, -0.42, spread=0.1, w=0.1, h=0.13, mouth=False)
    P.append(box("Body", (0, 1.5, -0.22), (0.12, 0.12, 0.12), "CLOWNRED", "flat"))  # tiny party hat
    P.append(box("Body", (0, 1.6, -0.22), (0.06, 0.08, 0.06), "CLOWNRED", "flat"))
    return P, 0.045


def ticket_bat():
    """Rare. A little round bat whose wings are old carnival tickets."""
    P = []
    P += [ell("Body", (0, 0.68, 0), (0.24, 0.26, 0.22), "BAT"), ell("Body", (0, 0.62, -0.12), (0.15, 0.16, 0.1), "BATLT", "flat")]
    for sx in (-1, 1):
        P += [box("Body", (sx * 0.15, 0.96, -0.02), (0.1, 0.16, 0.08), "BAT"), box("Body", (sx * 0.15, 0.95, -0.06), (0.05, 0.1, 0.03), "PINK", "flat")]
        for n in range(3):  # ticket wings with torn notches
            x = sx * (0.32 + n * 0.14)
            P.append(box("Body", (x, 0.74 - n * 0.04, 0.02), (0.13, 0.26 - n * 0.03, 0.03), "TICKET", "flat"))
            P.append(box("Body", (x, 0.74 - n * 0.04, 0.0), (0.06, 0.04, 0.04), "STRIPE", "flat"))
        P.append(box("Body", (sx * 0.08, 0.38, -0.02), (0.06, 0.1, 0.06), "BATLT", "flat"))  # little feet
    face(P, "Body", 0.74, -0.22, spread=0.09, w=0.1, h=0.12, mouth=False)
    P += [box("Body", (sx * 0.04, 0.6, -0.23), (0.03, 0.05, 0.02), "WHITE", "flat") for sx in (-1, 1)]  # tiny fangs (cute)
    P.append(box("Body", (0, 0.2, -0.02), (0.02, 0.3, 0.02), "SOFTBLACK", "flat"))  # hangs from a carnival light string
    return P, 0.04


def carousel_pony():
    """Epic. A pastel ghost pony off the merry-go-round, still on its golden twisty pole."""
    P = []
    P += [ell("Body", (0, 0.86, 0.1), (0.3, 0.3, 0.56), "PONY"),
          rbox("Body", (0, 1.24, -0.46), (0.26, 0.42, 0.26), 0.08, "PONY"),
          ell("Body", (0, 1.4, -0.66), (0.2, 0.2, 0.28), "PONY"),
          rbox("Body", (0, 1.3, -0.92), (0.22, 0.2, 0.2), 0.06, "WHITE", "flat")]
    for sx in (-1, 1):
        P += [box("Body", (sx * 0.12, 1.66, -0.58), (0.08, 0.14, 0.08), "PONY"),
              box("Body", (sx * 0.06, 1.28, -1.03), (0.04, 0.04, 0.02), "SOFTBLACK", "flat")]
        for z in (-0.3, 0.46):  # legs, front ones up like a prancing carousel horse
            lift = 0.18 if z < 0 else 0.0
            P += [box("Body", (sx * 0.16, 0.38 + lift, z - lift), (0.1, 0.5, 0.1), "PONY"),
                  box("Body", (sx * 0.16, 0.12 + lift * 1.2, z - lift * 1.4), (0.12, 0.08, 0.12), "POLE", "flat")]
    face(P, "Body", 1.46, -0.84, spread=0.14, w=0.11, h=0.14, mouth=False)
    for n in range(7):  # flowing pink mane down the neck and tail
        P.append(box("Body", (0, 1.72 - n * 0.1, -0.54 + n * 0.05), (0.12, 0.12, 0.14), "MANE", "flat"))
    for n in range(5):
        P.append(box("Body", (0, 0.88 - n * 0.1, 0.66 + n * 0.04), (0.12, 0.12, 0.12), "MANE", "flat"))
    P.append(box("Body", (0, 0.78, 0.1), (0.62, 0.12, 0.4), "HATRED", "flat"))  # saddle blanket
    P.append(box("Body", (0, 0.86, 0.1), (0.4, 0.08, 0.3), "POLE", "flat"))
    for n in range(14):  # twisty golden pole through the saddle
        P.append(box("Body", (0.03 * math.sin(n * 1.2), 0.08 + n * 0.16, 0.1 + 0.03 * math.cos(n * 1.2)), (0.08, 0.16, 0.08), "POLE", "flat"))
    P.append(box("Glow_ffc850", (0, 2.32, 0.1), (0.14, 0.12, 0.14), "GOLDC", "flat"))
    P += [box("Glow_ff96c8", (sx * 0.31, 0.78, 0.1 + dz), (0.04, 0.06, 0.06), "MANE", "flat") for sx in (-1, 1) for dz in (-0.12, 0.12)]
    return P, 0.06


def starmane_cub():
    """Legendary. A lion cub who ran away from the circus; its fluffy mane twinkles with little stars."""
    P = []
    P += [ell("Body", (0, 0.44, 0.14), (0.32, 0.3, 0.42), "LION"), ell("Body", (0, 0.38, -0.02), (0.2, 0.18, 0.3), "CREAM", "flat")]
    for a in range(14):  # big round mane
        ang = a / 14 * 2 * math.pi
        P.append(ell("Body", (math.sin(ang) * 0.34, 0.92 + math.cos(ang) * 0.32, -0.12), (0.14, 0.14, 0.16), "LIONMANE"))
    P += [ell("Body", (0, 0.92, -0.24), (0.3, 0.28, 0.26), "LION"), ell("Body", (0, 0.82, -0.46), (0.15, 0.1, 0.08), "CREAM", "flat"),
          box("Body", (0, 0.88, -0.52), (0.08, 0.06, 0.04), "PINK", "flat")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.24, 1.2, -0.2), (0.08, 0.08, 0.06), "LION"), ell("Body", (sx * 0.24, 1.2, -0.24), (0.05, 0.05, 0.03), "PINK", "flat")]
        for z in (-0.12, 0.38):
            P.append(rbox("Body", (sx * 0.16, 0.12, z), (0.15, 0.24, 0.17), 0.05, "LION"))
    face(P, "Body", 0.98, -0.47, spread=0.12, w=0.13, h=0.16)
    for n, (y, z) in enumerate(((0.5, 0.56), (0.62, 0.68), (0.76, 0.74), (0.88, 0.74))):
        P.append(box("Body", (0, y, z), (0.08, 0.12, 0.08), "LION"))
    P.append(ell("Body", (0, 0.98, 0.72), (0.08, 0.08, 0.08), "LIONMANE"))
    for a in range(7):  # twinkly stars in the mane
        ang = a / 7 * 2 * math.pi + 0.3
        P.append(box("Glow_ffe678", (math.sin(ang) * 0.4, 0.92 + math.cos(ang) * 0.38, -0.2), (0.06, 0.06, 0.06), "GOLDC", "flat"))
    return P, 0.045


NEW = [
    ("JellyKitty", jelly_kitty), ("LanternDuckling", lantern_duckling), ("HermitHamster", hermit_hamster), ("FogFox", fog_fox),
    ("MoonSeal", moon_seal), ("AnchorTurtle", anchor_turtle), ("KrakenKitten", kraken_kitten),
    ("BalloonPup", balloon_pup), ("PopcornHamster", popcorn_hamster), ("CottonCandyLamb", cotton_candy_lamb), ("ClownPoodle", clown_poodle),
    ("TicketBat", ticket_bat), ("CarouselPony", carousel_pony), ("StarmaneCub", starmane_cub),
]
OLD = [("SheetPup", cr.sheet_pup), ("MothBunny", cr.moth_bunny), ("PumpkinHound", cr.pumpkin_hound)]  # variants only


# ---------------------------------------------------------------- variants (recolour + sparkles, done on the voxel grid)
def hexof(rgb):
    return "%02x%02x%02x" % tuple(rgb)


def moonlit(rgb, y, h):
    r, g, b = (c / 255 for c in rgb)
    hh, s, v = colorsys.rgb_to_hsv(r, g, b)
    if v < 0.3:  # eyes stay
        return rgb
    nh = 0.53 + 0.17 * ((hh + 0.4) % 1.0)  # every colour lands between ice blue and lavender, so parts keep their contrast
    ns = min(1.0, 0.25 + 0.4 * s)
    nv = min(1.0, 0.35 + 0.65 * v)
    return tuple(int(c * 255) for c in colorsys.hsv_to_rgb(nh, ns, nv))


def rainbow(rgb, y, h):
    r, g, b = (c / 255 for c in rgb)
    hh, s, v = colorsys.rgb_to_hsv(r, g, b)
    if v < 0.3:
        return rgb
    band = math.floor(y / max(h, 1e-6) * 6) / 6  # six bands, paws (red) to ears (purple)
    return tuple(int(c * 255) for c in colorsys.hsv_to_rgb(band * 0.8, 0.55, min(1.0, 0.45 + 0.55 * v)))


VARIANTS = {
    "Moonlit": {"recolor": moonlit, "sparkles": [(207, 232, 255)], "glow": (207, 232, 255)},
    "Rainbow": {"recolor": rainbow, "sparkles": [(255, 110, 110), (255, 220, 90), (120, 255, 140), (110, 200, 255), (210, 140, 255)],
                "glow": (255, 244, 200)},
}


def apply_variant(grid, v, variant, seed):
    """grid: (i, j, k) -> (part, rgb). Recolours every cell, renames glow parts to their new colour, and adds floating sparkles."""
    spec = VARIANTS[variant]
    js = [k[1] for k in grid]
    h = (max(js) + 1) * v
    out = {}
    dark = {k for k, (_, rgb) in grid.items() if max(rgb) < 80}

    def eye_shine(key, rgb):  # a white cell touching a dark eye is a shine: keep it white
        return min(rgb) > 240 and any((key[0] + a, key[1] + b, key[2] + c) in dark
                                      for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1))
    for key, (part, rgb) in grid.items():
        if eye_shine(key, rgb):
            out[key] = (part, rgb)
        elif part.startswith("Glow_"):
            col = spec["glow"]
            out[key] = ("Glow_" + hexof(col), col)
        else:
            out[key] = (part, spec["recolor"](rgb, (key[1] + 0.5) * v, h))
    xs, zs = [k[0] for k in grid], [k[2] for k in grid]
    cx, cz = (min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2
    rad = max(max(xs) - min(xs), max(zs) - min(zs)) / 2 + 0.12 / v
    rng = random.Random(seed)
    n_sp = 7
    for n in range(n_sp):  # little plus-shaped sparkles in a loose ring round the upper body
        ang = math.radians(-125 + 250 * n / (n_sp - 1)) + rng.uniform(-0.15, 0.15)  # sides and back only, never in front of the face
        i0 = int(cx + math.sin(ang) * rad)
        k0 = int(cz + math.cos(ang) * rad)
        j0 = int((0.45 + 0.5 * rng.random()) * h / v)
        col = spec["sparkles"][n % len(spec["sparkles"])]
        part = "Glow_" + hexof(col)
        arm = max(1, int(round(0.04 / v)))
        for d in range(-arm, arm + 1):
            for key in ((i0 + d, j0, k0), (i0, j0 + d, k0), (i0, j0, k0 + d)):
                out[key] = (part, col)
    return out


# ---------------------------------------------------------------- build + export
def cells_of(prims, v, seed):
    return rig_split(cr.voxelize(prims, v, seed))


def _comps(cells, nbrs):
    """Connected groups of cells (flood fill)."""
    left, out = set(cells), []
    while left:
        stack = [left.pop()]
        comp = set(stack)
        while stack:
            c = stack.pop()
            for d in nbrs:
                n = tuple(c[a] + d[a] for a in range(len(c)))
                if n in left:
                    left.remove(n)
                    comp.add(n)
                    stack.append(n)
        out.append(comp)
    return out


N2 = ((1, 0), (-1, 0), (0, 1), (0, -1))
N3 = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))


def rig_split(grid):
    """Report card 2026-12-13 ("skins are just blocks"): cut a pet's legs off its Body so Studio can swing them.
    Legs are the bottom layers of Body where the footprint is two or more small separate blobs. Each leg becomes its own part:
    LegA_n / LegB_n, the two gait groups (front-left + back-right vs front-right + back-left; left vs right for two-legged pets).
    Pets that sit on their belly (no separate feet) are left whole. Pets face -Z, so front = lower k."""
    body = {k for k, (p, _) in grid.items() if p == "Body"}
    if not body:
        return grid
    layers = {}
    for c in body:
        layers.setdefault(c[1], set()).add((c[0], c[2]))
    j0, j1 = min(layers), max(layers)
    biggest = max(len(x) for x in layers.values())
    top, below, count = None, None, 0
    for j in range(j0, j0 + int((j1 - j0 + 1) * 0.45) + 1):
        blobs = _comps(layers.get(j, set()), N2)
        if len(blobs) < 2 or any(len(b) > 0.2 * biggest for b in blobs):
            break
        # a blob with nothing under it is the belly starting: the legs end on the layer below
        if below is not None and (any(not (b & below) for b in blobs) or len(blobs) < count):
            break  # (two feet joining up is the body too)
        top, below, count = j, layers[j], len(blobs)
    if top is None or top - j0 + 1 < 2:
        return grid
    legs = [c for c in _comps([c for c in body if c[1] <= top], N3) if len(c) >= 4]
    if len(legs) < 2:
        return grid
    cent = [tuple(sum(c[a] for c in leg) / len(leg) for a in range(3)) for leg in legs]
    xs, zs = [c[0] for c in cent], [c[2] for c in cent]
    mx, mz = (min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2
    biped = max(zs) - min(zs) < 3
    out = dict(grid)
    count = {"A": 0, "B": 0}
    for leg, (cx, _, cz) in sorted(zip(legs, cent), key=lambda t: (t[1][2], t[1][0])):
        left, front = cx < mx, cz < mz
        g = ("A" if left else "B") if biped else ("A" if left == front else "B")
        count[g] += 1
        name = f"Leg{g}_{count[g]}"
        for c in leg:
            out[c] = (name, grid[c][1])
    print("RIG", len(legs), "legs", top - j0 + 1, "voxels tall", "biped" if biped else "")
    return out


def mesh_parts(model_id, grid, v):
    """Merged-face meshes per part, centred on the part's box. Returns [(name, quads, center, size)]."""
    parts = {}
    for key, (part, rgb) in grid.items():
        parts.setdefault(part, {})[key] = rgb
    out = []
    for part, cells in parts.items():
        quads = mc.emit(cells, set(cells), v)
        lo = [min(c[a] for c in cells) * v for a in range(3)]
        hi = [(max(c[a] for c in cells) + 1) * v for a in range(3)]
        out.append((f"{model_id}_{part}", quads, [(lo[a] + hi[a]) / 2 for a in range(3)], [hi[a] - lo[a] for a in range(3)]))
    return out


def palette_material(colors):
    index = {c: i for i, c in enumerate(colors)}
    cols, block = 16, 16
    rows = (len(colors) + cols - 1) // cols
    img = bpy.data.images.new("PetPalette", width=cols * block, height=rows * block, alpha=False)
    px = [0.0] * (cols * block * rows * block * 4)
    for i, col in enumerate(colors):
        x0, y0 = (i % cols) * block, (i // cols) * block
        for yy in range(y0, y0 + block):
            for xx in range(x0, x0 + block):
                q = (yy * cols * block + xx) * 4
                px[q:q + 4] = [col[0] / 255, col[1] / 255, col[2] / 255, 1.0]
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("PetPalette")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    return mat, index, cols, rows


def link_meshes(meshes, offset=(0, 0, 0)):
    """meshes: [(name, quads, center, size)] in Roblox coords. Each object's origin is its part centre (so Studio pivots are sane)."""
    colors = sorted({col for _, qs, _, _ in meshes for _, col in qs})
    mat, index, cols, rows = palette_material(colors)
    objs = []
    for name, quads, center, _ in meshes:
        verts, faces, uvs = [], [], []
        for quad, col in quads:
            u = ((index[col] % cols + 0.5) / cols, (index[col] // cols + 0.5) / rows)
            base = len(verts)
            for p in quad:
                verts.append((p[0] - center[0], -(p[2] - center[2]), p[1] - center[1]))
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
        c = [center[0] + offset[0], center[1] + offset[1], center[2] + offset[2]]
        ob.location = (c[0], -c[2], c[1])
        bpy.context.scene.collection.objects.link(ob)
        objs.append(ob)
    return objs


def all_pets():
    """[(Id, prims, v, seed)] for every model this script makes."""
    out = []
    for n, (pid, fn) in enumerate(NEW):
        prims, v = fn()
        out.append((pid, None, prims, v, 100 + n))
    # the first four pets too (same seeds as make_creatures.py), so their legs can move; pets_template.lua swaps them in
    for n, (pid, fn) in enumerate(OLD + [("GlitchKitten", cr.glitch_kitten)]):
        prims, v = fn()
        out.append((pid, None, prims, v, n + 2))
    for n, (pid, fn) in enumerate(NEW + OLD):
        prims, v = fn()
        for vi, var in enumerate(VARIANTS):
            out.append((var + pid, var, prims, v, 300 + n * 7 + vi))
    return out


def main():
    os.makedirs(os.path.join(ART, "blender", "pets"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb", "pets"), exist_ok=True)
    built = []
    info = {}
    for pid, var, prims, v, seed in all_pets():
        if ONLY and pid not in ONLY:
            continue
        grid = cells_of(prims, v, seed)
        if var:
            grid = apply_variant(grid, v, var, seed)
        meshes = mesh_parts(pid, grid, v)
        height = max(m[2][1] + m[3][1] / 2 for m in meshes)
        for name, quads, center, size in meshes:
            tris = len(quads) * 2
            assert tris < 19000, f"{name} has {tris} triangles (Roblox caps a mesh at 20k)"
            info[name] = {"model": pid, "center": [round(x, 4) for x in center], "size": [round(x, 4) for x in size], "tris": tris}
        info[pid] = {"height": round(height, 3), "variant": var or ""}
        built.append((pid, meshes))
        bpy.ops.wm.read_factory_settings(use_empty=True)
        link_meshes(meshes)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "pets", pid + ".blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "pets", pid + ".glb"), export_format="GLB", export_yup=True)
        print("MAKE", pid, sum(len(m[1]) * 2 for m in meshes), "tris", round(height, 2), "tall")
    if ONLY:
        return
    # everything in one file, laid out in a grid so nothing overlaps (pets_template.lua groups meshes by name, not by place)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n, (pid, meshes) in enumerate(built):
        link_meshes(meshes, offset=((n % 8) * 4.0, 0, (n // 8) * 4.0))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "pets", "pets_all.glb"), export_format="GLB", export_yup=True)
    with open(os.path.join(ART, "glb", "pets", "pets_all.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    print("TOTAL", len(built), "pets,", sum(x["tris"] for x in info.values() if "tris" in x), "tris")


if __name__ == "__main__":
    main()
