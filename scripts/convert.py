"""Unity bundle conversion for the field, character layers and NPC frames."""

import json
import xml.etree.ElementTree as ET

import UnityPy
from inputs import ACTIONS, SCENE, SORT, prepare, read
from PIL import Image


def convert(root, out):
    from travel import travel_data
    from catalogs import catalogs
    from visuals import visuals
    from journal import journal
    (out / "journal.json").write_text(json.dumps(journal(), ensure_ascii=False, separators=(",", ":")))
    (out / "visuals.json").write_text(json.dumps(visuals(), ensure_ascii=False, separators=(",", ":")))
    (out / "tables.json").write_text(json.dumps(catalogs(), ensure_ascii=False, separators=(",", ":")))
    (out / "travel.json").write_text(json.dumps(travel_data(), separators=(",", ":")))
    units = prepare(root)
    rules = ET.fromstring(read("Client", SORT)).find("Male")
    for n in range(1, 33):
        path = root / f"Map/shiguzhen/Data/Resources/Map/shiguzhen/Image/{n}.unity3d"
        tex = next(
            o.read()
            for o in UnityPy.load(str(path)).objects
            if o.type.name == "Texture2D"
        )
        tex.image.convert("RGB").save(out / f"t{n}.webp", quality=89, method=3)
    index = {
        "HEAD": 0,
        "HAIR": 1,
        "BODY": 5,
        "LEFTHAND": 6,
        "RIGHTHAND": 7,
        "WEPLEFT": 8,
        "WEPRIGHT": 9,
    }

    def get(p):
        matches = sorted(root.glob(p))
        if not matches:
            raise FileNotFoundError(p)
        return matches[0]

    def sprites(p):
        env = UnityPy.load(str(p))
        for ob in env.objects:
            if ob.type.name != "Sprite":
                continue
            spr = ob.read()
            r = spr.m_Rect
            pos = [
                round(-spr.m_Pivot.x * r.width) - 160,
                140 - round((1 - spr.m_Pivot.y) * r.height),
            ]
            yield spr.m_Name, spr.image.convert("RGBA"), pos

    def sheet(key, stack):
        atlas = Image.new("RGBA", (2048, 4096))
        u = v = 2
        line = 0
        meta = []
        for frame in stack:
            row = []
            for im, pos in frame:
                box = im.getchannel("A").getbbox()
                if not box:
                    continue
                im = im.crop(box)
                if u + im.width + 2 > atlas.width:
                    u = 2
                    v += line + 4
                    line = 0
                assert v + im.height + 2 < atlas.height
                atlas.paste(im, (u, v))
                row.append([u, v, *im.size, pos[0] + box[0], pos[1] + box[1]])
                u += im.width + 4
                line = max(line, im.height)
            assert row, key
            meta.append(row)
        atlas.crop((0, 0, 2048, v + line + 2)).save(out / (key + ".png"))
        return meta

    for variant in [0, 1]:
        info = {}
        for action, weapon, ms in ACTIONS if variant == 0 else ACTIONS[:4]:
            rule = rules.find(f"Action[@Name='{action}']")
            frames = {}
            stacks = []
            for d in range(8):
                for part in (
                    f"Armor/armor0{variant}",
                    f"Helm/helm0{variant}",
                    "Weapon/" + weapon,
                ):
                    p = get(
                        "CharacterActionSet_*/Data/Resources/CharacterActionSet/Male/"
                        + part
                        + f"/{action}_{d}.unity3d"
                    )
                    for nm, im, offset in sprites(p):
                        layer, num = nm.split("_")
                        frames.setdefault(int(num), {})[index[layer]] = (im, offset)
            assert len(frames) % 8 == 0
            for i in range(len(frames)):
                order = rule.find(f"Layers/Layer[@ID='{i}']")
                if order is None:
                    order = rule.find(f"Dirs/Dir[@ID='{i // (len(frames) // 8)}']")
                if order is None:
                    order = rules.find(
                        f"Action[@Name='DEFAULT']/Dirs/Dir[@ID='{i // (len(frames) // 8)}']"
                    )
                ids = list(map(int, order.get("Values").split(",")))
                assert not set(frames[i]) - set(ids)
                stacks.append([frames[i][k] for k in ids if k in frames[i]])
            print(action, len(stacks), flush=True)
            info[action] = {
                "period": ms,
                "count": len(stacks) // 8,
                "poses": sheet(("alt-" if variant else "") + action, stacks),
            }
        (out / ("outfit.json" if variant else "actors.json")).write_text(
            json.dumps(info, separators=(",", ":"))
        )
    folks = []
    packed = {}
    seq = []
    for unit, key in units:
        if key not in packed:
            items = sorted(sprites(root / key), key=lambda o: o[0])
            if not items:
                continue
            packed[key] = [len(seq), len(items)]
            seq.extend([[(im, xy)] for nm, im, xy in items])
        folks.append(
            [unit.get("Name"), int(unit.get("X")), int(unit.get("Y")), *packed[key]]
        )
    print("npc", len(folks), len(seq), flush=True)
    (out / "town.json").write_text(
        json.dumps(
            {"folks": folks, "poses": sheet("town", seq)},
            ensure_ascii=False,
            separators=(",", ":"),
        )
    )
    mask = read("Extension", SCENE + "Obs.txt")
    assert len(mask) == 1024 * 1024 and mask[390 * 1024 + 170]
    (out / "land.bin").write_bytes(mask)
    zones = read("Extension", SCENE + "Blur.txt")
    assert len(zones) == len(mask)
    (out / "zones.bin").write_bytes(zones)
    for bundle in ("MainGame/MainUI", "RoleAvarta"):
        for nm, im, pos in sprites(root / f"UI_0/Data/Resources/UI/{bundle}.unity3d"):
            if nm in [
                "Joytick",
                "Joytick_Click",
                "Btn_TayDanh",
                "Male_1",
                "Avarta_Class",
                "Background_name",
                "Bottom_Icon_KyNang",
                "Btn_Support_KhinhCong",
                "Background_Level",
                "Background_HP",
                "Background_MP",
                "Bottom_Icon_NhanVat",
                "Skill Border Big",
            ]:
                im.save(out / (nm + ".png"))
