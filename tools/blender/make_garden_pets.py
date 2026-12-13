"""The Overgrown Greenhouse's own pets (2026-12-13): 8 voxel pets plus their Moonlit and Rainbow variants, made with make_pets.py's engine so
they match the other maps exactly (same voxel size, same tones, same face()).

Run:  blender --background --factory-startup --python tools/blender/make_garden_pets.py -- <projectDir>
Writes, under <projectDir>/art:  blender/pets/<Id>.blend, glb/pets/<Id>.glb, glb/garden/garden_all.glb (every garden pet and variant in
one file, one Studio import) and glb/garden/garden_all.json (mesh boxes, heights).
Pets face -Z, stand on y = 0, 1 unit = 1 stud. The ids must match Config/Creatures.
"""
import json
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_creatures as cr  # noqa: E402
import make_pets as mp  # noqa: E402
from make_creatures import box, ell, rbox  # noqa: E402
from make_pets import face  # noqa: E402

cr.COLORS.update({
    "MINT": (176, 232, 168), "LEAF": (84, 196, 96), "LEAFDK": (42, 132, 72), "SOIL": (122, 82, 52), "LADY": (226, 52, 60),
    "PETAL": (255, 170, 214), "PETALW": (255, 238, 246), "MUSHCAP": (226, 70, 84), "MUSHST": (246, 238, 220), "FIREFLY": (255, 238, 110),
    "SNAIL": (214, 164, 104), "SNAILDK": (152, 102, 62), "BERRY": (152, 52, 124), "BRAMBLE": (112, 84, 56), "BRAMBLELT": (160, 124, 80),
    "DEW": (150, 240, 255), "DRAKE": (120, 212, 152), "DRAKEDK": (62, 152, 112), "MOSS": (104, 164, 84), "ANTLER": (204, 164, 104),
    "FAWN": (216, 164, 112), "FAWNLT": (246, 214, 170), "PIGPINK": (255, 196, 210), "MOUSE": (190, 176, 168), "SUNNY": (255, 210, 70),
})


def sprout_pup():
    """Common. A round mint pup with a green sprout growing from a pot-shaped tuft on its head."""
    P = [ell("Body", (0, 0.42, 0.12), (0.34, 0.3, 0.4), "MINT"), ell("Body", (0, 0.86, -0.14), (0.28, 0.26, 0.26), "MINT"),
         ell("Body", (0, 0.78, -0.4), (0.14, 0.1, 0.1), "CREAM", "flat"), box("Body", (0, 0.82, -0.5), (0.07, 0.06, 0.04), "INK", "flat"),
         ell("Body", (0, 0.4, 0.5), (0.1, 0.1, 0.1), "LEAF")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.3, 0.9, -0.1), (0.09, 0.2, 0.1), "LEAF"), rbox("Body", (sx * 0.16, 0.1, -0.1), (0.15, 0.22, 0.16), 0.04, "MINT"),
              rbox("Body", (sx * 0.16, 0.1, 0.36), (0.15, 0.22, 0.16), 0.04, "MINT")]
    face(P, "Body", 0.9, -0.37, spread=0.13, w=0.14, h=0.17)
    P += [box("Body", (0, 1.1, -0.14), (0.2, 0.08, 0.2), "SOIL", "flat"), box("Body", (0, 1.22, -0.14), (0.05, 0.18, 0.05), "LEAFDK", "flat")]
    for sx in (-1, 1):
        P.append(ell("Body", (sx * 0.12, 1.34, -0.14), (0.12, 0.05, 0.07), "LEAF"))
    return P, 0.05


