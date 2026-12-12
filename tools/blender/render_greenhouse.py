"""Preview renders of the Overgrown Greenhouse, its portal and the Gardener at night (same setup as render_carnival.py).
Run: blender --background --factory-startup --python tools/blender/render_greenhouse.py -- <projectDir> [shot ...] [--fast]
Shots: overview, inside, garden, tree, portal, gardener. Writes art/renders/greenhouse/<shot>.png.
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
SHOTS = argv[1:] or ["overview", "inside", "garden", "tree", "portal", "gardener"]
ART = os.path.join(PROJECT, "art")
OUT = os.path.join(ART, "renders", "greenhouse")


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


GREEN = (0.5, 1.0, 0.8)


def greenhouse_lights():
    moon(2.6)
    for x, z in ((-40, 25), (0, 34), (40, 25), (-40, -25), (4, -22), (40, -25)):
        light("Room", "POINT", (x, 11, z), 2600, GREEN, 3)
    for z in (70, 92):
        light("Garden", "POINT", (8, 9, z), 2200, MOONC, 3)
    for x, z in ((14, 42), (40, -25), (-40, -22), (-34, 22)):
        light("Lantern", "POINT", (x, 3, z), 500, WARM, 1)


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


MAP_SHOTS = {
    "overview": ((70, 95, 150), (0, 0, 10), 24),
    "inside": ((8, 6, 46), (-6, 5, 10), 18),
    "garden": ((24, 9, 74), (4, 5, 100), 20),
    "tree": ((14, 8, -8), (-10, 14, -42), 18),
    "nook": ((-36, 7, 24), (-54, 4, 40), 20),
}

shots = [s for s in SHOTS if s in MAP_SHOTS]
if shots:
    setup(os.path.join(ART, "blender", "greenhouse", "greenhouse.blend"))
    greenhouse_lights()
    for s in shots:
        pos, look, lens = MAP_SHOTS[s]
        camera(pos, look, lens)
        shoot(s)

for name, blend, cam in (("portal", "greenhouse_portal", ((-14, 9, -38), (0, 15, 0), 24)), ("gardener", "gardener", ((-7, 6, -19), (0, 5, 0), 38))):
    if name in SHOTS:
        sc = setup(os.path.join(ART, "blender", "greenhouse", blend + ".blend"))
        sc.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (0.05, 0.05, 0.09, 1)
        moon(3.0)
        light("Key", "POINT", (-8, 10, -12), 1200 if name == "gardener" else 9000, WARM, 2)
        light("Rim", "POINT", (6, 9, 8), 700, GREEN, 2)
        camera(*cam)
        shoot(name)
