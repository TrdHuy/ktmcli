"""Reproduce the plugin triage for the pinned Unity sources, without editing coverage."""

import argparse
import csv
import json
import re
import subprocess
import tempfile
from collections import Counter, defaultdict, deque
from pathlib import Path
from xml.etree import ElementTree

from dependencies import CLIENT, GUID, LINK, ROOT, contents, index, tree, write
from inputs import REPOS, git
from migration import LEDGER
from plugin_reach import inspect

PREFIX = "Assets/Plugins/"
SHARP = PREFIX + "SharpZLib/"
SCRIPT = "Assets/Scripts/"
ZIP_MAIN = "KTZipFileManager.cs"
LITERALS = re.compile(
    r'//[^\n]*|/\*.*?\*/|@"(?:""|[^"])*"|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'',
    re.DOTALL,
)
SYMBOL = re.compile(r"\b(?:class|struct|interface|enum)\s+(\w+)")
WORD = re.compile(r"\b[A-Za-z_]\w*\b")
CALL = re.compile(r"\bKTZipFileManager\s*\.\s*(\w+)\s*\(")
DYNAMIC = re.compile(
    r"\b(Resources\s*\.\s*Load(?:All|Async)?|Shader\s*\.\s*Find|LoadAsset(?:Async|WithSubAssets)?|LoadFromMemory(?:Async)?|LoadFromFile(?:Async)?|AddComponent|GetComponent|SendMessage)\s*(?:<[^>\n]+>)?\s*\("
)
FAMILIES = re.compile(
    rb"\b(?:MoonSharp\w*|SharpZipLib|ICSharpCode|SpriteGlow\w*|MobilePostProcess\w*|(?:Dynamic|Floating|Fixed|Variable)?Joystick)\b",
    re.IGNORECASE,
)
INTEREST = (
    ".cs",
    ".asset",
    ".unity",
    ".prefab",
    ".xml",
    ".config",
    ".json",
    ".asmdef",
    ".asmref",
    ".mat",
    ".shader",
    ".txt",
    ".bytes",
    ".dll",
)


def code(raw):
    return LITERALS.sub(
        lambda m: " " + "\n" * m[0].count("\n"), raw.decode("utf-8-sig", "replace")
    )


def zip_paths(entries):
    """Conservative file-level closure from shipping entry points, not a linker."""
    tokens, owners = {}, defaultdict(set)
    calls, roots = [], set()
    for path, raw in entries.items():
        if not path.endswith(".cs"):
            continue
        if path.startswith(SHARP):
            text = code(raw)
            text = re.sub(r"(?m)^[ \t]*(?:#|using\s)[^\n]*", "", text)
            # Enum members such as CompressionMethod.BZip2 are not type edges.
            body = re.sub(r"\benum\s+\w+[^{]*\{[^}]*}", "", text)
            body = re.sub(r"\bICSharpCode(?:\.\w+)*\.(\w+)", r"\1", body)
            tokens[path] = set(WORD.findall(re.sub(r"\.\s*\w+", "", body)))
            for symbol in SYMBOL.findall(text):
                owners[symbol].add(path)
        elif path.startswith(SCRIPT):
            text = code(raw)
            if path.endswith("/" + ZIP_MAIN):
                continue
            for match in CALL.finditer(text):
                calls.append((path, text.count("\n", 0, match.start()) + 1, match[1]))
            if re.search(r"\bZipStrings\s*\.\s*CodePage", text):
                roots.add("ZipStrings")
    called = {r[2] for r in calls}
    if called - {"UnZipFile", "UnZipFileAsync"}:
        raise ValueError(f"Revisit ZIP entry points: {sorted(called)}")
    if called:
        roots.update(("ZipInputStream", "ZipEntry"))
    paths = {}
    queue = deque((symbol, ()) for symbol in sorted(roots))
    while queue:
        symbol, prefix = queue.popleft()
        for source in sorted(owners[symbol]):
            if source in paths:
                continue
            route = prefix + (symbol,)
            paths[source] = " > ".join(route)
            queue.extend(
                (name, route) for name in sorted(tokens[source] & owners.keys())
            )
    return paths, calls


def proposal(path, zip_routes):
    group = path.split("/")[2]
    if group == "MoonSharp":
        return "NO_USE_FOUND", "interpreter"
    if group == "SharpZLib":
        if path in zip_routes:
            return "GODOT", zip_routes[path]
        return "NO_USE_FOUND", "outside-zip-reader"
    if group == "Joystick Pack":
        if "/Editor/" in path:
            return "NO_USE_FOUND", "editor"
        if Path(path).stem in ("Joystick", "FloatingJoystick"):
            return "GODOT", "floating"
        return "NO_USE_FOUND", "sample"
    if group == "SpriteGlow":
        return "PORT", "outline"
    if group == "MobilePostProcess":
        return "PORT", "camera"
    raise ValueError(f"Unreviewed plugin: {path}")


