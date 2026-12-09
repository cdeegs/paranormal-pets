"""Renders the 9-slice pieces of the Paranormal Pets voxel UI (panels, cards, buttons, bars, tiles).
Run: python make_ui_slices.py <outdir>   (needs the bpy module, Blender 5.x). Writes <name>.png + slices.json."""
import sys, os, json, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_ui_lib as L

OUT = sys.argv[-1]
os.makedirs(OUT, exist_ok=True)
PX = 8
INK = '#0d0818'
meta = {}


def finish(name, v, w, h, center, px=PX):
    """center = (left, top, right, bottom) in voxels (image rows from the top)."""
    v.build(name)
    L.sun()
    L.ortho_top(w, h, px)
    L.render(os.path.join(OUT, name + '.png'))
    l, t, r, b = center
    meta[name] = {'size': [w * px, h * px], 'slice': [l * px, t * px, r * px, b * px]}


def ink_ring(v, w, h, z, rounded=True):
    """The outer 1-voxel ink outline as 4 long boxes (no voxel seams); rounded leaves the corner voxel empty."""
    a = 1 if rounded else 0
    v.box(a, h - 1, 0, w - a, h, z, INK)
    v.box(a, 0, 0, w - a, 1, z, INK)
    v.box(0, 1, 0, 1, h - 1, z, INK)
    v.box(w - 1, 1, 0, w, h - 1, z, INK)


def Y(h, row):
    return h - 1 - row  # image row (0 = top) -> grid y


def ring_box(v, w, h, ring, m, color, z1, z0=0.0, sides='tlbr'):
    """One ring (inset `ring`) of the frame as 4 long boxes, only between the corner areas (margin m)."""
    if 't' in sides: v.box(m, h - 1 - ring, z0, w - m, h - ring, z1, color[0] if isinstance(color, tuple) else color)
    if 'b' in sides: v.box(m, ring, z0, w - m, ring + 1, z1, color[2] if isinstance(color, tuple) else color)
    if 'l' in sides: v.box(ring, m, z0, ring + 1, h - m, z1, color[1] if isinstance(color, tuple) else color)
    if 'r' in sides: v.box(w - 1 - ring, m, z0, w - ring, h - m, z1, color[3] if isinstance(color, tuple) else color)


# ---------------------------------------------------------------- panel (big window)
def panel():
    L.reset()
    v = L.Vox()
    W = H = 24
    M = 4
    rnd = random.Random(7)
    ink_ring(v, W, H, 2.4, rounded=False)
    ring_box(v, W, H, 1, M, ('#8da3cf', '#7f95c2', '#4a5a7e', '#465678'), 3.6)
    ring_box(v, W, H, 2, M, ('#5f739e', '#586b95', '#3a4868', '#364362'), 3.2)
    ring_box(v, W, H, 3, M, '#0c0716', 1.2)
    v.box(M, M, 0, W - M, H - M, 1.0, '#221639')
    stones = ['#7387b3', '#62769f', '#8297c4', '#55688f', '#6a7eab']
    gems = {(0, 0): '#3cffd0', (1, 0): '#c06bff', (0, 1): '#c06bff', (1, 1): '#3cffd0'}
    for cx in (0, 1):
        for cy in (0, 1):
            for gx in range(M):
                for gy in range(M):
                    x = gx if cx == 0 else W - 1 - gx
                    y = gy if cy == 0 else H - 1 - gy
                    if gx == 0 or gy == 0:
                        continue
                    elif gx == 3 and gy == 3:
                        v.cube(x, y, 0, '#0c0716', h=1.2)
                    else:
                        v.cube(x, y, 0, rnd.choice(stones), h=4.2)
            x0 = 1 if cx == 0 else W - 3
            y0 = 1 if cy == 0 else H - 3
            v.box(x0 + 0.25, y0 + 0.25, 0, x0 + 1.75, y0 + 1.75, 4.9, gems[(cx, cy)], 3.0)
    for (x, y) in [(6, H - 2), (7, H - 2), (8, H - 3), (W - 7, 1), (W - 2, 7), (1, H - 9), (1, H - 10)]:
        v.cube(x, y, 3.0, '#56c25a', h=0.7)
    finish('panel', v, W, H, (M + 1, M + 1, W - M - 1, H - M - 1))


