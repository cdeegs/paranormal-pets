"""Renders the lobby's square app tiles and the big PLAY arrow for the Paranormal Pets voxel UI.
  tile       : a chunky square button (rounded corners, top shine, deep bottom lip), drawn white-grey so the game tints it
               to each button's colour (ImageColor3).
  tile_glow  : the same tile's outer glow ring (drawn under a tile that has something new).
  play_arrow : a fat gold arrow pointing down, for the PLAY sign over the next portal.
Run: blender -b --python make_ui_tiles.py -- <outdir>   (Blender 5.x). Adds to <outdir>/slices.json."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_ui_lib as L

OUT = sys.argv[-1]
os.makedirs(OUT, exist_ok=True)
PX = 8
INK = '#0d0818'
meta = {}


def Y(h, row):
    return h - 1 - row


def tile():
    """14 x 14 voxels. Rows from the top: 0 ink, 1 shine, 2..10 face, 11..12 lip, 13 ink. Corners are cut by 2."""
    L.reset()
    v = L.Vox()
    W = H = 14
    FACE, LIGHT, SHINE, SHADE, LIP, LIP2 = '#E9E6F2', '#FFFFFF', '#FFFFFF', '#C9C4DA', '#8D86A6', '#6E678A'

    def inside(x, row):
        # rounded square: cut the 2x2 corner triangle (and the corner voxel)
        cx = min(x, W - 1 - x)
        cy = min(row, H - 1 - row)
        return cx + cy >= 2

    for row in range(H):
        y = Y(H, row)
        for x in range(W):
            if not inside(x, row):
                continue
            edge = not (inside(x - 1, row) and inside(x + 1, row) and inside(x, row - 1) and inside(x, row + 1)) \
                or x in (0, W - 1) or row in (0, H - 1)
            if edge:
                v.cube(x, y, 0, INK, h=2.2)
            elif row >= H - 3:
                v.cube(x, y, 0, LIP2 if row == H - 2 else LIP, h=2.4)
            elif row == 1 or (row == 2 and min(x, W - 1 - x) <= 2):
                v.cube(x, y, 0, LIGHT, h=3.6)
            elif min(x, W - 1 - x) == 1:
                v.cube(x, y, 0, LIGHT if x < W // 2 else SHADE, h=3.4)
            else:
                # a soft inner bevel: the face is a touch lower in the middle
                ring = min(x - 1, W - 2 - x, row - 1, H - 4 - row)
                v.cube(x, y, 0, FACE if ring > 0 else SHADE if x > W // 2 else FACE, h=3.2 if ring > 0 else 3.4)
    # shine pixels in the top-left
    for (x, row) in ((3, 2), (4, 2), (3, 3), (2, 4)):
        v.cube(x, Y(H, row), 3.6, SHINE, h=0.35)
    v.build('tile')
    L.sun()
    L.ortho_top(W, H, PX)
    L.render(os.path.join(OUT, 'tile.png'))
    meta['tile'] = {'size': [W * PX, H * PX], 'slice': [4 * PX, 4 * PX, (W - 4) * PX, (H - 4) * PX]}


def tile_glow():
    """A soft gold ring one voxel outside the tile, lit, for 'something new here'."""
    L.reset()
    v = L.Vox()
    W = H = 16
    for row in range(H):
        for x in range(W):
            cx = min(x, W - 1 - x)
            cy = min(row, H - 1 - row)
            if cx + cy < 2:
                continue
            ring = cx == 0 or cy == 0 or cx + cy == 2
            if ring:
                v.cube(x, Y(H, row), 0, '#FFD84A', glow=2.5, h=1.0)
    v.build('tile_glow', bevel=0.05)
    L.sun(strength=2.0)
    L.ortho_top(W, H, PX)
    L.render(os.path.join(OUT, 'tile_glow.png'))
    meta['tile_glow'] = {'size': [W * PX, H * PX], 'slice': [3 * PX, 3 * PX, (W - 3) * PX, (H - 3) * PX]}


def play_arrow():
    """A fat down arrow, 14 x 16, gold with a light top and an ink outline."""
    L.reset()
    v = L.Vox()
    W, H = 14, 16
    # Built from rows so the outline is exact (row 0 = top).
    rows = [
        '....######....',
        '....#LLLL#....',
        '....#LooO#....',
        '....#oooO#....',
        '....#oooO#....',
        '....#oooO#....',
        '....#oooO#....',
        '#####oooO#####',
        '#LLLLooooOOOO#',
        '.#oooooooOOO#.',
        '..#oooooOOO#..',
        '...#ooooOO#...',
        '....#oooO#....',
        '.....#oO#.....',
        '......##......',
        '..............',
    ]
    col = {'#': (INK, 2.2), 'L': ('#FFF1A8', 3.6), 'o': ('#FFC93C', 3.2), 'O': ('#D7951C', 3.0)}
    for row, line in enumerate(rows):
        for x, ch in enumerate(line):
            if ch in col:
                c, h = col[ch]
                v.cube(x, Y(H, row), 0, c, glow=0.25 if ch in 'Lo' else 0.0, h=h)
    v.build('play_arrow')
    L.sun()
    L.ortho_top(W, H, PX)
    L.render(os.path.join(OUT, 'play_arrow.png'))
    meta['play_arrow'] = {'size': [W * PX, H * PX], 'slice': [0, 0, W * PX, H * PX]}


if __name__ == '__main__':
    only = os.environ.get('ONLY')
    for k, f in {'tile': tile, 'tile_glow': tile_glow, 'play_arrow': play_arrow}.items():
        if only and k not in only.split(','):
            continue
        f()
    p = os.path.join(OUT, 'slices.json')
    old = json.load(open(p)) if os.path.exists(p) else {}
    old.update(meta)
    json.dump(old, open(p, 'w'), indent=1)
    print('DONE', list(meta))
