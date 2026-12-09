"""Renders creature/dog portraits (for the Pets tab, Book and Wardrobe) and the loading-screen backdrop from the game's own .blend files.
Run: python make_ui_portraits.py <blend_dir> <outdir>  (bpy, Blender 5.x)."""
import sys, os, math
import bpy
from mathutils import Vector

BLEND, OUT = sys.argv[-2], sys.argv[-1]
os.makedirs(OUT, exist_ok=True)


def setup(res_x, res_y, transparent=True, samples=128):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.render.film_transparent = transparent
    s.render.resolution_x, s.render.resolution_y = res_x, res_y
    s.render.resolution_percentage = 100
    s.view_settings.view_transform = 'Standard'
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA' if transparent else 'RGB'
    return s


def glowify():
    """Objects named *_Glow_* emit light (they are Neon parts in Studio)."""
    for o in bpy.data.objects:
        if '_Glow' in o.name and o.type == 'MESH':
            for slot in o.material_slots:
                m0 = slot.material
                m = m0.copy() if m0 else None
                slot.link = 'OBJECT'
                slot.material = m
                if m and m.use_nodes:
                    b = m.node_tree.nodes.get('Principled BSDF')
                    if b:
                        src = b.inputs['Base Color']
                        if src.links:
                            m.node_tree.links.new(src.links[0].from_socket, b.inputs['Emission Color'])
                        else:
                            b.inputs['Emission Color'].default_value = src.default_value
                        b.inputs['Emission Strength'].default_value = 2.0


def bounds(objs):
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    return lo, hi


def light(direction, strength, color=(1, 1, 1)):
    l = bpy.data.lights.new('L', 'SUN'); l.energy = strength; l.color = color; l.angle = 0.1
    o = bpy.data.objects.new('L', l); bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = Vector(direction).to_track_quat('-Z', 'Y').to_euler()


def world(color, strength):
    w = bpy.data.worlds.new('W'); w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (*color, 1); bg.inputs[1].default_value = strength
    bpy.context.scene.world = w


def portrait(name, yaw_deg=-35, front=Vector((0, -1, 0))):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(BLEND, name + '.blend'))
    s = setup(256, 256)
    glowify()
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    lo, hi = bounds(meshes)
    c = (lo + hi) / 2
    size = max(hi - lo)
    yaw = math.radians(yaw_deg)
    d = Vector((math.sin(yaw) * front.y * -1 + math.cos(yaw) * front.x, math.cos(yaw) * front.y + math.sin(yaw) * front.x, 0))
    d = Vector((front.x * math.cos(yaw) - front.y * math.sin(yaw), front.x * math.sin(yaw) + front.y * math.cos(yaw), 0.55)).normalized()
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); s.collection.objects.link(cam)
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = size * 1.25
    cam.location = c + d * size * 4
    cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
    s.camera = cam
    world((0.35, 0.33, 0.45), 0.45)
    light((0.6, -1.0, -1.2), 2.4)
    light((-1.0, -0.3, -0.4), 1.2, (0.5, 0.9, 1.0))
    s.render.filepath = os.path.join(OUT, 'pet_' + name + '.png')
    bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    only = os.environ.get('ONLY')
    front = Vector(tuple(float(x) for x in os.environ.get('FRONT', '0,1,0').split(',')))
    for n in ['dog', 'sheet_pup', 'moth_bunny', 'pumpkin_hound', 'glitch_kitten', 'golden_bone', 'dog_treat', 'chew_toy', 'sneaker', 'lamplighter']:
        if only and n not in only.split(','):
            continue
        portrait(n, front=front)
    print('DONE portraits')


def backdrop(out_name='loading_bg', cam_loc=(-6, 56, 10), target=(14, -60, 9), lens=28):
    """The lobby at night, for the loading screen (1024x576)."""
    bpy.ops.wm.open_mainfile(filepath=os.path.join(BLEND, 'lobby.blend'))
    s = setup(1024, 576, transparent=False, samples=64)
    glowify()
    for o in bpy.data.objects:
        if '_Glow' in o.name or 'Flames' in o.name:
            for slot in o.material_slots:
                if 'Flames' in o.name and slot.material and slot.link != 'OBJECT':
                    m0 = slot.material
                    slot.link = 'OBJECT'
                    slot.material = m0.copy()
                m = slot.material
                if m and m.use_nodes and m.node_tree.nodes.get('Principled BSDF'):
                    m.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value = 3.0
                    if 'Flames' in o.name:
                        b = m.node_tree.nodes['Principled BSDF']; src = b.inputs['Base Color']
                        if src.links:
                            m.node_tree.links.new(src.links[0].from_socket, b.inputs['Emission Color'])
    # the pets on the plaza: append each model, scale to a height, place it, face the camera
    for name, pos, height, yaw in [('dog', (-1, 27, 0), 3.4, -10), ('sheet_pup', (-6, 22, 0), 3.8, 15),
                                   ('pumpkin_hound', (5, 24, 0), 3.0, -25), ('moth_bunny', (2, 18, 0), 3.2, 25)]:
        with bpy.data.libraries.load(os.path.join(BLEND, name + '.blend')) as (src, dst):
            dst.objects = list(src.objects)
        objs = [o for o in dst.objects if o is not None and o.type == 'MESH']
        for o in objs:
            s.collection.objects.link(o)
        bpy.context.view_layer.update()
        lo, hi = bounds(objs)
        k = height / max(hi.z - lo.z, 1e-3)
        root = bpy.data.objects.new('Root_' + name, None); s.collection.objects.link(root)
        for o in objs:
            if o.parent is None:
                o.parent = root
        root.scale = (k, k, k)
        root.rotation_euler = (0, 0, math.radians(yaw))
        c = (lo + hi) / 2
        root.location = Vector(pos) - Vector((c.x, c.y, lo.z)) * k
        bpy.context.view_layer.update()
        lo2, hi2 = bounds(objs)
        root.location += Vector(pos) - Vector(((lo2.x + hi2.x) / 2, (lo2.y + hi2.y) / 2, lo2.z))
        for o in objs:
            if '_Glow' in o.name:
                for slot in o.material_slots:
                    m0 = slot.material
                    if m0 and slot.link != 'OBJECT':
                        slot.link = 'OBJECT'; slot.material = m0.copy()
                        b = slot.material.node_tree.nodes.get('Principled BSDF')
                        if b:
                            src2 = b.inputs['Base Color']
                            if src2.links:
                                slot.material.node_tree.links.new(src2.links[0].from_socket, b.inputs['Emission Color'])
                            b.inputs['Emission Strength'].default_value = 3.0
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); s.collection.objects.link(cam)
    cam.data.lens = lens
    cam.location = Vector(cam_loc)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    s.camera = cam
    world((0.012, 0.014, 0.05), 1.0)
    light((0.3, -0.6, -0.5), 0.6, (0.55, 0.6, 1.0))
    # bloom-ish: compositor glare on the glowing bits
    s.use_nodes = True
    s.render.filepath = os.path.join(OUT, out_name + '.png')
    bpy.ops.render.render(write_still=True)


if os.environ.get('BACKDROP'):
    backdrop()
    print('DONE backdrop')
