"""Voxel title logo "PARANORMAL PETS" from the Press Start 2P pixel font, extruded and rendered.
Run: python make_ui_logo.py <font.ttf> <outdir>  (bpy + Pillow)."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_ui_lib as L
from PIL import Image, ImageDraw, ImageFont

FONT, OUT = sys.argv[-2], sys.argv[-1]


def bitmap(text, size=8):
    f = ImageFont.truetype(FONT, size)
    w = int(f.getlength(text)) + 2
    im = Image.new('L', (w, size + 2), 0)
    ImageDraw.Draw(im).text((1, 1), text, font=f, fill=255)
    return [[im.getpixel((x, y)) > 128 for x in range(im.width)] for y in range(im.height)]


L.reset()
v = L.Vox()
top = bitmap('PARANORMAL')
bot = bitmap('PETS')
rows = []
W = max(len(top[0]), len(bot[0]) * 2) + 4
# line 1 at 1x, line 2 at 2x (bigger)
grid = {}
for y, line in enumerate(top):
    for x, on in enumerate(line):
        if on:
            grid[(x + (W - len(top[0])) // 2, y)] = ('top', y / len(top))
off = len(top) + 1
for y, line in enumerate(bot):
    for x, on in enumerate(line):
        if on:
            for dx in (0, 1):
                for dy in (0, 1):
                    grid[(2 * x + dx + (W - 2 * len(bot[0])) // 2, off + 2 * y + dy)] = ('bot', (2 * y + dy) / (2 * len(bot)))
H = off + 2 * len(bot) + 2


def lerp(a, b, t):
    a = [int(a[i:i + 2], 16) for i in (1, 3, 5)]; b = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return '#%02x%02x%02x' % tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


for (x, y), (part, t) in grid.items():
    col = lerp('#9CFFE8', '#2ED3B0', t) if part == 'top' else lerp('#D8B4FF', '#8A4FD6', t)
    v.cube(x, H - 1 - y, 0, col, 0.15, h=2.0)
for x in range(-1, W + 1):
    for y in range(-1, H + 1):
        if (x, y) in grid:
            continue
        near = [(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
        if any(n in grid for n in near):
            v.cube(x, H - 1 - y, 0, '#120a22', h=1.4)
        elif any((x + dx, y + dy) in grid for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2)):
            v.cube(x, H - 1 - y, 0, '#3CFFD0' if y < off else '#B45CFF', 0.7, h=0.6)
ob = v.build('Logo', bevel=0.1)
ob.location = (-W / 2, -H / 2, 0)
piv = L.bpy.data.objects.new('P', None); L.bpy.context.scene.collection.objects.link(piv)
ob.parent = piv
piv.rotation_euler = (math.radians(-18), math.radians(10), 0)
L.sun(direction=(0.8, -1.0, -1.6), strength=4.0)
s = L.bpy.context.scene
cam = L.bpy.data.objects.new('Cam', L.bpy.data.cameras.new('Cam')); s.collection.objects.link(cam)
cam.data.type = 'ORTHO'; cam.data.ortho_scale = W + 8; cam.location = (0, 0, 60); s.camera = cam
s.render.resolution_x = 1024
s.render.resolution_y = int(1024 * (H + 8) / (W + 8))
L.render(os.path.join(OUT, 'logo.png'))
print('DONE logo', W, H)
