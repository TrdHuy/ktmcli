"""Look for references to the Lua interpreter outside its own pinned source tree."""
import re
import subprocess
from collections import Counter
from pathlib import Path

from dependencies import CLIENT, ROOT, GUID, LINK, contents, tree, write

ROOT_PATH = "Assets/Plugins/MoonSharp/"
LOAD = re.compile(rb"\b(?:Type\s*\.\s*GetType|Assembly\s*\.\s*Load(?:From|File)?|GetAssemblies|CreateInstance|GetTypes|GetMethod|GetField|GetProperty|LoadString|LoadFile|DoString|DoFile|RunString|RunFile)\s*\(")
NAMES = re.compile(rb"(?i)\b(?:moonsharp\w*|dynvalue|scriptRuntimeException|scriptOptions|luafunction|luaenv|interopregistrationpolicy)\b")
LUA = re.compile(rb"(?i)\.luac?\b")


def inspect(entries):
    guids = {}
    links = []
    hits = set()
    totals = Counter()
    for name, data in entries:
        totals["blobs"] += 1
        if name.startswith(ROOT_PATH):
            if name.endswith(".cs"):
                totals["sources"] += 1
            if name.endswith(".meta"):
                match = GUID.search(data)
                if match:
                    guids[match[1].lower()] = name[:-5]
            continue
        if name.lower().endswith((".lua",".luac")):
            hits.add((name,0,"script"))
        if name.endswith(".dll"):
            totals["libraries"] += 1
        # A CLR type name can appear as UTF-8 metadata or a UTF-16 string literal.
        if NAMES.search(data) or (b"\0" in data and NAMES.search(data.replace(b"\0",b""))):
            hits.add((name,0,"name"))
        if name.endswith((".cs",".xml",".json",".txt",".asset",".prefab",".unity",".asmdef")):
            for i,line in enumerate(data.splitlines(),1):
                for match in LINK.finditer(line):
                    links.append((name,i,match[1].lower()))
                if LUA.search(line):
                    hits.add((name,i,"script-reference"))
                if name.endswith(".cs"):
                    for call in LOAD.finditer(line):
                        hits.add((name,i,"dynamic:"+call[0].decode().split("(")[0].strip()))
    for name,i,guid in links:
        if guid in guids:
            hits.add((name,i,"guid"))
    totals["guids"] = len(guids)
    return totals,sorted(hits)


if __name__ == "__main__":
    repo = ROOT/"Client"
    files = tree(repo,CLIENT)
    records = subprocess.check_output(["git","-C",repo,"ls-tree","-r","-z",CLIENT]).split(b"\0")
    paths = [row.split(b"\t",1)[1].decode() for row in records if row.startswith(b"160000 ")]
    for path in paths:
        del files[path]
    print("Separate submodules",paths)
    totals,hits = inspect(contents(repo,files,("",)))
    out = Path("out/migration")
    out.mkdir(exist_ok=True,parents=True)
    write(out,"interpreter.tsv","source line reason",hits)
    print(CLIENT,dict(totals),dict(Counter(row[2] for row in hits)))
    from inputs import git, read, REPOS
    import xml.etree.ElementTree as ET

    names = {repo:set(git(repo,"ls-tree","-r","--name-only",REPOS[repo]).decode().splitlines())
             for repo in ["Extension","ClientResources"]}
    values = {row.get("LuaScriptFile") for row in ET.fromstring(read("Client","Assets/config/npc.xml")).iter()
              if row.get("LuaScriptFile")}
    for key,paths in names.items():
        print(key, "scripts",sum(p.lower().endswith((".lua",".luac")) for p in paths),
              "named bundles",sum(Path(p).name.lower()=="extension.unity3d" for p in paths))
    print("NPC script paths",len(values),"found in server extension",
          sum("LuaScripts/"+p in names["Extension"] for p in values))