def ladybug_kitten():
    """Common. A kitten in a red ladybug shell with black dots and tiny antennae."""
    P = [ell("Body", (0, 0.4, 0.12), (0.36, 0.3, 0.42), "LADY"), box("Body", (0, 0.4, 0.12), (0.03, 0.3, 0.8), "INK", "flat"),
         ell("Body", (0, 0.84, -0.16), (0.27, 0.25, 0.25), "INK"), ell("Body", (0, 0.4, 0.55), (0.09, 0.09, 0.14), "INK")]
    for sx in (-1, 1):
        P += [box("Body", (sx * 0.2, 0.48, 0.0), (0.12, 0.12, 0.1), "INK", "flat"), box("Body", (sx * 0.15, 0.44, 0.3), (0.1, 0.1, 0.1), "INK", "flat"),
              box("Body", (sx * 0.2, 1.06, -0.16), (0.1, 0.16, 0.1), "INK"), box("Body", (sx * 0.12, 1.2, -0.16), (0.04, 0.2, 0.04), "INK", "flat"),
              box("Glow_ffee6e", (sx * 0.12, 1.32, -0.16), (0.08, 0.08, 0.08), "FIREFLY", "flat"),
              rbox("Body", (sx * 0.15, 0.1, -0.08), (0.13, 0.22, 0.14), 0.04, "INK"), rbox("Body", (sx * 0.15, 0.1, 0.36), (0.13, 0.22, 0.14), 0.04, "INK")]
    face(P, "Body", 0.86, -0.4, spread=0.12, w=0.15, h=0.18)
    for sx in (-1, 1):
        P.append(box("Body", (sx * 0.1, 0.78, -0.43), (0.04, 0.1, 0.03), "WHITE", "flat"))
    return P, 0.05


def toadstool_mouse():
    """Common. A tiny grey mouse wearing a big red toadstool cap with white spots."""
    P = [ell("Body", (0, 0.32, 0.1), (0.28, 0.26, 0.36), "MOUSE"), ell("Body", (0, 0.5, -0.2), (0.22, 0.2, 0.2), "MOUSE"),
         ell("Body", (0, 0.46, -0.42), (0.08, 0.07, 0.07), "PINK", "flat")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.2, 0.74, -0.16), (0.12, 0.12, 0.05), "PINK", "flat"), rbox("Body", (sx * 0.12, 0.08, 0.0), (0.12, 0.16, 0.14), 0.04, "MOUSE"),
              rbox("Body", (sx * 0.12, 0.08, 0.3), (0.12, 0.16, 0.14), 0.04, "MOUSE")]
    for n in range(6):
        P.append(box("Body", (0.04 * math.sin(n * 1.2) * (1 + n * 0.2), 0.2 + n * 0.04, 0.4 + n * 0.1), (0.05, 0.05, 0.12), "PINK", "flat"))
    face(P, "Body", 0.52, -0.37, spread=0.1, w=0.12, h=0.14)
    P += [ell("Body", (0, 0.84, -0.18), (0.38, 0.2, 0.38), "MUSHCAP"), box("Body", (0, 0.66, -0.18), (0.3, 0.06, 0.3), "MUSHST", "flat")]
    for dx, dz in ((-0.22, -0.3), (0.2, -0.34), (0.0, -0.02), (-0.2, 0.04), (0.22, 0.0)):
        P.append(box("Body", (dx, 0.99, -0.18 + dz * 0.5), (0.1, 0.05, 0.1), "WHITE", "flat"))
    return P, 0.05


def petal_piglet():
    """Common. A pink piglet with flower-petal ears and a little daisy on its tail."""
    P = [ell("Body", (0, 0.42, 0.1), (0.38, 0.32, 0.42), "PIGPINK"), ell("Body", (0, 0.78, -0.18), (0.3, 0.26, 0.28), "PIGPINK"),
         ell("Body", (0, 0.72, -0.44), (0.15, 0.11, 0.08), "PINK"), box("Body", (-0.05, 0.72, -0.5), (0.04, 0.05, 0.03), "INK", "flat"),
         box("Body", (0.05, 0.72, -0.5), (0.04, 0.05, 0.03), "INK", "flat")]
    for sx in (-1, 1):
        for a in range(5):  # five-petal ears
            ang = a / 5 * 2 * math.pi
            P.append(ell("Body", (sx * 0.28 + math.sin(ang) * 0.1, 1.08 + math.cos(ang) * 0.1, -0.16), (0.07, 0.07, 0.04), "PETAL"))
        P += [ell("Body", (sx * 0.28, 1.08, -0.15), (0.05, 0.05, 0.05), "SUNNY"), rbox("Body", (sx * 0.17, 0.1, -0.08), (0.14, 0.2, 0.15), 0.04, "PIGPINK"),
              rbox("Body", (sx * 0.17, 0.1, 0.36), (0.14, 0.2, 0.15), 0.04, "PIGPINK")]
    face(P, "Body", 0.84, -0.4, spread=0.13, w=0.13, h=0.16, mouth=False)
    for a in range(5):
        ang = a / 5 * 2 * math.pi
        P.append(ell("Body", (math.sin(ang) * 0.08, 0.58 + math.cos(ang) * 0.08, 0.56), (0.05, 0.05, 0.03), "PETALW"))
    P.append(ell("Body", (0, 0.58, 0.56), (0.04, 0.04, 0.04), "SUNNY"))
    return P, 0.05


