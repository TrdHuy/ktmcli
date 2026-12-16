"""Check apparently unused MonoBehaviours against the pinned client tree."""
import re
from collections import defaultdict
from pathlib import Path

from dependencies import CLIENT, GUID, LINK, ROOT, contents, tree, write

BASE = "Assets/Scripts/FSPlay/KiemVu/Utilities/UnityComponent/"
CANDIDATES = (
    "AnimatedSprite", "FadeAnimation", "FitCollider2D", "ForceRebuildUILayout",
    "LockRotation", "LockZ", "SpriteTransition", "SpriteZoom", "SwingSprite",
)


def references(entries, names):
    owners = {}
    tokens = re.compile(rb"\b(?:" + b"|".join(n.encode() for n in names) + rb")\b")
    hits = defaultdict(set)
    for path, data in entries:
        if path.endswith(".meta"):
            if path.startswith(BASE) and path.endswith(".cs.meta"):
                name = Path(path[:-8]).name
                if name in names:
                    guid = GUID.search(data)
                    if not guid or guid[1].lower() in owners:
                        raise ValueError(path)
                    owners[guid[1].lower()] = name
            continue
        for match in tokens.finditer(data):
            name = match[0].decode()
            if path != BASE + name + ".cs":
                hits[name].add(path)
        for match in LINK.finditer(data):
            name = owners.get(match[1].lower())
            if name:
                hits[name].add(path)
    if set(owners.values()) != set(names):
        raise ValueError("Missing component metadata")
    return hits


def main():
    repo = ROOT / "Client"
    files = tree(repo, CLIENT)
    # A known component in MainGame guards against accidentally scanning no scenes.
    names = (*CANDIDATES, "FPSCounter")
    entries = contents(repo, files, (".cs.meta", ".cs", ".prefab", ".unity", ".asset", ".asmdef", ".xml"))
    hits = references(entries, names)
    if not any(path.endswith("/MainGame.unity") for path in hits["FPSCounter"]):
        raise ValueError("Missing MainGame control")
    out = Path("out/migration")
    out.mkdir(parents=True, exist_ok=True)
    write(out, "component-usage.tsv", "name source blob reference",
          ((n, BASE+n+".cs", files[BASE+n+".cs"], ref)
           for n in names for ref in sorted(hits[n]) or ["-"]))
    for name in names:
        print(name, len(hits[name]))


if __name__ == "__main__":
    main()
