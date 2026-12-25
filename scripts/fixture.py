"""Prepare the real content once, then vary only the test server's responses."""

import hashlib
import io
import json
import tempfile
import zipfile
from importlib.metadata import version
from pathlib import Path

from inputs import REPOS, git
from panel_layouts import font_enabled
from sprite_image import reject_blank
from startup_image import publish

dest = Path("out/http")


def archive(files):
    result = io.BytesIO()
    with zipfile.ZipFile(result, "w") as z:
        for key, data in sorted(files.items()):
            z.writestr(zipfile.ZipInfo(key), data, compress_type=zipfile.ZIP_DEFLATED)
    return result.getvalue()


def fingerprint():
    digest = hashlib.sha256()
    for file in ["inputs.py", "monster_catalog.py", "region_data.py", "map_packs.py", "convert.py", "travel.py", "catalogs.py", "visuals.py", "journal.py", "body_sets.py", "bundled_outfit.py", "goods.py", "config_paths.py", "drop_art.py", "role_intro.py", "creation_skin.py", "top_art.py", "recharge_art.py", "monthly_art.py", "decoration_art.py", "welfare_art.py", "daily_art.py", "milestone_art.py", "query_art.py", "round_art.py", "prayer_art.py", "family_art.py", "refine_art.py", "enhance_art.py", "resource_bonus_art.py", "crystal_art.py", "skill_tree_art.py", "advertise_art.py", "disconnect_art.py", "settings_art.py", "event_art.py", "skill_bar_art.py", "shell_art.py", "lucky_art.py", "bag_art.py", "bag_window_art.py", "shop_art.py", "unity_prefab.py", "panel_layouts.py", "tooltip_art.py", "login_art.py", "modifiers.py", "spells.py", "status_effects.py", "fixture.py", "startup_image.py", "sprite_image.py", "stickers.py", "requirements.txt"]:
        digest.update(Path(__file__).with_name(file).read_bytes())
    for package in ["UnityPy", "Pillow", "PyYAML"]:
        digest.update(version(package).encode())
    if font_enabled():
        digest.update(b"panel font")
    return digest.hexdigest()


def cached(folder, key):
    try:
        meta = json.loads((folder / "prepared.json").read_text())
        return (
            meta["key"] == key
            and set(meta["files"])
            == {
                rev + "/" + name
                for rev in ("v1", "v2", "v3")
                for name in ("catalog.json", "loading.png", "actors.zip", "world.zip", "intro.zip", "outfit.zip")
            }
            and all(
                hashlib.sha256((folder / name).read_bytes()).hexdigest() == sha
                for name, sha in meta["files"].items()
            )
        )
    except (OSError, ValueError, KeyError):
        return False


def compact_backgrounds(world):
    """Use the existing WebP decoder only when every RGBA byte survives."""
    from PIL import Image

    for key in ("skill_icons", "map_back", "config_back", "login_scene"):
        name = key + ".png"
        if name not in world:
            continue
        source = Image.open(io.BytesIO(world[name])).convert("RGBA")
        buf = io.BytesIO()
        source.save(buf, "WEBP", lossless=True, exact=True, method=3)
        if buf.tell() >= len(world[name]):
            continue
        decoded = Image.open(buf).convert("RGBA")
        if decoded.size != source.size or decoded.tobytes() != source.tobytes():
            raise ValueError(f"Changed pixels in {key}")
        world[key + ".webp"] = buf.getvalue()
        del world[name]


def package(art, folder):
    def atlas(name, prefix):
        info = (art / name).read_bytes()
        return {
            "index.json": info,
            **{
                key + ".png": (art / (prefix + key + ".png")).read_bytes()
                for key in json.loads(info)
            },
        }

    sheets = atlas("actors.json", "")
    world = {
        p.name: p.read_bytes()
        for p in art.iterdir()
        if p.suffix in (".png", ".webp", ".bin", ".json", ".wav", ".ttf")
        and p.name not in sheets
        and p.name not in ("actors.json", "outfit.json")
        and not p.name.startswith("alt-")
    }
    compact_backgrounds(world)
    loading = world.pop("download_back.png")
    intro = {key: world.pop(key) for key in list(world) if key.startswith("role_intro")}
    outfit = atlas("outfit.json", "alt-")
    for files in (sheets, world, intro, outfit):
        reject_blank(files)
    packs = {"intro": archive(intro), "world": archive(world), "outfit": archive(outfit)}
    for rev in ("v1", "v2", "v3"):
        # Simulate a one-pack revision without changing any gameplay timing.
        table = json.loads(sheets["index.json"])
        sheets["index.json"] = json.dumps(table, indent=int(rev[1])).encode()
        packs["actors"] = archive(sheets)
        doc = {"schema": 1, "version": rev, "min_app": 1, "max_app": 1, "packs": {}}
        path = folder / rev
        path.mkdir(parents=True)
        doc["loading"] = publish(path, loading)
        for name, data in packs.items():
            if len(data) > 64 * 1024 * 1024:
                raise ValueError(f"Pack {name} exceeds client limit ({len(data)} bytes)")
            entry = {
                "url": name + ".zip",
                "group": "optional" if name == "outfit" else "required",
                "size": len(data),
                "sha256": hashlib.sha256(data).hexdigest(),
            }
            doc["packs"][name] = entry
            (path / entry["url"]).write_bytes(data)
        (path / "catalog.json").write_text(json.dumps(doc, sort_keys=True, indent=2))


def main():
    key = fingerprint()
    dest.parent.mkdir(exist_ok=True)
    for repo, sha in REPOS.items():
        git(repo, "cat-file", "-e", sha + "^{commit}")
        print("PIN", repo, sha)
    if cached(dest, key):
        print("REUSE verified content", key)
    else:
        from convert import convert
        from stickers import atlas

        with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
            root = Path(tmp)
            art = root / "art"
            art.mkdir()
            convert(root / "source", art)
            from role_intro import build
            from creation_skin import build as build_creation
            build_creation(art)
            build(art)
            atlas().save(art / "stickers.png")
            folder = root / "result"
            package(art, folder)
            hashes = {
                str(p.relative_to(folder)): hashlib.sha256(p.read_bytes()).hexdigest()
                for p in folder.glob("v*/*")
            }
            (folder / "prepared.json").write_text(
                json.dumps({"key": key, "files": hashes, "inputs": REPOS}, indent=2)
            )
            dest.mkdir(exist_ok=True)
            for name in [*hashes, "prepared.json"]:
                (dest / name).parent.mkdir(exist_ok=True)
                (folder / name).replace(dest / name)
            print("PREPARED", key)
    for rev in ("v1", "v2", "v3"):
        print(
            "REVISION",
            rev,
            json.dumps(
                json.loads((dest / rev / "catalog.json").read_text())["packs"],
                sort_keys=True,
            ),
        )
    (dest / "mode").write_text("v1")


if __name__ == "__main__":
    main()
