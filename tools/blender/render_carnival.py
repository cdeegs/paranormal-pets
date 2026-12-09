"""Preview renders of the Moonlight Carnival (and the Ringmaster) at night.
Run: blender --background --factory-startup --python tools/blender/render_carnival.py -- <projectDir> [shot ...] [--fast]
Shots: overview, gate, wheel, bigtop, funhouse, ringmaster. Writes art/renders/carnival/<shot>.png.
Lights here are only for the previews (Studio lighting is separate): a pale moon, a dark blue sky, and point lights where the map's
lamps, bulbs and spotlights are.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
FAST = "--fast" in argv
argv = [a for a in argv if a != "--fast"]
PROJECT = os.path.abspath(argv[0] if argv else ".")
SHOTS = argv[1:] or ["overview", "gate", "wheel", "bigtop", "funhouse", "ringmaster"]
ART = os.path.join(PROJECT, "art")
OUT = os.path.join(ART, "renders", "carnival")


def B(p):  # Roblox (x, y up, z) -> Blender
    return Vector((p[0], -p[2], p[1]))


def setup(blend):
    bpy.ops.wm.open_mainfile(filepath=blend)
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x, sc.render.resolution_y = (960, 540) if FAST else (1920, 1080)
    sc.render.resolution_percentage = 100
    try:
        sc.eevee.taa_render_samples = 16 if FAST else 64
    except AttributeError:
        pass
    try:
        sc.eevee.shadow_pool_size = "1024"
    except (AttributeError, TypeError):
        pass
    sc.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in sc.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = 0.6
    w = bpy.data.worlds.new("Night")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.008, 0.012, 0.035, 1)
    bg.inputs["Strength"].default_value = 1.0
    return sc


def light(name, kind, p, energy, color, size=1.0):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = color
    if kind in ("POINT", "SPOT"):
        ld.shadow_soft_size = size
    ob = bpy.data.objects.new(name, ld)
    ob.location = B(p)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def moon(strength=2.2):
    ob = light("Moon", "SUN", (0, 300, 0), strength, (0.62, 0.72, 1.0))
    ob.rotation_euler = (math.radians(50), 0, math.radians(-35))
    ob.data.angle = math.radians(2)


WARM, RED, TEAL, MOONC = (1.0, 0.75, 0.4), (1.0, 0.35, 0.3), (0.4, 1.0, 0.85), (0.8, 0.9, 1.0)


def carnival_lights():
    moon()
    for side in (-1, 1):
        for z in (20, 36, 52, 68, 84):
            light("Pole", "POINT", (side * 13, 13, z), 1800, WARM, 1.5)
    for a in (45, 135, 225, 315):
        light("Plaza", "POINT", (30 * math.cos(math.radians(a)), 15, 30 * math.sin(math.radians(a))), 1500, WARM, 1.5)
    light("CarouselIn", "POINT", (0, 9, 0), 3500, WARM, 3)
    light("Gate", "POINT", (0, 26, 96), 6000, RED, 3)
    light("GateMoon", "POINT", (0, 40, 92), 3000, MOONC, 3)
    for x in (-18, 18):
        light("Station", "POINT", (x, 9, 118), 1500, WARM, 1)
    light("Headlamp", "POINT", (20, 7.5, 128), 1200, WARM, 1)
    for x, z, c in ((-85, -15, TEAL), (-85, 20, WARM), (-120, -15, RED), (-50, -15, WARM)):
        light("Wheel", "POINT", (x, 40 if z == -15 and x == -85 else 25, z), 5000, c, 4)
    for dx, dz in ((0, 0), (-18, 0), (18, 0), (0, 18), (0, -18)):
        light("Tent", "POINT", (85 + dx, 20, -20 + dz), 4000, WARM, 3)
    light("TentOut", "POINT", (85, 60, -20), 5000, RED, 6)
    light("Clown", "POINT", (0, 15, -66), 4000, (0.6, 1.0, 0.4), 3)
    for x in (-12, 12):
        for z in (-85, -103):
            light("Maze", "POINT", (x, 15, z), 800, (0.7, 0.45, 1.0), 2)
    for x in (-22, 22):
        for z in (24, 44, 66):
            light("Booth", "POINT", (x + (2 if x < 0 else -2), 8, z), 700, WARM, 1)


def camera(pos, look, lens=28):
    cd = bpy.data.cameras.new("Cam")
    cd.lens = lens
    cd.clip_end = 3000
    ob = bpy.data.objects.new("Cam", cd)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = B(pos)
    ob.rotation_euler = (B(look) - B(pos)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = ob
    return ob


def shoot(name):
    os.makedirs(OUT, exist_ok=True)
    bpy.context.scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", bpy.context.scene.render.filepath)


CARNIVAL_SHOTS = {
    "overview": ((150, 210, 230), (-5, 0, -10), 24),
    "gate": ((9, 5, 108), (0, 21, 82), 18),
    "wheel": ((-30, 12, 35), (-85, 34, -15), 24),
    "bigtop": ((63, 17, -38), (95, 9, -12), 18),
    "funhouse": ((-16, 8, -42), (0, 14, -85), 26),
}

carn = [s for s in SHOTS if s in CARNIVAL_SHOTS]
if carn:
    setup(os.path.join(ART, "blender", "carnival", "carnival.blend"))
    carnival_lights()
    for s in carn:
        pos, look, lens = CARNIVAL_SHOTS[s]
        camera(pos, look, lens)
        shoot(s)

if "ringmaster" in SHOTS:
    sc = setup(os.path.join(ART, "blender", "ringmaster.blend"))
    sc.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (0.05, 0.05, 0.09, 1)
    moon(3.0)
    light("Key", "POINT", (-8, 10, -10), 900, WARM, 2)
    light("Rim", "POINT", (6, 9, 8), 700, RED, 2)
    camera((-9, 6, -24), (0, 5, 0), 38)
    shoot("ringmaster")
