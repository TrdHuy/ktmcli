"""Make deterministic test responses. Only the fixture lives here."""
import argparse
import hashlib
import io
import json
import zipfile
from pathlib import Path

from PIL import Image, ImageDraw

parser = argparse.ArgumentParser()
parser.add_argument('--art', type=Path)
parser.add_argument('--outfit', type=Path)
parser.add_argument('--dest', type=Path, default=Path('out/http'))
args = parser.parse_args()
dest = args.dest
dest.mkdir(parents=True, exist_ok=True)


def archive(files):
    result = io.BytesIO()
    with zipfile.ZipFile(result, 'w') as z:
        for key, data in sorted(files.items()):
            z.writestr(zipfile.ZipInfo(key), data, compress_type=zipfile.ZIP_DEFLATED)
    return result.getvalue()


def encode(img, fmt='PNG'):
    buf = io.BytesIO()
    img.save(buf, format=fmt)
    return buf.getvalue()


def fixture():
    src = Path('out/generated')
    motions = json.loads((src/'motion.json').read_text())
    clips, sheets, world = {}, {}, {}
    for move, name in [('hover','NormalStand'), ('stride','Run'), ('pulse','Attack')]:
        spec = motions[move]
        planes = {k:Image.open(src/f'{move}_{k}.png') for k in spec['poses'][0]['stack']}
        for armed in [False, True]:
            sheet = Image.new('RGBA', (1024,2048))
            poses = []
            x, y, row = 1, 1, 0
            for sample in spec['poses']:
                a,b,w,h = sample['rect']
                pose = []
                for plane in sample['stack']:
                    crop = planes[plane].crop((a,b,a+w,b+h))
                    box = crop.getbbox()
                    if box is None:
                        continue
                    part = crop.crop(box)
                    if armed and plane == 'cap':
                        part = part.convert('LA').convert('RGBA')
                    u,v = part.size
                    if x+u>=1024:
                        x,y,row = 1,y+row+2,0
                    assert y+v<2048
                    sheet.paste(part,(x,y))
                    pose.append([x,y,u,v,box[0]-64,box[1]-104])
                    row = max(row,v)
                    x += u+2
                poses.append(pose)
            key = ('MeleeW'+('Cut' if move=='pulse' else name)) if armed else 'Free'+name
            clips[key] = dict(period=spec['ticks'],count=8,poses=poses)
            sheets[key+'.png'] = encode(sheet.crop((0,0,1024,y+row+1)))
    sheets['index.json'] = json.dumps(clips).encode()
    world['land.bin'] = bytes([1])*1024**2
    world['town.json'] = b'{"folks":[],"poses":[]}'
    tile = Image.new('RGB',(512,512),'#274846')
    pen = ImageDraw.Draw(tile)
    for offset in range(-512,1025,32):
        for slope in [-1,1]:
            pen.line((offset,0,offset+512*slope,512),'#325653',1)
    floor = encode(tile,'WEBP')
    for i in range(1,33):
        world[f't{i}.webp'] = floor
    for key in ['town','Joytick','Joytick_Click','Male_1','Avarta_Class','Background_Level','Bottom_Icon_KyNang','Bottom_Icon_NhanVat']:
        img = Image.new('RGBA',(128,128))
        draw = ImageDraw.Draw(img)
        draw.ellipse((3,3,125,125),fill='#163436aa',outline='#dfbe82',width=4)
        if key in ('Male_1','Bottom_Icon_NhanVat'):
            img.alpha_composite(Image.open(src/'hover_visor.png').crop((0,0,128,128)),(0,-16))
        if key=='Bottom_Icon_KyNang':
            draw.polygon([(70,18),(36,68),(61,68),(50,111),(94,54),(70,54)],'#ffd179')
        world[key+'.png'] = encode(img)
    return world,sheets


if args.art:
    sheets = {'index.json':(args.art/'actors.json').read_bytes()}
    for key in json.loads(sheets['index.json']):
        sheets[key+'.png'] = (args.art/(key+'.png')).read_bytes()
    world = {p.name:p.read_bytes() for p in args.art.iterdir()
             if p.suffix in ('.png','.webp','.bin','.json') and p.name not in sheets and p.name!='actors.json'}
else:
    world,sheets = fixture()

packs = {'world':archive(world),'actors':archive(sheets)}
packs['outfit'] = args.outfit.read_bytes() if args.outfit else archive({
    **{k:v for k,v in sheets.items() if k.startswith('Free')},
    'index.json':json.dumps({k:v for k,v in json.loads(sheets['index.json']).items() if k.startswith('Free')}).encode()})
for version in [1,2,3]:
    if version>1:
        data = json.loads(sheets['index.json'])
        data['FreeRun']['period'] += 1
        sheets['index.json'] = json.dumps(data).encode()
        packs['actors'] = archive(sheets)
    doc = dict(schema=1,version=f'v{version}',min_app=1,max_app=1,packs={})
    folder = dest/doc['version']
    folder.mkdir(exist_ok=True)
    for key, payload in packs.items():
        entry = dict(url=key+'.zip', group='optional' if key=='outfit' else 'required',
                     size=len(payload),sha256=hashlib.sha256(payload).hexdigest())
        doc['packs'][key] = entry
        (folder/entry['url']).write_bytes(payload)
    (folder/'catalog.json').write_text(json.dumps(doc,sort_keys=True,indent=2))
    print('REVISION',doc['version'],json.dumps(doc['packs'],sort_keys=True))
(dest/'mode').write_text('v1')
