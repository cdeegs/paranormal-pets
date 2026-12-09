"""Packs the rendered voxel UI into upload-ready PNGs and prints the Luau tables for Config/UISkin.
Run: python pack_ui.py <render_dir> <out_dir>"""
import sys, os, json, glob, shutil
from PIL import Image

SRC, OUT = sys.argv[-2], sys.argv[-1]
os.makedirs(OUT, exist_ok=True)
S = json.load(open(os.path.join(SRC, 'slices.json')))
lua = []
lua.append('Slices = {')
for name, m in sorted(S.items()):
    shutil.copy(os.path.join(SRC, name + '.png'), os.path.join(OUT, 'pp_' + name + '.png'))
    if m.get('tile'):
        lua.append(f'\t{name} = {{ Size = Vector2.new({m["size"][0]}, {m["size"][1]}), Tile = true }},')
    else:
        l, t, r, b = [int(round(x)) for x in m['slice']]
        lua.append(f'\t{name} = {{ Size = Vector2.new({m["size"][0]}, {m["size"][1]}), Center = Rect.new({l}, {t}, {r}, {b}) }},')
lua.append('},')

def atlas(files, cell, cols, outname, key):
    rows = (len(files) + cols - 1) // cols
    im = Image.new('RGBA', (cols * cell, rows * cell))
    lua.append(f'{key} = {{')
    for i, f in enumerate(files):
        x, y = (i % cols) * cell, (i // cols) * cell
        im.alpha_composite(Image.open(f).convert('RGBA').resize((cell, cell), Image.LANCZOS), (x, y))
        n = os.path.basename(f)[:-4].split('_', 1)[1]
        lua.append(f'\t{n} = Vector2.new({x}, {y}),')
    lua.append('},')
    im.save(os.path.join(OUT, outname))

atlas(sorted(glob.glob(os.path.join(SRC, 'icon_*.png'))), 128, 8, 'pp_icons.png', 'Icons')
atlas(sorted(glob.glob(os.path.join(SRC, 'pet_*.png'))), 256, 4, 'pp_pets.png', 'Pets')
for n in ('logo', 'loading_bg'):
    im = Image.open(os.path.join(SRC, n + '.png'))
    im.save(os.path.join(OUT, 'pp_' + n + '.png'))
    lua.append(f'-- {n}: {im.size[0]}x{im.size[1]}')
print('\n'.join(lua))
