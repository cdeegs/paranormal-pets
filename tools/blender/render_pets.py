"""Portraits of every pet made by make_pets.py (and the cages from make_cages.py), plus labelled contact sheets for review.
Run:  python -I tools/blender/render_pets.py -- <projectDir> [--samples N] [--only Id,Id]   (pip bpy 5.x, Cycles CPU)
Reads art/blender/pets/<Id>.blend (+ art/blender/cages/<Style>.blend). Writes art/renders/pets/<Id>.png (256 x 256, transparent: the same
framing as make_ui_portraits.py, so they can go in a UI atlas) and art/renders/pets/sheet_*.png (labelled sheets on a night background).
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SAMPLES = 48
ONLY = None
if "--samples" in argv:
    i = argv.index("--samples")
    SAMPLES = int(argv[i + 1])
    argv = argv[:i] + argv[i + 2:]
if "--only" in argv:
    i = argv.index("--only")
    ONLY = set(argv[i + 1].split(","))
    argv = argv[:i] + argv[i + 2:]
PROJECT = os.path.abspath(argv[0] if argv else ".")
ART = os.path.join(PROJECT, "art")
OUT = os.path.join(ART, "renders", "pets")


def setup(res, transparent=True):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = SAMPLES
    s.cycles.use_denoising = True
    s.render.film_transparent = transparent
    s.render.resolution_x = s.render.resolution_y = res
    s.render.resolution_percentage = 100
    s.view_settings.view_transform = "Standard"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    return s


def glowify():
    for o in bpy.data.objects:
        if "_Glow" in o.name and o.type == "MESH":
            for slot in o.material_slots:
                m = slot.material.copy() if slot.material else None
                slot.link = "OBJECT"
                slot.material = m
                b = m.node_tree.nodes.get("Principled BSDF") if m and m.use_nodes else None
                if b:
                    src = b.inputs["Base Color"]
                    if src.links:
                        m.node_tree.links.new(src.links[0].from_socket, b.inputs["Emission Color"])
                    b.inputs["Emission Strength"].default_value = 2.5


def bounds(objs):
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo, hi = Vector(map(min, lo, w)), Vector(map(max, hi, w))
    return lo, hi


def light(direction, strength, color=(1, 1, 1)):
    ld = bpy.data.lights.new("L", "SUN")
    ld.energy, ld.color, ld.angle = strength, color, 0.1
    o = bpy.data.objects.new("L", ld)
    bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = Vector(direction).to_track_quat("-Z", "Y").to_euler()


def world(color, strength):
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (*color, 1)
    bg.inputs[1].default_value = strength
    bpy.context.scene.world = w


def portrait(blend, out, yaw_deg=-35, res=256, pad=1.25):
    bpy.ops.wm.open_mainfile(filepath=blend)
    s = setup(res)
    glowify()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    lo, hi = bounds(meshes)
    c = (lo + hi) / 2
    size = max(hi - lo)
    yaw = math.radians(yaw_deg)
    d = Vector((-math.sin(yaw), math.cos(yaw), 0.55)).normalized()  # pets face +Y in Blender (Roblox -Z)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    s.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = size * pad
    cam.location = c + d * size * 4
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    s.camera = cam
    world((0.35, 0.33, 0.45), 0.45)
    light((0.6, -1.0, -1.2), 2.4)
    light((-1.0, -0.3, -0.4), 1.2, (0.5, 0.9, 1.0))
    s.render.filepath = out
    bpy.ops.render.render(write_still=True)


def sheet(name, title, items, cols, cell=256):
    """items: [(png, label, sublabel, rgb)]. A night-blue sheet with each portrait on a card, name and rarity under it."""
    from PIL import Image, ImageDraw, ImageFont
    rows = (len(items) + cols - 1) // cols
    W, H = cols * (cell + 24) + 24, rows * (cell + 84) + 90
    img = Image.new("RGB", (W, H), (22, 20, 38))
    dr = ImageDraw.Draw(img)
    big = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 34)
    f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
    f2 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 16)
    dr.text((24, 22), title, fill=(236, 230, 255), font=big)
    for n, (png, label, sub, rgb) in enumerate(items):
        x = 24 + (n % cols) * (cell + 24)
        y = 80 + (n // cols) * (cell + 84)
        dr.rounded_rectangle((x, y, x + cell, y + cell + 66), 14, fill=(44, 40, 68), outline=rgb, width=4)
        if os.path.exists(png):
            p = Image.open(png).convert("RGBA").resize((cell - 16, cell - 16))
            img.paste(p, (x + 8, y + 8), p)
        dr.text((x + cell / 2, y + cell + 8), label, fill=(246, 242, 255), font=f1, anchor="mt")
        dr.text((x + cell / 2, y + cell + 38), sub, fill=rgb, font=f2, anchor="mt")
    img.save(os.path.join(OUT, f"sheet_{name}.png"))
    print("SHEET", name)


RARITY = {"Common": (184, 184, 184), "Rare": (47, 155, 255), "Epic": (179, 71, 240), "Legendary": (255, 159, 28), "Secret": (240, 240, 255)}
LIGHTHOUSE = [("JellyKitty", "Jelly Kitty", "Common"), ("LanternDuckling", "Lantern Duckling", "Common"), ("HermitHamster", "Hermit Hamster", "Common"),
              ("FogFox", "Fog Fox", "Rare"), ("MoonSeal", "Moon Seal", "Rare"), ("AnchorTurtle", "Anchor Turtle", "Epic"),
              ("KrakenKitten", "Kraken Kitten", "Legendary")]
CARNIVAL = [("BalloonPup", "Balloon Pup", "Common"), ("PopcornHamster", "Popcorn Hamster", "Common"), ("CottonCandyLamb", "Cotton Candy Lamb", "Common"),
            ("ClownPoodle", "Clown Poodle", "Rare"), ("TicketBat", "Ticket Bat", "Rare"), ("CarouselPony", "Carousel Pony", "Epic"),
            ("StarmaneCub", "Starmane Cub", "Legendary")]
OLD = [("SheetPup", "Sheet Pup", "Common"), ("MothBunny", "Moth Bunny", "Rare"), ("PumpkinHound", "Pumpkin Hound", "Epic")]


ATLAS_CELL, ATLAS_COLS = 128, 8  # Roblox shrinks images over 1024 px, so 48 portraits fit as 128 px cells (8 x 6 = 1024 x 768)


def atlas():
    """art/ui/pp_pets2.png: every make_pets.py portrait in one sheet, plus the Luau table for Config/UISkin.Portraits2."""
    from PIL import Image
    import make_pets
    ids = [pid for pid, *_ in make_pets.all_pets()]
    rows = (len(ids) + ATLAS_COLS - 1) // ATLAS_COLS
    im = Image.new("RGBA", (ATLAS_COLS * ATLAS_CELL, rows * ATLAS_CELL))
    lua = ["local Portraits2: { [string]: Vector2 } = {"]
    for i, pid in enumerate(ids):
        x, y = (i % ATLAS_COLS) * ATLAS_CELL, (i // ATLAS_COLS) * ATLAS_CELL
        im.alpha_composite(Image.open(os.path.join(OUT, pid + ".png")).convert("RGBA").resize((ATLAS_CELL, ATLAS_CELL), Image.LANCZOS), (x, y))
        lua.append(f"\t{pid} = Vector2.new({x}, {y}),")
    lua.append("}")
    os.makedirs(os.path.join(ART, "ui"), exist_ok=True)
    im.save(os.path.join(ART, "ui", "pp_pets2.png"))
    with open(os.path.join(ART, "ui", "pp_pets2.luau.txt"), "w") as fh:
        fh.write("\n".join(lua) + "\n")
    print("ATLAS", len(ids), "portraits")


def main():
    os.makedirs(OUT, exist_ok=True)
    pets_dir = os.path.join(ART, "blender", "pets")
    for f in sorted(os.listdir(pets_dir)):
        pid = f[:-6]
        if f.endswith(".blend") and (not ONLY or pid in ONLY):
            portrait(os.path.join(pets_dir, f), os.path.join(OUT, pid + ".png"))
    cages_dir = os.path.join(ART, "blender", "cages")
    if os.path.isdir(cages_dir):
        for f in sorted(os.listdir(cages_dir)):
            if f.endswith(".blend") and (not ONLY or f[:-6] in ONLY):
                portrait(os.path.join(cages_dir, f), os.path.join(OUT, "cage_" + f[:-6] + ".png"), yaw_deg=-30, res=384, pad=1.5)
    P = lambda i: os.path.join(OUT, i + ".png")  # noqa: E731
    sheet("lighthouse", "Lighthouse pets (new)", [(P(i), n, r, RARITY[r]) for i, n, r in LIGHTHOUSE], 4)
    sheet("carnival", "Moonlight Carnival pets (new)", [(P(i), n, r, RARITY[r]) for i, n, r in CARNIVAL], 4)
    for var, col in (("Moonlit", (190, 225, 255)), ("Rainbow", (255, 210, 120))):
        sheet(var.lower(), f"{var} variants (rare rolls of every pet)",
              [(P(var + i), f"{var} {n}", r, col) for i, n, r in OLD + LIGHTHOUSE + CARNIVAL], 6)
    if os.path.isdir(cages_dir):
        names = sorted(f[:-6] for f in os.listdir(cages_dir) if f.endswith(".blend"))
        sheet("cages", "Cages", [(os.path.join(OUT, "cage_" + n + ".png"), n, "", (255, 214, 120)) for n in names], 3, cell=384)


if __name__ == "__main__":
    main()
    if not ONLY:
        atlas()
