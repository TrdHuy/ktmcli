"""Index Unity serialized links and plugin uses without copying project assets."""
import csv
import json
import re
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

from migration import CLIENT, ROOT, tree
from inputs import read

GUID = re.compile(rb"(?m)^guid:\s*([a-fA-F0-9]{32})\s*$")
LINK = re.compile(rb"\bguid:\s*([a-fA-F0-9]{32})\b")
PLUGIN = {
    "MoonSharp": r"MoonSharp|DynValue|ScriptRuntimeException|LuaFunction",
    "SharpZLib": r"ICSharpCode|SharpZipLib|ZipInputStream|ZipOutputStream|ZipEntry|FastZip",
    "Joystick Pack": r"(?:Fixed|Dynamic|Variable|Floating)?Joystick",
    "SpriteGlow": r"SpriteGlow(?:Effect|Material)?",
    "MobilePostProcess": r"MobilePostProcessing",
}
MATCH = {name:re.compile(r"\b(?:"+tokens+r")\b") for name,tokens in PLUGIN.items()}


def contents(repo, files, suffixes=(".meta",".prefab",".unity",".cs")):
    # Stream the pinned blobs by hash. Never resolve paths against a dirty worktree.
    names = [p for p in files if p.endswith(suffixes)]
    with subprocess.Popen(["git","-C",str(repo),"cat-file","--batch"],
                          stdin=subprocess.PIPE,stdout=subprocess.PIPE) as batch:
        for name in sorted(names,key=lambda p:not p.endswith(".meta")):
            batch.stdin.write(files[name].encode()+b"\n")
            batch.stdin.flush()
            header = batch.stdout.readline().split()
            if len(header)!=3 or header[1]!=b"blob":
                raise ValueError(f"Missing blob for {name}")
            data = batch.stdout.read(int(header[2]))
            if batch.stdout.read(1)!=b"\n":
                raise ValueError(f"Incomplete blob for {name}")
            yield name,data
        batch.stdin.close()
        if batch.wait():
            raise RuntimeError("git cat-file failed")


def packages(cache, lock):
    owners = {}
    for name, info in lock.items():
        # Only match installed versions from the pinned Unity lockfile.
        version = info["version"]
        if not re.fullmatch(r"[0-9a-zA-Z_.-]+", version+name):
            continue
        folder = cache / (name+"@"+version)
        for meta in sorted(folder.rglob("*.meta")):
            match = GUID.search(meta.read_bytes())
            if match:
                owners[match[1].lower()] = "Packages/"+str(meta.relative_to(cache))[:-5]
    return owners


def index(entries, installed=None):
    installed = installed or {}
    owners = {}
    links = []
    scenes = []
    hits = []
    plugins = defaultdict(list)
    for source,data in entries:
        scope = source.split("/",1)[0]
        if source.endswith(".meta"):
            match = GUID.search(data)
            if match:
                key = (scope, match[1].lower())
                if key in owners:
                    raise ValueError(f"Duplicate GUID in {source} and {owners[key]}")
                owners[key] = source[:-5]
        elif source.endswith((".prefab",".unity")):
            if not data.startswith(b"%YAML"):
                raise ValueError(f"Not serialized YAML: {source}")
            kind = "game" if source.startswith(("Assets/Resources/","Assets/Scenes/")) else "sample"
            stats = Counter()
            for line,text in enumerate(data.splitlines(),1):
                for match in LINK.finditer(text):
                    guid = match[1].lower()
                    target = owners.get((scope,guid))
                    if target is None and scope=="Assets":
                        target = installed.get(guid)
                    category = "script" if b"m_Script:" in text else "asset"
                    links.append((kind,source,line,category,guid.decode(),target or "UNRESOLVED"))
                    stats[category]+=1
                    if target is None:
                        stats["unresolved"]+=1
                    elif target.startswith("Assets/Plugins/"):
                        hits.append((target.split("/")[2],source,line,category,target))
            scenes.append((kind,source,stats["script"],stats["asset"],stats["unresolved"]))
        elif source.startswith("Assets/Plugins/"):
            if source.endswith(".cs"):
                plugins[source.split("/")[2]].append(source)
        elif source.startswith("Assets/Scripts/") and source.endswith(".cs"):
            for line,text in enumerate(data.decode("utf-8-sig",errors="replace").splitlines(),1):
                code = text.split("//",1)[0]
                for name,pattern in MATCH.items():
                    for token in set(pattern.findall(code)):
                        hits.append((name,source,line,"token",token))
    return scenes,links,sorted(hits),plugins


def write(folder,name,header,rows):
    with (folder/name).open("w",encoding="utf-8",newline="") as handle:
        writer = csv.writer(handle,delimiter="\t",lineterminator="\n")
        writer.writerow(header.split())
        writer.writerows(rows)


def main():
    repo = ROOT/"Client"
    files = tree(repo,CLIENT)
    lock = json.loads(read("Client", "Packages/packages-lock.json"))["dependencies"]
    installed = packages(repo/"Library/PackageCache",lock)
    scenes,links,hits,plugins = index(contents(repo,files),installed)
    out = Path("out/migration")
    out.mkdir(exist_ok=True,parents=True)
    write(out,"scenes.tsv","kind source scripts assets unresolved",scenes)
    write(out,"links.tsv","kind source line category guid target",links)
    write(out,"plugin-uses.tsv","plugin source line category match",hits)
    write(out,"plugins.tsv","plugin source blob",
          ((k,p,files[p]) for k in sorted(plugins) for p in sorted(plugins[k])))
    print("Package GUIDs",len(installed),"resolved",sum(r[-1].startswith("Packages/") for r in links))
    print("Pinned",CLIENT,"scenes and prefabs",Counter(r[0] for r in scenes))
    for name,paths in sorted(plugins.items()):
        related = [h for h in hits if h[0]==name and h[1].startswith(("Assets/Scripts/","Assets/Resources/","Assets/Scenes/"))]
        print(name,len(paths),"files, runtime candidates",len({h[1] for h in related}),Counter(h[3] for h in related))
    for category in ("game","sample"):
        print(category,"unresolved links",Counter(r[3] for r in links if r[0]==category and r[-1]=="UNRESOLVED"))


if __name__=="__main__":
    main()
