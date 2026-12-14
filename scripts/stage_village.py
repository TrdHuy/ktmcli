"""Assemble an isolated project. Never export files from the source checkout directly."""
import argparse
import json
import shutil
from pathlib import Path

from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
args = argparse.ArgumentParser()
args.add_argument('--art', type=Path)
args.add_argument('--project', type=Path, default=root/'out'/'field'/'app')
opt = args.parse_args()
dst = opt.project
dst.mkdir(parents=True, exist_ok=True)
if any(dst.iterdir()):
    raise SystemExit('Use a fresh output directory')
for item in (root/'village').iterdir():
    if item.suffix in {'.gd', '.tscn', '.godot', '.cfg'}:
        shutil.copyfile(item, dst/item.name)
art = dst/'art'
art.mkdir()
if opt.art:
    for src in opt.art.iterdir():
        if src.suffix in {'.webp', '.png', '.bin', '.json'}:
            shutil.copyfile(src, art/src.name)
    raise SystemExit(0)

# CI exercises the same renderer, touch adapter and collision code with test data.
generated = root/'app'/'generated'
catalog = json.loads((generated/'motion.json').read_text())
clips = {}
for name, move in [('NormalStand','hover'),('Run','stride'),('Attack','pulse')]:
    spec = catalog[move]
    layers = {k:Image.open(generated/f'{move}_{k}.png') for k in spec['poses'][0]['stack']}
    sheet = Image.new('RGBA', (1024,1024))
    frames = []
    for frame in spec['poses']:
        x,y,w,h = frame['rect']
        for plane in frame['stack']:
            sheet.alpha_composite(layers[plane].crop((x,y,x+w,y+h)),(x,y))
        frames.append([[x,y,w,h,-64,-104]])
    for key in ('Free'+name,'MeleeW'+('Cut' if name=='Attack' else name)):
        clips[key] = dict(period=spec['ticks'],count=8,poses=frames)
        sheet.save(art/(key+'.png'))
(art/'actors.json').write_text(json.dumps(clips))
(art/'town.json').write_text('{"folks":[],"poses":[]}')
(art/'land.bin').write_bytes(bytes([1])*1024**2)
ground = Image.new('RGB',(128,128),'#33594e')
ImageDraw.Draw(ground).rectangle((0,0,127,127),outline='#43695e')
for i in range(1,33):
    ground.save(art/f't{i}.webp')
for key in ['town','Joytick','Joytick_Click','Male_1','Avarta_Class','Background_Level','Bottom_Icon_KyNang','Bottom_Icon_NhanVat']:
    img = Image.new('RGBA',(128,128))
    ImageDraw.Draw(img).ellipse((3,3,125,125),fill='#22554d99',outline='#c8b882',width=4)
    img.save(art/f'{key}.png')
