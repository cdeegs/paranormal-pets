"""Renders the Paranormal Pets voxel icons: 16x16 pixel art extruded into voxels, seen at a slight angle.
Run: python make_ui_icons.py <outdir>  (bpy, Blender 5.x). Writes icon_<name>.png (128x128)."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_ui_lib as L

OUT = sys.argv[-1]
os.makedirs(OUT, exist_ok=True)
INK = '#140a22'

# Letters -> (colour, glow). '.' is empty. The ink outline is added around every filled pixel.
PAL = {
    'Y': ('#FFD84A', 0), 'y': ('#E3A21C', 0), 'w': ('#FFFFFF', 0), 'W': ('#F4F0FF', 0), 'v': ('#C9BEEA', 0),
    'e': ('#241638', 0), 'p': ('#FF8FC0', 0), 'B': ('#F4E8CC', 0), 'b': ('#CDB98E', 0), 'P': ('#FFB0D0', 0),
    'V': ('#8A4FD6', 0), 'u': ('#5E2FA3', 0), 'g': ('#FFD84A', 0.0), 'R': ('#7A4BC9', 0), 'r': ('#5A34A0', 0),
    'A': ('#A86C3C', 0), 'a': ('#7D4C27', 0), 'd': ('#1a1026', 0), 'K': ('#2C2346', 0), 'k': ('#4A3E70', 0),
    'M': ('#3CFFD0', 1.2), 'S': ('#B7C3D9', 0), 's': ('#7F8CA6', 0), 'G': ('#59C25A', 0), 'O': ('#FF8A2B', 0),
    'o': ('#D2621A', 0), 'F': ('#FFE066', 3.0), 'T': ('#8CF7DF', 0), 't': ('#2ED3B0', 0), 'X': ('#FF5A60', 0),
    'x': ('#B8262E', 0), 'L': ('#FFE066', 2.5), 'C': ('#3CFFD0', 2.0), 'c': ('#1C8F78', 0), 'N': ('#6E8BB8', 0),
    'n': ('#45597F', 0), 'm': ('#9AA9C7', 0),
}

ICONS = {
    'ghost': [
        "......WWWW......",
        "....WWWWWWWW....",
        "...WWWWWWWWWW...",
        "..WWWWWWWWWWWW..",
        "..WWWeeWWeeWWW..",
        "..WWWeeWWeeWWW..",
        ".WWWWWWWWWWWWWW.",
        ".WWpWWWeeWWWpWW.",
        ".WWWWWWWWWWWWWW.",
        ".WWWWWWWWWWWWWW.",
        ".vWWWWWWWWWWWWv.",
        ".vvWWWWWWWWWWvv.",
        ".vvvWWWWWWWWvvv.",
        ".vvvvvvvvvvvvvv.",
        ".vv.vvv..vvv.vv.",
        ".v...v....v...v.",
    ],
    'bone': [
        "................",
        "................",
        "................",
        ".BBB........BBB.",
        "BBBBB......BBBBB",
        "BBBBBBBBBBBBBBBB",
        ".BBBBBBBBBBBBBB.",
        ".bbbbbbbbbbbbbb.",
        "bbbbbbbbbbbbbbbb",
        "bbbbb......bbbbb",
        ".bbb........bbb.",
        "................",
    ],
    'paw': [
        "................",
        "....PP....PP....",
        "...PPPP..PPPP...",
        "...PPPP..PPPP...",
        "....PP....PP....",
        ".PP..........PP.",
        "PPPP........PPPP",
        "PPPP..PPPP..PPPP",
        ".PP..PPPPPP..PP.",
        "....PPPPPPPP....",
        "...PPPPPPPPPP...",
        "...PPPPPPPPPP...",
        "...PPPPPPPPPP...",
        "....PPPPPPPP....",
        ".....PP..PP.....",
    ],
    'book': [
        "..VVVVVVVVVVVu..",
        "..VVVVVVVVVVVuB.",
        "..VVVVMMMMVVVuB.",
        "..VVVMVVVVMVVuB.",
        "..VVVMVMMVMVVuB.",
        "..VVVMVMMVMVVuB.",
        "..VVVMVVVVMVVuB.",
        "..VVVVMMMMVVVuB.",
        "..VVVVVVVVVVVuB.",
        "..VVVVVVVVVVVuB.",
        "..VVVVVVVVVVVuB.",
        "..VVVVVVVVVVVuB.",
        "..uuuuuuuuuuuub.",
        "...bbbbbbbbbbbb.",
    ],
    'house': [
        ".......RR.......",
        "......RRRR......",
        ".....RRRRRR.....",
        "....RRRRRRRR....",
        "...RRRRRRRRRR...",
        "..RRRRRRRRRRRR..",
        ".RRRRRRRRRRRRRR.",
        "rrrrrrrrrrrrrrrr",
        "..AAAAAAAAAAAA..",
        "..AAAAAYYAAAAA..",
        "..AAAAddddAAAA..",
        "..AAAddddddAAA..",
        "..AAAddddddAAA..",
        "..AAAddddddAAA..",
        "..AAAddddddAAA..",
        "..aaaaaaaaaaaa..",
    ],
    'hat': [
        "................",
        "................",
        "....KKKKKKKK....",
        "....KkKKKKKK....",
        "....KkKKKKKK....",
        "....KkKKKKKK....",
        "....KkKKKKKK....",
        "....KkKKKKKK....",
        "....MMMMMMMM....",
        "....KKKKKKKK....",
        "..KKKKKKKKKKKK..",
        ".KKKKKKKKKKKKKK.",
        "................",
    ],
    'lock': [
        "................",
        ".....SSSSSS.....",
        "....SSssssSS....",
        "....SS....SS....",
        "....SS....SS....",
        "....SS....SS....",
        "..YYYYYYYYYYYY..",
        "..YYYYYYYYYYYY..",
        "..YYYYYddYYYYY..",
        "..YYYYYddYYYYY..",
        "..YYYYYYdYYYYY..",
        "..YYYYYYdYYYYY..",
        "..yyyyyyyyyyyy..",
        "..yyyyyyyyyyyy..",
    ],
    'hourglass': [
        "..AAAAAAAAAAAA..",
        "..aaaaaaaaaaaa..",
        "...TYYYYYYYYT...",
        "...TTYYYYYYTT...",
        "....TTYYYYTT....",
        ".....TTYYTT.....",
        "......TYYT......",
        "......TYYT......",
        ".....TTTYTT.....",
        "....TTTTTYTT....",
        "...TTTTTYYYTT...",
        "...TTYYYYYYYT...",
        "..AAAAAAAAAAAA..",
        "..aaaaaaaaaaaa..",
    ],
    'close': [
        "..XX........XX..",
        ".XXXX......XXXX.",
        ".XXXXX....XXXXX.",
        "..XXXXX..XXXXX..",
        "...XXXXXXXXXX...",
        "....XXXXXXXX....",
        ".....XXXXXX.....",
        ".....XXXXXX.....",
        "....XXXXXXXX....",
        "...XXXXXXXXXX...",
        "..xxxxx..xxxxx..",
        ".xxxxx....xxxxx.",
        ".xxxx......xxxx.",
        "..xx........xx..",
    ],
    'pumpkin': [
        ".......GG.......",
        "......GG........",
        "...OOoOOOOoOO...",
        "..OOOoOOOOoOOO..",
        ".OOOOoOOOOoOOOO.",
        ".OOFFoOOOOoFFOO.",
        ".OOFFoOOOOoFFOO.",
        ".OOOOoOOOOoOOOO.",
        ".OOOOoOOOOoOOOO.",
        ".OOFoFOFFOFoFOO.",
        ".OOOFFFFFFFFOOO.",
        ".OOOOoFOOFoOOOO.",
        "..OOOoOOOOoOOO..",
        "...ooooooooooo..",
    ],
    'gift': [
        "....YY....YY....",
        "...YYYY..YYYY...",
        "....YYYYYYYY....",
        ".VVVVVVYYVVVVVV.",
        ".VVVVVVYYVVVVVV.",
        ".uuuuuuYYuuuuuu.",
        "..VVVVVYYVVVVV..",
        "..VVVVVYYVVVVV..",
        "..VVVVVYYVVVVV..",
        "..VVVVVYYVVVVV..",
        "..VVVVVYYVVVVV..",
        "..VVVVVYYVVVVV..",
        "..uuuuuyyuuuuu..",
    ],
    'trophy': [
        "..YYYYYYYYYYYY..",
        "YYYYYYYYYYYYYYYY",
        "Y.YYwYYYYYYYYY.Y",
        "Y.YYwYYYYYYYYY.Y",
        ".YYYYYYYYYYYYYY.",
        "...YYYYYYYYYY...",
        "....YYYYYYYY....",
        ".....yYYYYy.....",
        "......yYYy......",
        "......yYYy......",
        ".....yyYYyy.....",
        "....AAAAAAAA....",
        "....AAAAAAAA....",
        "...aaaaaaaaaa...",
    ],
    'lantern': [
        ".......KK.......",
        "......K..K......",
        ".....KKKKKK.....",
        "....KKKKKKKK....",
        "....KLLLLLLK....",
        "....KLLFFLLK....",
        "....KLFFFFLK....",
        "....KLFFFFLK....",
        "....KLLFFLLK....",
        "....KLLLLLLK....",
        "....KKKKKKKK....",
        ".....KKKKKK.....",
    ],
    'bolt': [
        ".........YYYY...",
        "........YYYY....",
        ".......YYYY.....",
        "......YYYY......",
        ".....YYYY.......",
        "....YYYYYYYY....",
        "...YYYYYYYY.....",
        "......YYYY......",
        ".....YYYY.......",
        "....YYY.........",
        "...YY...........",
        "..Y.............",
    ],
    'check': [
        "................",
        "..............GG",
        ".............GGG",
        "............GGG.",
        "...........GGG..",
        "GG........GGG...",
        "GGG......GGG....",
        ".GGG....GGG.....",
        "..GGG..GGG......",
        "...GGGGGG.......",
        "....GGGG........",
        ".....GG.........",
    ],
    'bark': [
        "......XXXXXXX...",
        "....XXXXXXXXXXX.",
        "...XXXwwXXwwXXX.",
        "..XXXXwwXXwwXXX.",
        "..XXXXXXXXXXXXX.",
        "..XXXwXXXXXwXXX.",
        "...XXXwwwwwXXX..",
        "....XXXXXXXXX...",
        "...XXX..........",
        "..XX............",
        ".X..............",
    ],
    'friends': [
        "..WWWW....WWWW..",
        ".WWWWWW..WWWWWW.",
        ".WeWWeW..WeWWeW.",
        ".WWWWWW..WWWWWW.",
        ".WWWWWW..WWWWWW.",
        ".WWWWWW..WWWWWW.",
        ".vvvvvv..vvvvvv.",
        ".v.vv.v..v.vv.v.",
    ],
    'eye': [
        "................",
        ".....CCCCCC.....",
        "...CCWWWWWWCC...",
        "..CWWWWccWWWWC..",
        ".CWWWWcddcWWWWC.",
        ".CWWWWcddcWWWWC.",
        "..CWWWWccWWWWC..",
        "...CCWWWWWWCC...",
        ".....CCCCCC.....",
    ],
}


def circle_icon(kind):
    g = [['.'] * 16 for _ in range(16)]
    cx = cy = 7.5
    for r in range(16):
        for c in range(16):
            dx, dy = c - cx, r - cy
            d = math.hypot(dx, dy)
            if kind == 'coin':
                if d <= 7.4:
                    g[r][c] = 'y' if d > 6.0 else 'Y'
                    # paw print in the middle
                    if (abs(dx) <= 1.6 and 0.6 <= dy <= 3.6) or (abs(dx + 0.0) <= 2.6 and 1.4 <= dy <= 3.0):
                        g[r][c] = 'y'
                    for tx, ty in ((-3, -1.5), (-1, -3.5), (1, -3.5), (3, -1.5)):
                        if math.hypot(dx - tx, dy - ty) <= 1.0:
                            g[r][c] = 'y'
                    if d <= 5.8 and dx < -3 and dy < -3:
                        g[r][c] = 'w'
            elif kind == 'moon':
                if d <= 7.2 and math.hypot(dx - 3.5, dy + 2.5) > 6.0:
                    g[r][c] = 'B' if dx < 0 else 'b'
            elif kind == 'gear':
                a = math.atan2(dy, dx)
                rr = 6.0 + (1.6 if math.cos(a * 8) > 0.2 else 0)
                if d <= rr and d >= 2.4:
                    g[r][c] = 'm' if d > 3.5 else 'N'
                    if d > 5.8:
                        g[r][c] = 'n'
            elif kind == 'star':
                pts = []
                for i in range(10):
                    ang = -math.pi / 2 + i * math.pi / 5
                    rad = 8.6 if i % 2 == 0 else 3.9
                    pts.append((cx + rad * math.cos(ang), cy + 0.5 + rad * math.sin(ang)))
                inside = False
                j = len(pts) - 1
                for i in range(len(pts)):
                    xi, yi = pts[i]; xj, yj = pts[j]
                    if ((yi > r) != (yj > r)) and (c < (xj - xi) * (r - yi) / (yj - yi) + xi):
                        inside = not inside
                    j = i
                if inside:
                    g[r][c] = 'Y' if dy < 2 else 'y'
    return [''.join(row) for row in g]


for k in ('coin', 'moon', 'gear', 'star'):
    ICONS[k] = circle_icon(k)


def render_icon(name, rows):
    L.reset()
    v = L.Vox()
    rows = [r.ljust(16, '.') for r in rows]
    while len(rows) < 16:
        rows = (['.' * 16] + rows) if len(rows) % 2 else (rows + ['.' * 16])
    G = 18  # 1-voxel padding for the outline
    filled = set()
    for r, line in enumerate(rows):
        for c, ch in enumerate(line):
            if ch != '.':
                filled.add((c + 1, r + 1))
    for (c, r) in filled:
        ch = rows[r - 1][c - 1]
        col, glow = PAL[ch]
        v.cube(c, G - 1 - r, 0, col, glow, h=2.0)
    for c in range(G):
        for r in range(G):
            if (c, r) in filled:
                continue
            if any((c + dx, r + dy) in filled for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                v.cube(c, G - 1 - r, 0, INK, h=1.5)
    ob = v.build(name, bevel=0.1)
    ob.location = (-G / 2, -G / 2, 0)
    bpy = L.bpy
    pivot = bpy.data.objects.new('P', None)
    bpy.context.scene.collection.objects.link(pivot)
    ob.parent = pivot
    pivot.rotation_euler = (math.radians(-22), math.radians(16), 0)
    L.sun(direction=(1.0, -1.0, -1.8), strength=4.0)
    s = bpy.context.scene
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam'))
    s.collection.objects.link(cam)
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = G + 2.2
    cam.location = (0, 0, 30)
    s.camera = cam
    s.render.resolution_x = s.render.resolution_y = 128
    L.render(os.path.join(OUT, 'icon_' + name + '.png'))


only = os.environ.get('ONLY')
for name, rows in ICONS.items():
    if only and name not in only.split(','):
        continue
    render_icon(name, rows)
print('DONE icons')