# ---------------------------------------------------------------- card (row inside a panel)
def card(name='card', body='#2f2050', rim=('#6a4fa3', '#5d4494', '#3a2766', '#34225c')):
    L.reset()
    v = L.Vox()
    W = H = 12
    M = 3
    ink_ring(v, W, H, 1.6)
    ring_box(v, W, H, 1, M, rim, 2.0)
    v.box(2, 2, 0, W - 2, H - 2, 1.4, body)
    for cx in (0, 1):
        for cy in (0, 1):
            for gx in range(M):
                for gy in range(M):
                    x = gx if cx == 0 else W - 1 - gx
                    y = gy if cy == 0 else H - 1 - gy
                    if gx == 0 or gy == 0:
                        continue  # ink ring (long boxes)
                    elif gx == 1 or gy == 1:
                        side = (rim[0] if cy == 1 else rim[2]) if gy == 1 else (rim[1] if cx == 0 else rim[3])
                        v.cube(x, y, 0, side, h=2.0)
                    else:
                        v.cube(x, y, 0, body, h=1.4)
    finish(name, v, W, H, (M, M, W - M, H - M))


# ---------------------------------------------------------------- buttons
BUTTONS = {
    'teal': ('#2ED3B0', '#8CF7DF', '#16806A'),
    'gold': ('#FFC93C', '#FFE89A', '#C2820F'),
    'purple': ('#8A4FD6', '#B98EF3', '#55298F'),
    'red': ('#E8484F', '#FF9A9D', '#9A2027'),
    'green': ('#5BCB5B', '#A6EE99', '#2B8236'),
    'orange': ('#FF8A2B', '#FFBE78', '#B4521A'),
    'slate': ('#4A3F6B', '#6E6194', '#2B2345'),
    'white': ('#E6E6E6', '#FFFFFF', '#9C9C9C'),
}


def button(name, base, light, dark):
    L.reset()
    v = L.Vox()
    W, H = 16, 12
    ML, MT, MB = 4, 4, 3
    # rows from the top: 0 ink, 1 highlight, 2..8 body, 9..10 lip, 11 ink
    for row in range(H):
        y = Y(H, row)
        for x in range(W):
            corner = (x in (0, W - 1)) and (row in (0, H - 1))
            if corner:
                continue
            if row in (0, H - 1) or x in (0, W - 1):
                v.cube(x, y, 0, INK, h=2.0)
                continue
            if (x in (1, W - 2)) and (row in (1, H - 2)):
                v.cube(x, y, 0, INK, h=2.0)
                continue
            if row >= 9:
                v.cube(x, y, 0, dark, h=2.0 if row == 10 else 2.4)
            elif row == 1:
                v.cube(x, y, 0, light, h=3.2)
            elif x == 1:
                v.cube(x, y, 0, light, h=3.0)
            elif x == W - 2:
                v.cube(x, y, 0, dark, h=3.0)
            else:
                v.cube(x, y, 0, base, h=3.0)
    # shine pixels (top-left corner area only)
    v.cube(2, Y(H, 2), 3.0, '#FFFFFF', h=0.3)
    v.cube(3, Y(H, 2), 3.0, '#FFFFFF', h=0.3)
    v.cube(2, Y(H, 3), 3.0, '#FFFFFF', h=0.3)
    finish('btn_' + name, v, W, H, (ML, MT, W - ML, H - MB))


def button_merged(name, base, light, dark):
    """Same look, but the middle is long boxes so it stretches without seams."""
    L.reset()
    v = L.Vox()
    W, H = 16, 12
    M = 4
    rows = []  # (row, colour, height)
    for row in range(H):
        if row in (0, H - 1):
            rows.append((row, INK, 2.0))
        elif row == 1:
            rows.append((row, light, 3.2))
        elif row >= 9:
            rows.append((row, dark, 2.0 if row == 10 else 2.4))
        else:
            rows.append((row, base, 3.0))
    v.box(M, Y(H, 0), 0, W - M, Y(H, 0) + 1, 2.0, INK)
    v.box(M, Y(H, H - 1), 0, W - M, Y(H, H - 1) + 1, 2.0, INK)
    v.box(M, Y(H, 1), 0, W - M, Y(H, 1) + 1, 3.2, light)
    v.box(M, Y(H, 8), 0, W - M, Y(H, 2) + 1, 3.0, base)
    v.box(M, Y(H, 10), 0, W - M, Y(H, 9) + 1, 2.4, dark)
    # middle rows (4..8) as long boxes per column for the side columns
    for x in list(range(M)) + list(range(W - M, W)):
        edge = x in (0, W - 1)
        mid = INK if edge else (light if x == 1 else (dark if x == W - 2 else base))
        v.box(x, Y(H, 8), 0, x + 1, Y(H, 2) + 1, 2.0 if edge else 3.0, mid)
        for row in (0, 1, 9, 10, 11):
            y = Y(H, row)
            if edge and row in (0, H - 1):
                continue
            if row in (0, H - 1) or edge or ((x in (1, W - 2)) and (row in (1, H - 2))):
                v.cube(x, y, 0, INK, h=2.0)
            elif row >= 9:
                v.cube(x, y, 0, dark, h=2.0 if row == 10 else 2.4)
            else:
                v.cube(x, y, 0, light, h=3.2)
    v.cube(2, Y(H, 2), 3.0, '#FFFFFF', h=0.3)
    v.cube(3, Y(H, 2), 3.0, '#FFFFFF', h=0.3)
    v.cube(2, Y(H, 3), 3.0, '#FFFFFF', h=0.3)
    finish('btn_' + name, v, W, H, (M + 0.5, 4.5, W - M - 0.5, H - 3.5))