def firefly_fawn():
    """Rare. A fawn whose little antlers hold glowing firefly lanterns."""
    P = [ell("Body", (0, 0.62, 0.14), (0.3, 0.3, 0.5), "FAWN"), ell("Body", (0, 0.52, -0.1), (0.2, 0.18, 0.3), "FAWNLT", "flat"),
         ell("Body", (0, 1.1, -0.42), (0.24, 0.24, 0.24), "FAWN"), ell("Body", (0, 1.0, -0.64), (0.12, 0.1, 0.1), "FAWNLT", "flat"),
         box("Body", (0, 1.04, -0.72), (0.07, 0.06, 0.04), "INK", "flat"), box("Body", (0, 0.88, -0.3), (0.16, 0.3, 0.16), "FAWN")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.24, 1.18, -0.4), (0.1, 0.06, 0.05), "FAWN"),
              box("Body", (sx * 0.14, 1.42, -0.4), (0.05, 0.24, 0.05), "ANTLER"), box("Body", (sx * 0.2, 1.56, -0.4), (0.05, 0.14, 0.05), "ANTLER"),
              box("Glow_ffee6e", (sx * 0.24, 1.66, -0.4), (0.1, 0.1, 0.1), "FIREFLY", "flat"),
              box("Glow_ffee6e", (sx * 0.1, 1.54, -0.4), (0.07, 0.07, 0.07), "FIREFLY", "flat")]
        for z in (-0.1, 0.42):
            P += [box("Body", (sx * 0.14, 0.26, z), (0.08, 0.52, 0.08), "FAWN"), box("Body", (sx * 0.14, 0.04, z), (0.1, 0.08, 0.1), "INK", "flat")]
        for n in range(3):
            P.append(box("Body", (sx * 0.12, 0.7 + n * 0.0, 0.0 + n * 0.22), (0.06, 0.06, 0.06), "WHITE", "flat"))
    face(P, "Body", 1.14, -0.62, spread=0.11, w=0.1, h=0.13, mouth=False)
    P.append(ell("Body", (0, 0.72, 0.66), (0.08, 0.1, 0.08), "FAWNLT"))
    return P, 0.05


def snail_pup():
    """Rare. A sleepy pup carrying a big spiral snail shell on its back."""
    P = [ell("Body", (0, 0.36, 0.0), (0.3, 0.26, 0.5), "TAN"), ell("Body", (0, 0.56, -0.5), (0.24, 0.22, 0.22), "TAN"),
         ell("Body", (0, 0.48, -0.72), (0.12, 0.09, 0.08), "CREAM", "flat"), box("Body", (0, 0.52, -0.79), (0.07, 0.06, 0.04), "INK", "flat")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.24, 0.62, -0.5), (0.08, 0.2, 0.1), "BROWN"), rbox("Body", (sx * 0.16, 0.1, -0.3), (0.14, 0.2, 0.15), 0.04, "TAN"),
              rbox("Body", (sx * 0.16, 0.1, 0.3), (0.14, 0.2, 0.15), 0.04, "TAN"), box("Body", (sx * 0.08, 0.96, -0.5), (0.04, 0.22, 0.04), "TAN", "flat"),
              box("Glow_ffee6e", (sx * 0.08, 1.12, -0.5), (0.07, 0.07, 0.07), "FIREFLY", "flat")]
    face(P, "Body", 0.6, -0.69, spread=0.11, w=0.11, h=0.14, mouth=False)
    P += [ell("Body", (0, 0.86, 0.1), (0.42, 0.42, 0.18), "SNAIL", "ridge"), ell("Body", (0, 0.86, 0.1), (0.3, 0.3, 0.22), "SNAILDK", "ridge"),
          ell("Body", (0, 0.86, 0.1), (0.16, 0.16, 0.26), "SNAIL", "ridge"), ell("Body", (0, 0.86, 0.1), (0.06, 0.06, 0.3), "SNAILDK")]
    return P, 0.05