def tsv(path):
    with path.open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle, delimiter="\t"))


def verify_plugins(files, previous):
    expected = {
        p: blob
        for p, blob in files.items()
        if p.startswith(PREFIX) and p.endswith(".cs")
    }
    if previous.exists():
        rows = tsv(previous)
        if (
            len(rows) != len(expected)
            or {r["source"]: r["blob"] for r in rows} != expected
        ):
            raise ValueError(
                "Stale plugins.tsv. Rebuild it with scripts/dependencies.py."
            )
    return expected


def binary_edges(entries):
    libraries = sorted(p for p in entries if p.lower().endswith(".dll"))
    if not libraries:
        return []
    with tempfile.TemporaryDirectory() as temp:
        base = Path(temp)
        for n, path in enumerate(libraries):
            (base / f"{n}.dll").write_bytes(entries[path])
        (base / "Program.cs").write_bytes(
            Path(__file__).with_name("plugin_metadata.cs").read_bytes()
        )
        (base / "Audit.csproj").write_text(
            '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType>'
            "<TargetFramework>net8.0</TargetFramework><NuGetAudit>false</NuGetAudit>"
            "</PropertyGroup></Project>",
            encoding="utf-8",
        )
        subprocess.run(
            ["dotnet", "run", "--project", "Audit.csproj"], cwd=base, check=True
        )
        with (base / "references.tsv").open(encoding="utf-8") as stream:
            return [
                (libraries[int(n)], 0, kind, name)
                for n, kind, name in csv.reader(stream, delimiter="\t")
            ]


def extra_edges(entries):
    """Include material dependencies, strings and assembly declarations outside scene YAML."""
    edges = set()
    owners = {}
    for name, raw in entries.items():
        if name.startswith(PREFIX) and name.endswith(".meta"):
            guid = GUID.search(raw)
            if guid:
                owners[guid[1].lower()] = name[:-5]
    for path, raw in entries.items():
        if not path.lower().endswith(INTEREST):
            continue
        if path.endswith(".asmdef"):
            assembly = json.loads(raw.decode("utf-8-sig"))
            edges.add((path, 0, "assembly", assembly["name"]))
            for reference in assembly.get("references", []):
                edges.add((path, 0, "assembly-reference", reference))
        if path.endswith(".dll"):
            edges.add((path, 0, "dll", ""))
            for match in FAMILIES.finditer(raw.replace(b"\0", b"")):
                edges.add((path, 0, "binary-name", match[0].decode()))
        if path.startswith(SCRIPT) and path.endswith(".cs"):
            text = code(raw)
            for match in DYNAMIC.finditer(text):
                kind = "lookup" if "<" not in match[0] else "generic"
                edges.add(
                    (path, text.count("\n", 0, match.start()) + 1, kind, match[1])
                )
        if path.startswith("Assets/") and path.endswith(
            (".mat", ".asset", ".asmdef", ".asmref", ".json", ".xml", ".config")
        ):
            for n, line in enumerate(raw.splitlines(), 1):
                for link in LINK.finditer(line):
                    dest = owners.get(link[1].lower())
                    if dest:
                        edges.add((path, n, "guid", dest))
        if not path.startswith(PREFIX) and path.endswith(
            (
                ".cs",
                ".xml",
                ".asset",
                ".config",
                ".json",
                ".prefab",
                ".unity",
                ".asmdef",
            )
        ):
            for n, line in enumerate(raw.splitlines(), 1):
                for hit in FAMILIES.finditer(line):
                    edges.add((path, n, "name", hit[0].decode()))
    return sorted(edges)


def asset_checks(entries):
    paths = {
        name: set(tree(ROOT / name, REPOS[name]))
        for name in ("Extension", "ClientResources")
    }
    npc = ElementTree.fromstring(entries["Assets/config/npc.xml"])
    scripts = {
        node.get("LuaScriptFile") for node in npc.iter() if node.get("LuaScriptFile")
    }
    missing = [
        name for name in scripts if "LuaScripts/" + name not in paths["Extension"]
    ]
    candidates = [
        name
        for name in paths["ClientResources"]
        if Path(name).suffix.lower() in (".lua", ".luac", ".dll", ".asmdef", ".asmref")
        or re.search(r"\.(lua|luac|dll)(?:\.|$)", name, re.IGNORECASE)
        or Path(name).name.lower() == "extension.unity3d"
        or FAMILIES.search(name.encode())
    ]
    return len(scripts), missing, sorted(candidates)


