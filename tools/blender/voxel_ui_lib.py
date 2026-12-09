"""Shared helpers for the Paranormal Pets voxel UI renders (Blender 5.x, bpy).
Builds voxel boxes with per-face colours and renders them with Cycles (transparent background)."""
import bpy, bmesh, math
from mathutils import Vector


def srgb(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((x / 12.92) if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = 384
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 4
    s.render.film_transparent = True
    s.render.filter_size = 0.35
    s.view_settings.view_transform = 'Standard'
    s.view_settings.look = 'None'
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    w = bpy.data.worlds.new('W')
    w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs[0].default_value = (0.30, 0.30, 0.38, 1)
    bg.inputs[1].default_value = 0.45
    s.world = w
    return s


def material():
    m = bpy.data.materials.get('Vox')
    if m:
        return m
    m = bpy.data.materials.new('Vox')
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes['Principled BSDF']
    col = nt.nodes.new('ShaderNodeAttribute'); col.attribute_name = 'Col'; col.attribute_type = 'GEOMETRY'
    glow = nt.nodes.new('ShaderNodeAttribute'); glow.attribute_name = 'Glow'; glow.attribute_type = 'GEOMETRY'
    nt.links.new(col.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(col.outputs['Color'], bsdf.inputs['Emission Color'])
    nt.links.new(glow.outputs['Fac'], bsdf.inputs['Emission Strength'])
    bsdf.inputs['Roughness'].default_value = 0.85
    return m


class Vox:
    """Collects axis-aligned boxes: (x0, y0, z0, x1, y1, z1, hex colour, glow strength)."""

    def __init__(self):
        self.boxes = []

    def box(self, x0, y0, z0, x1, y1, z1, color, glow=0.0):
        self.boxes.append((x0, y0, z0, x1, y1, z1, color, glow))

    def cube(self, x, y, z, color, glow=0.0, h=1.0):
        self.box(x, y, z, x + 1, y + 1, z + h, color, glow)

    def build(self, name='Vox', bevel=0.09):
        bm = bmesh.new()
        col = bm.loops.layers.float_color.new('Col')
        glw = bm.faces.layers.float.new('Glow')
        for (x0, y0, z0, x1, y1, z1, c, g) in self.boxes:
            v = [bm.verts.new((x, y, z)) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
            quads = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
            lc = srgb(c) + (1.0,)
            for q in quads:
                f = bm.faces.new([v[i] for i in q])
                f[glw] = g
                for l in f.loops:
                    l[col] = lc
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        # face float attribute -> make it visible to the Attribute node
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.data.materials.append(material())
        if bevel > 0:
            md = ob.modifiers.new('B', 'BEVEL')
            md.width = bevel
            md.segments = 1
            md.limit_method = 'NONE'
            md.harden_normals = False
        return ob


def sun(direction=(1.0, -1.2, -1.6), strength=4.5, angle=0.06):
    l = bpy.data.lights.new('Sun', 'SUN')
    l.energy = strength
    l.angle = angle
    o = bpy.data.objects.new('Sun', l)
    bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = Vector(direction).to_track_quat('-Z', 'Y').to_euler()
    return o


def ortho_top(w, h, px, zmax=20):
    """Camera straight down over the grid [0,w]x[0,h], px pixels per voxel."""
    s = bpy.context.scene
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam'))
    s.collection.objects.link(cam)
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = max(w, h)
    cam.location = (w / 2, h / 2, zmax)
    cam.rotation_euler = (0, 0, 0)
    s.camera = cam
    s.render.resolution_x = int(w * px)
    s.render.resolution_y = int(h * px)
    s.render.resolution_percentage = 100
    return cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
