"""Read only the selected blobs, always by commit, never from the working tree."""

import fnmatch
import os
import subprocess
import xml.etree.ElementTree as ET
from functools import lru_cache
from pathlib import Path

RES = "2aeeb167d2742255219eaadd28527ebe4c8d09b1"
CLIENT = "67914e664ec805c9083f71f6ee1431f7478e4325"
EXTENSION = "f02a9bdfd179aa60ba27cba7ba116ba9319dd134"
REPOS = {"ClientResources": RES, "Client": CLIENT, "Extension": EXTENSION}
ROOT = Path(os.getenv("INPUT_ROOT", ".."))
STICK_SOURCES = ("Assets/Plugins/Joystick Pack/Scripts/Base/Joystick.cs",
                 "Assets/Plugins/Joystick Pack/Scripts/Joysticks/FloatingJoystick.cs")
SCENE = "Config/MapConfig/shiguzhen/"
CONFIG = "Config/Config/KT_NPC/NPCs.xml"
SORT = "Assets/config/characteractionset/characteractionsetlayersort.xml"
ACTIONS = [
    ("FreeNormalStand", "kongshou", 100),
    ("FreeWalk", "kongshou", 50),
    ("FreeRun", "kongshou", 30),
    ("FreeAttack", "kongshou", 90),
    ("MeleeWNormalStand", "danshoujian01", 100),
    ("MeleeWWalk", "danshoujian01", 50),
    ("MeleeWRun", "danshoujian01", 30),
    ("MeleeWCut", "danshoujian01", 62),
]


def git(repo, *args, **kw):
    try:
        return subprocess.check_output(["git", "-C", str(ROOT / repo), *args], **kw)
    except subprocess.CalledProcessError:
        raise SystemExit(
            f"Cannot read {repo} at {REPOS[repo]}. Check INPUT_ROOT, revision and private read permissions."
        )


@lru_cache(None)
def read(repo, path):
    return git(repo, "show", REPOS[repo] + ":" + path)


def prepare(root):
    for repo, sha in REPOS.items():
        git(repo, "cat-file", "-e", sha + "^{commit}")
        print("INPUT", repo, sha)
    tree = {}
    for line in git("ClientResources", "ls-tree", "-r", RES).decode().splitlines():
        meta, path = line.split("\t")
        tree[path] = meta.split()[-1]
    selected = set()

    def choose(pattern):
        matches = sorted(fnmatch.filter(tree, pattern))
        if not matches:
            raise FileNotFoundError(pattern)
        selected.add(matches[0])
        return matches[0]

    choose("Effect_0/Data/Resources/Effect/DefaultShadow.unity3d")
    for n in range(1, 33):
        choose(f"Map/shiguzhen/Data/Resources/Map/shiguzhen/Image/{n}.unity3d")
    for name in ["MainGame/MainUI", "RoleAvarta", "Elemental", "AnimatedTitle/Office", "AnimatedTitle/Mantle", "MainGame/LocalMapQuestIcon", "MainGame/StarIcon", "MainGame/FriendBox", "MainGame/TeamFrame","MainGame/GMCommand"]:
        choose(f"UI_0/Data/Resources/UI/{name}.unity3d")
    for sex in ("Male", "Female"):
        for action, weapon, _ in ACTIONS:
            for part in ["Weapon/" + weapon, "Armor/armor00", "Helm/helm00"] + (
                ["Armor/armor01", "Helm/helm01"] if action.startswith("Free") else []
            ):
                for d in range(8):
                    choose(
                        f"CharacterActionSet_*/Data/Resources/CharacterActionSet/{sex}/{part}/{action}_{d}.unity3d"
                    )
    types = {
        x.get("ID"): x.get("ResName")
        for x in ET.fromstring(read("Extension", CONFIG)).iter("NPC")
    }
    # Unity MonsterAnimationManager.GetSprites uses the direction only for Use8Dir sets.
    directions = {
        node.get("ID"): node.get("Use8Dir", "false").lower() == "true"
        for node in ET.fromstring(
            read("Client", "Assets/config/monsteractionset.xml")
        ).iter("Set")
    }
    units = []
    for unit in ET.fromstring(read("Extension", SCENE + "npcs.xml")).iter("NPC"):
        name = types.get(unit.get("Code"))
        if not name:
            continue
        if name not in directions:
            print("Unknown NPC set", name)
            continue
        suffix = "_" + str(int(unit.get("Dir"))) if directions[name] else ""
        pattern = f"MonsterActionSet_*/Data/Resources/MonsterActionSet/{name}/NormalStand1{suffix}.unity3d"
        units.append((unit, choose(pattern)))
    # Batch fetch any missing blobs in a partial checkout.
    blobs = sorted({tree[path] for path in selected})
    missing = git(
        "ClientResources",
        "cat-file",
        "--batch-check=%(objectname)",
        input=("\n".join(blobs) + "\n").encode(),
        env=dict(os.environ, GIT_NO_LAZY_FETCH="1"),
    )
    ids = [
        line.split()[0] for line in missing.splitlines() if line.endswith(b" missing")
    ]
    if ids:
        git(
            "ClientResources",
            "fetch",
            "--quiet",
            "--no-tags",
            "--no-write-fetch-head",
            "origin",
            "--stdin",
            input=b"\n".join(ids) + b"\n",
        )
    for name in sorted(selected):
        p = root / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(read("ClientResources", name))
    print("SELECTED", len(selected), "blobs,", len(units), "NPCs")
    return units