def validate(entries, uses, links, routes, calls, reach, missing, candidates):
    """Invariants for this pin. Fail rather than reusing a decision after a new dependency."""
    runtime = Counter(
        (plugin, Path(target).name)
        for plugin, source, _, kind, target in uses
        if kind == "script"
        and source.startswith(("Assets/Scenes/", "Assets/Resources/"))
    )
    expected = Counter(
        {
            ("SpriteGlow", "SpriteGlowEffect.cs"): 7,
            ("Joystick Pack", "FloatingJoystick.cs"): 1,
            ("MobilePostProcess", "MobilePostProcessing.cs"): 1,
        }
    )
    if runtime != expected:
        raise ValueError(f"Changed runtime prefab bindings: {runtime}")
    if len(routes) != 28 or len(calls) != 4:
        raise ValueError("ZIP dependency graph changed")
    if (
        missing
        or candidates
        or any(reason in ("name", "guid", "script") for _, _, reason in reach)
    ):
        raise ValueError("Unexpected interpreter or resource reference")
    if any(
        kind == "native"
        or (
            kind in ("binary-name", "assembly-ref", "assembly-reference", "type-ref")
            and FAMILIES.search(name.encode())
        )
        for _, _, kind, name in links
    ):
        raise ValueError("Check plugin assembly links")
    for target in ("MobilePostProcess.shader", "SpriteOutline.shader"):
        if not any(
            kind == "guid" and name.endswith("/" + target) for _, _, kind, name in links
        ):
            raise ValueError("Missing material binding: " + target)
    if not any(
        b"Shader.Find(" in data and b'"Sprites/Outline"' in data
        for path, data in entries.items()
        if path.endswith("/SpriteGlowMaterial.cs")
    ):
        raise ValueError("Check SpriteGlow shader lookup")


def run(out):
    repo = ROOT / "Client"
    files = tree(repo, CLIENT)
    for row in git("Client", "ls-tree", "-r", "-z", CLIENT).split(b"\0"):
        if row.startswith(b"160000 "):
            del files[row.split(b"\t", 1)[1].decode()]
    sources = verify_plugins(files, out / "plugins.tsv")
    entries = dict(contents(repo, files, ("",)))
    _, _, uses, groups = index(entries.items())
    cache = out / "plugin-uses.tsv"
    if cache.exists() and Counter(tuple(row.values()) for row in tsv(cache)) != Counter(
        tuple(map(str, row)) for row in uses
    ):
        raise ValueError("Stale plugin-uses.tsv. Rebuild scripts/dependencies.py.")
    if {p for files in groups.values() for p in files} != sources.keys():
        raise ValueError("Plugin inventory mismatch")
    totals, reach = inspect(entries.items())
    links = extra_edges(entries) + binary_edges(entries)
    routes, calls = zip_paths(entries)
    scripts, missing, candidates = asset_checks(entries)
    tracked = {r["source"]: r for r in tsv(LEDGER) if r["source"] in sources}
    rows = []
    for source, blob in sorted(sources.items()):
        if source in tracked and tracked[source]["blob"] != blob:
            raise ValueError(f"Stale ledger entry: {source}")
        action, reason = proposal(source, routes)
        rows.append(
            (
                source.split("/")[2],
                source,
                blob,
                tracked.get(source, {}).get("state", "TODO"),
                action,
                reason,
            )
        )
    out.mkdir(exist_ok=True, parents=True)
    write(out, "plugin-audit.tsv", "plugin source blob ledger proposal evidence", rows)
    write(
        out,
        "plugin-audit-links.tsv",
        "source line kind target",
        sorted(
            links
            + [(p, i, "zip-call", name) for p, i, name in calls]
            + [(p, i, "plugin-" + kind, what) for _, p, i, kind, what in uses]
            + [(p, i, "interpreter", kind) for p, i, kind in reach]
            + [(p, 0, "resource-candidate", "") for p in candidates]
        ),
    )
    print(
        CLIENT,
        len(rows),
        "tracked",
        len(tracked),
        "todo",
        dict(Counter(r[4] for r in rows if r[3] == "TODO")),
    )
    print(
        "DLL",
        totals["libraries"],
        "links",
        dict(Counter(x[2] for x in links)),
        "ZIP",
        len(calls),
        len(routes),
    )
    print(
        "NPC paths",
        scripts,
        "missing",
        len(missing),
        "resource candidates",
        len(candidates),
    )
    validate(entries, uses, links, routes, calls, reach, missing, candidates)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=Path("out/migration"))
    run(parser.parse_args().out)
