"""Stage only versioned protocol code into a disposable copy of client."""
import argparse
import hashlib
import shutil
import subprocess
from pathlib import Path

REVISION = '5c9f5ef0c3fdbf93ea655d29144a818965bf6466'
parser = argparse.ArgumentParser()
parser.add_argument('adapter', type=Path, help='Authorized local checkout of the QA adapter')
args = parser.parse_args()
dest = Path('out/qa/client')
if dest.exists():
    raise SystemExit('Move your previous out/qa/client aside before staging')
shutil.copytree('client',dest,ignore=shutil.ignore_patterns('.godot','*.import','*.uid'))
driver = dest/'infra/network/driver'
driver.mkdir()
for leaf in ['qa','proto','wire']:
    source = subprocess.check_output(['git','-C',str(args.adapter),'show',f'{REVISION}:audit/{leaf}.gd'])
    text = source.decode().replace('res://private/','res://infra/network/driver/')
    if leaf=='qa':
        text = text.replace('signal lost\n','').replace('\n\tlost.emit()','')
        leaf = 'session'
    (driver/f'{leaf}.gd').write_text(text)
    print(REVISION,leaf,hashlib.sha256(text.encode()).hexdigest())
config = dest/'export_presets.cfg'
config.write_text(config.read_text().replace('org.wayfarerlab.audit','org.wayfarerlab.fieldqa'))
