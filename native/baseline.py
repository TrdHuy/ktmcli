"""Extract the last client that still held the GDScript rules, for comparisons.

The game itself only calls ktmcore. The tests in scripts/test_core_*.gd compare
it with the original GDScript, which is read from this pinned commit into
out/baseline. The module tests (scripts/test_client_app.gd, test_game_module.gd,
test_ui_module.gd) compare the client with the main.gd it replaced, read with
everything it used into out/truoc-module. Nothing there is part of the project
or of an export.
"""
from io import BytesIO
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parents[1]
COMMIT = "cab77eea"
TAG = "baseline/gdscript-20261218"
DEST = ROOT / "out/baseline"
# Step 3b of the module refactor, the last commit where main.gd still ran on the same files.
MODULE_COMMIT = "3525ae5389540e778c95954f4f15a1ea810d8813"
# Panels rebuilt on purpose after 3b. Only these files come from the second commit, which is step 3b with the pull
# requests below merged into it. Everything else is still compared with the client of step 3b.
PANEL_COMMIT = "0b1ebdf9152e49ea817fb1590ebe88f224719c31"
PANELS = {
    "Bảng dựng từ prefab, bàn phím (#159, #161, #179)": """scripts/legacy_main.gd
        infra/content/asset_loader.gd infra/content/panel_layouts.gd ui/prefab_view.gd ui/keyboard_lift.gd
        ui/screen.gd ui/view.gd ui/local_scroll.gd""",
    "Nhân Vật (#161, #163)": """ui/profile.gd ui/profile_gear.gd ui/role_window.gd ui/role_details.gd
        ui/role_preview.gd ui/standing.gd ui/titles.gd""",
    "Bản Đồ (#179)": "ui/local_map.gd ui/locations.gd ui/map_window.gd ui/world_map.gd",
    "Chấm quái trên bản đồ nhỏ (#189)": "game/radar.gd",
    "Kỳ Trân Các (#180)": "ui/tokens.gd ui/token_shelf.gd ui/token_window.gd ui/fit_text.gd",
    "Cửa hàng NPC (#175)": """game/shop.gd game/bag_items.gd ui/shop.gd ui/shop_art.gd ui/shop_shelf.gd
        ui/npc_counter.gd ui/money_box.gd ui/money_grid.gd""",
    "Chữ bị cắt: tên bản đồ, quái, kỹ năng, Hành Trang, Thiết Lập (#177, #178)": """ui/hud/overlay.gd ui/target_face.gd
        ui/skill_tree.gd ui/quick_items.gd ui/bag.gd ui/item_box.gd ui/settings.gd""",
}
MODULE_DEST = ROOT / "out/truoc-module"


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True)


def pinned(sha, ref):
    commit = git("rev-parse", "-q", "--verify", sha + "^{commit}")
    if commit.returncode:
        # Shallow CI checkouts do not hold the commit.
        git("fetch", "-q", "--depth=1", "origin", ref).check_returncode()
        commit = git("rev-parse", "-q", "--verify", sha + "^{commit}")
        commit.check_returncode()
    return commit.stdout.decode().strip()


def extract(sources, dest, stamp, keep, rewrite):
    done = dest / "commit"
    if done.exists() and done.read_text() == stamp:
        return
    shutil.rmtree(dest, ignore_errors=True)
    dest.mkdir(parents=True)
    for sha, paths in sources:
        unpack(sha, dest, paths, keep, rewrite)
    done.write_text(stamp)
    print("PASS baseline", *(sha[:8] for sha, _ in sources), sum(1 for _ in dest.rglob("*.gd")), "scripts")


def unpack(sha, dest, paths, keep, rewrite):
    archive = git("archive", sha, *paths)
    archive.check_returncode()
    with tarfile.open(fileobj=BytesIO(archive.stdout)) as tar:
        for entry in tar:
            path = keep(Path(entry.name)) if entry.isfile() else None
            if path is None:
                continue
            (dest / path).parent.mkdir(parents=True, exist_ok=True)
            (dest / path).write_text(rewrite(tar.extractfile(entry).read().decode()))


def rules():
    def keep(name):
        path = name.relative_to("client")
        return None if path.suffix != ".gd" or path.parts[0] == "tests" or path.name == "check.gd" else path

    def rewrite(source):
        # Scripts refer to each other inside this folder, other resources stay in the project,
        # where the pinned folders game, infra and ui are now under src.
        source = re.sub(r"res://([\w./-]+\.gd)\b", lambda match: f"{DEST}/{match[1]}", source)
        return re.sub(r"res://(game|infra|ui)/", r"res://src/\1/", source)

    sha = pinned(COMMIT, f"refs/tags/{TAG}:refs/tags/{TAG}")
    extract([(sha, ["client"])], DEST, f"{sha} {DEST} src", keep, rewrite)


def modules():
    def keep(name):
        if name == Path("scripts/legacy_main.gd"):
            return Path("main.gd")
        if name.parts[0] != "client" or "tests" in name.parts:
            return None
        return name.relative_to("client") if name.suffix in (".gd", ".tres", ".gdshader") else None

    def rewrite(source):
        return re.sub(r"res://((?:src|libs)/[\w./-]+\.(?:gd|tres|gdshader))\b",
                      lambda match: f"{MODULE_DEST}/{match[1]}", source)

    sha = pinned(MODULE_COMMIT, MODULE_COMMIT)
    later = pinned(PANEL_COMMIT, PANEL_COMMIT)
    panels = [name if name.startswith("scripts/") else "client/src/" + name for names in PANELS.values() for name in names.split()]
    extract([(sha, ["client/src", "client/libs", "scripts/legacy_main.gd"]), (later, panels)],
            MODULE_DEST, f"{sha} {later} {MODULE_DEST}", keep, rewrite)


def main():
    rules()
    modules()


if __name__ == "__main__":
    main()