def bramble_bear():
    """Epic. A big round bear grown from a berry bush: leafy fur, purple berries and little thorns."""
    P = [ell("Body", (0, 0.66, 0.1), (0.56, 0.52, 0.56), "BRAMBLE"), ell("Body", (0, 1.28, -0.2), (0.38, 0.34, 0.34), "BRAMBLE"),
         ell("Body", (0, 1.2, -0.5), (0.18, 0.14, 0.1), "BRAMBLELT"), box("Body", (0, 1.24, -0.58), (0.09, 0.07, 0.05), "INK", "flat")]
    for sx in (-1, 1):
        P += [ell("Body", (sx * 0.3, 1.62, -0.2), (0.12, 0.12, 0.08), "BRAMBLE"), ell("Body", (sx * 0.3, 1.62, -0.25), (0.07, 0.07, 0.04), "LEAF", "flat"),
              rbox("Body", (sx * 0.3, 0.16, -0.14), (0.24, 0.3, 0.26), 0.06, "BRAMBLE"), rbox("Body", (sx * 0.3, 0.16, 0.44), (0.24, 0.3, 0.26), 0.06, "BRAMBLE"),
              ell("Body", (sx * 0.58, 0.8, -0.1), (0.14, 0.3, 0.16), "BRAMBLE")]
    face(P, "Body", 1.32, -0.5, spread=0.15, w=0.14, h=0.17)
    for a in range(10):  # leaves and berries all over its fur
        ang = a / 10 * 2 * math.pi
        P.append(ell("Body", (math.sin(ang) * 0.5, 0.96 + 0.12 * math.cos(a * 2.3), 0.1 + math.cos(ang) * 0.5), (0.1, 0.07, 0.1), "LEAF" if a % 2 else "LEAFDK"))
    for n, (x, y, z) in enumerate(((-0.3, 1.0, -0.3), (0.34, 0.9, -0.2), (0.0, 1.1, 0.5), (-0.4, 0.7, 0.3), (0.38, 0.62, 0.34), (0.1, 1.5, -0.1), (-0.14, 1.58, -0.12))):
        P.append(ell("Body", (x, y, z), (0.07, 0.07, 0.07), "BERRY"))
    for dx in (-0.3, 0.3):
        P += [box("Glow_ffee6e", (dx, 1.0, 0.5), (0.06, 0.06, 0.06), "FIREFLY", "flat")]
    return P, 0.05