# ---------------------------------------------------------------- bars
def bar_track():
    L.reset()
    v = L.Vox()
    W, H = 16, 6
    M = 3
    ink_ring(v, W, H, 2.2)
    ring_box(v, W, H, 1, M, ('#55678f', '#4f6088', '#33405c', '#2f3a55'), 2.6)
    v.box(2, 2, 0, W - 2, H - 2, 0.5, '#0a0614')
    for cx in (0, 1):
        for cy in (0, 1):
            for gx in range(M):
                for gy in range(M):
                    x = gx if cx == 0 else W - 1 - gx
                    y = gy if cy == 0 else H - 1 - gy
                    if gx == 0 or gy == 0:
                        continue
                    elif gx == 1 or gy == 1:
                        v.cube(x, y, 0, '#55678f' if cy == 1 else '#33405c', h=2.6)
                    else:
                        v.cube(x, y, 0, '#0a0614', h=0.5)
    finish('bar_track', v, W, H, (M, M - 1, W - M, H - M + 1))


def bar_fill():
    L.reset()
    v = L.Vox()
    W, H = 12, 4
    for x in range(W):
        pass
    v.box(0, 3, 0, W, 4, 1.4, '#FFFFFF')
    v.box(0, 1, 0, W, 3, 1.2, '#D8D8D8')
    v.box(0, 0, 0, W, 1, 1.0, '#8E8E8E')
    finish('bar_fill', v, W, H, (1, 1, W - 1, H - 1))


# ---------------------------------------------------------------- tiles (ScaleType.Tile)
def tile(name, colors, seed, accent=None):
    L.reset()
    v = L.Vox()
    W = H = 8
    rnd = random.Random(seed)
    for x in range(W):
        for y in range(H):
            c = rnd.choice(colors)
            if accent and rnd.random() < 0.04:
                c = accent
            v.cube(x, y, 0, c, h=1.0)
    L.reset_sun = None
    v.build(name, bevel=0.07)
    L.sun(strength=2.4)
    L.ortho_top(W, H, PX)
    L.render(os.path.join(OUT, name + '.png'))
    meta[name] = {'size': [W * PX, H * PX], 'tile': True}


def title_banner():
    L.reset()
    v = L.Vox()
    W, H = 16, 8
    M = 3
    ink_ring(v, W, H, 2.0)
    ring_box(v, W, H, 1, M, ('#FFE89A', '#FFC93C', '#C2820F', '#C2820F'), 2.8)
    v.box(2, 2, 0, W - 2, H - 2, 2.2, '#5A2E99')
    v.box(2, H - 3, 0, W - 2, H - 2, 2.4, '#7a45c4')
    for cx in (0, 1):
        for cy in (0, 1):
            for gx in range(M):
                for gy in range(M):
                    x = gx if cx == 0 else W - 1 - gx
                    y = gy if cy == 0 else H - 1 - gy
                    if gx == 0 or gy == 0:
                        continue
                    elif gx == 1 or gy == 1:
                        v.cube(x, y, 0, '#FFC93C' if cy == 1 else '#C2820F', h=2.8)
                    else:
                        v.cube(x, y, 0, '#7a45c4' if cy == 1 else '#5A2E99', h=2.3)
    finish('title', v, W, H, (M, M, W - M, H - M))


if __name__ == '__main__':
    only = os.environ.get('ONLY')
    jobs = {'panel': panel, 'card': card, 'bar_track': bar_track, 'bar_fill': bar_fill, 'title': title_banner,
            'chip': lambda: card('chip', '#1a1030', ('#3a2766', '#34225c', '#22163a', '#22163a'))}
    for k, (b, l, d) in BUTTONS.items():
        jobs['btn_' + k] = (lambda k=k, b=b, l=l, d=d: button_merged(k, b, l, d))
    jobs['tile_night'] = lambda: tile('tile_night', ['#22163a', '#26193f', '#1e1334', '#2a1c47', '#231740'], 3, '#2d3f5a')
    for k, f in jobs.items():
        if only and k not in only.split(','):
            continue
        f()
    old = {}
    p = os.path.join(OUT, 'slices.json')
    if os.path.exists(p):
        old = json.load(open(p))
    old.update(meta)
    json.dump(old, open(p, 'w'), indent=1)
    print('DONE', list(meta))
