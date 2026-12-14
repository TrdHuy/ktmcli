"""One install, process restarts and a changing loopback origin on a disposable AVD."""
import hashlib
import os
import subprocess
import time
import zipfile
from pathlib import Path

serial = os.environ['ANDROID_SERIAL']
assert serial.startswith('emulator-'), 'requires a disposable emulator'
pkg = 'org.wayfarerlab.audit'
apk = Path('out/courier.apk')
folder = Path('out/http')
trace = Path('out/requests.log')
digest = hashlib.sha256(apk.read_bytes()).hexdigest()
print('APK',digest,apk.stat().st_size)
with zipfile.ZipFile(apk) as archive:
    files = [p for p in archive.namelist() if p.startswith('assets/')]
    assert not any(p.startswith(('assets/tests/','assets/check.gd','assets/infra/network/loopback')) or
                   p.endswith(('.zip','.webp','.png','actors.json','land.bin')) for p in files)
    assert any('updater.gdc' in p for p in files)
    print('EXPORT',len(files),'entries', [p for p in files if p.endswith('.ctex')])


def adb(*args):
    return subprocess.check_output(['adb','-s',serial,*args],timeout=90)


def wait(pid, token):
    for _ in range(100):
        lines = adb('logcat','-d','--pid='+pid,'-s','godot').decode()
        if token in lines:
            assert 'SCRIPT ERROR' not in lines,lines
            return lines
        time.sleep(.4)
    raise RuntimeError(lines)


def shot(name):
    Path('out/'+name+'.png').write_bytes(adb('exec-out','screencap','-p'))


def launch(mode, version, expected, reason=''):
    adb('shell','am','force-stop',pkg)
    (folder/'mode').write_text(mode)
    start = len(trace.read_text().splitlines())
    adb('shell','am','start','-W','-n',pkg+'/com.godot.game.GodotAppLauncher')
    pid = adb('shell','pidof',pkg).decode().strip()
    lines = wait(pid,'VILLAGE_READY')
    requests = [row.split()[1] for row in trace.read_text().splitlines()[start:]]
    marker = 'CONTENT phase=ready version='+version+' reason='+reason
    print(mode,pid,requests,[x.split('godot   : ')[-1] for x in lines.splitlines() if 'CONTENT phase=' in x])
    assert marker in lines and requests==['/catalog.json',*expected],lines
    with open('out/launch.log','a') as log:
        log.write(lines)
    return pid


assert b'Success' in adb('install','--no-incremental',str(apk))
adb('reverse','tcp:41980','tcp:41980')
pid = launch('v1','v1',['/world.zip','/actors.zip'])
time.sleep(.6)
shot('android')
launch('v1','v1',[])
launch('v2','v2',['/actors.zip'])
launch('bad','v2',['/actors.zip'],'verification actors')
launch('cut','v2',['/actors.zip'],'verification actors')
launch('incompatible','v2',[],'catalog')
pid = launch('v2','v2',[])
shot('recovered')
print('PASS cold, restart, single change, wrong digest, short response, invalid schema, recovery')