def dewdrop_drake():
    """Legendary. A small friendly dragon made of leaves, with sparkling dewdrop crystals along its back."""
    P = [ell("Body", (0, 0.5, 0.1), (0.34, 0.32, 0.5), "DRAKE"), ell("Body", (0, 0.4, -0.1), (0.22, 0.2, 0.34), "MINT", "flat"),
         ell("Body", (0, 0.98, -0.42), (0.26, 0.24, 0.26), "DRAKE"), ell("Body", (0, 0.9, -0.68), (0.14, 0.1, 0.1), "MINT"),
         box("Body", (0, 0.76, -0.34), (0.16, 0.34, 0.16), "DRAKE"), box("Body", (-0.04, 0.92, -0.78), (0.03, 0.03, 0.03), "INK", "flat"),
         box("Body", (0.04, 0.92, -0.78), (0.03, 0.03, 0.03), "INK", "flat")]
    for sx in (-1, 1):
        P += [rbox("Body", (sx * 0.18, 0.12, -0.1), (0.15, 0.26, 0.17), 0.05, "DRAKE"), rbox("Body", (sx * 0.18, 0.12, 0.4), (0.15, 0.26, 0.17), 0.05, "DRAKE"),
              box("Body", (sx * 0.14, 1.3, -0.46), (0.06, 0.16, 0.06), "DRAKEDK"),
              ell("Body", (sx * 0.5, 0.86, 0.16), (0.3, 0.04, 0.22), "LEAF", "ridge"), ell("Body", (sx * 0.72, 0.9, 0.2), (0.14, 0.04, 0.14), "LEAFDK", "ridge"),
              box("Glow_96f0ff", (sx * 0.3, 1.0, -0.62), (0.08, 0.08, 0.08), "DEW", "flat")]
    face(P, "Body", 1.02, -0.65, spread=0.12, w=0.13, h=0.16, mouth=False)
    for n in range(5):  # dewdrop crystals down the back
        P.append(box("Glow_96f0ff", (0, 0.88 - n * 0.02, -0.16 + n * 0.16), (0.1, 0.14 - n * 0.015, 0.1), "DEW", "flat"))
    for n in range(7):  # curly tail ending in a bud
        a = n * 0.5
        P.append(box("Body", (0.06 * math.sin(a), 0.42 + n * 0.02, 0.58 + n * 0.1), (0.1 - n * 0.008, 0.1 - n * 0.008, 0.1), "DRAKE", "flat"))
    P += [ell("Body", (0, 0.5, 1.28), (0.1, 0.1, 0.1), "PETAL"), box("Glow_ffd2e6", (0, 0.5, 1.36), (0.06, 0.06, 0.06), "PETALW", "flat")]
    return P, 0.045


GARDEN = [
    ("SproutPup", sprout_pup), ("LadybugKitten", ladybug_kitten), ("ToadstoolMouse", toadstool_mouse), ("PetalPiglet", petal_piglet),
    ("FireflyFawn", firefly_fawn), ("SnailPup", snail_pup), ("BrambleBear", bramble_bear), ("DewdropDrake", dewdrop_drake),
]


def main():
    ART, ONLY = mp.ART, mp.ONLY
    os.makedirs(os.path.join(ART, "blender", "pets"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb", "pets"), exist_ok=True)
    os.makedirs(os.path.join(ART, "glb", "garden"), exist_ok=True)
    jobs = []
    for n, (pid, fn) in enumerate(GARDEN):
        prims, v = fn()
        jobs.append((pid, None, prims, v, 500 + n))
    for n, (pid, fn) in enumerate(GARDEN):
        prims, v = fn()
        for vi, var in enumerate(mp.VARIANTS):
            jobs.append((var + pid, var, prims, v, 700 + n * 7 + vi))
    built, info = [], {}
    for pid, var, prims, v, seed in jobs:
        if ONLY and pid not in ONLY:
            continue
        grid = mp.cells_of(prims, v, seed)
        if var:
            grid = mp.apply_variant(grid, v, var, seed)
        meshes = mp.mesh_parts(pid, grid, v)
        height = max(m[2][1] + m[3][1] / 2 for m in meshes)
        for name, quads, center, size in meshes:
            tris = len(quads) * 2
            assert tris < 19000, f"{name} has {tris} triangles"
            info[name] = {"model": pid, "center": [round(x, 4) for x in center], "size": [round(x, 4) for x in size], "tris": tris}
        info[pid] = {"height": round(height, 3), "variant": var or ""}
        built.append((pid, meshes))
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mp.link_meshes(meshes)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "pets", pid + ".blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "pets", pid + ".glb"), export_format="GLB", export_yup=True)
        print("MAKE", pid, sum(len(m[1]) * 2 for m in meshes), "tris", round(height, 2), "tall")
    if ONLY:
        return
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n, (pid, meshes) in enumerate(built):
        mp.link_meshes(meshes, offset=((n % 8) * 4.0, 0, (n // 8) * 4.0))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "glb", "garden", "garden_all.glb"), export_format="GLB", export_yup=True)
    with open(os.path.join(ART, "glb", "garden", "garden_all.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    print("TOTAL", len(built), "pets,", sum(x["tris"] for x in info.values() if "tris" in x), "tris")


if __name__ == "__main__":
    main()
