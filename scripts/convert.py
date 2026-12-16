"""Unity bundle conversion for the field, character layers and NPC frames."""

import json
import xml.etree.ElementTree as ET

import UnityPy
from inputs import ACTIONS, SCENE, prepare, read
from PIL import Image


def faction_icon():
    # Prefer the prefab name if a later pack restores it.
    data = read("ClientResources", "UI_0/Data/Resources/UI/MainGame/FactionBattle_Ranking.unity3d")
    icons = {}
    for obj in UnityPy.load(data).objects:
        if obj.type.name == "Sprite":
            sprite = obj.read()
            icons[sprite.m_Name] = sprite
    for key in ("BXH-CLASS", "Icon_BxhMonphai"):
        if key in icons:
            return icons[key].image.convert("RGBA")
    raise ValueError("Missing faction ranking icon")


def convert(root, out):
    for key, asset in [("btn_auto", "btn_auto"), ("bottom_base", "btn_welfare_bg"), ("bottom_toggle", "image")]:
        (out / (key + ".png")).write_bytes(read("Client", "Assets/Resources/NewSkin/" + asset + ".png"))
    from top_art import build as build_top
    from milestone_art import build as build_milestones
    from daily_art import build as build_daily
    from welfare_art import build as build_welfare
    from decoration_art import build as build_decoration
    from monthly_art import build as build_monthly
    from recharge_art import build as build_recharge
    from bag_art import build as build_bag
    from recharge_art import sprites
    for bundle, names in [
        ("TokenShop", {"icon_tiencu"} | {f"icon_goi_{i}" for i in range(1, 7)}),
        ("Bag", {"Icon_Bac", "Icon_BacKhoa", "Icon_Gold", "Icon_GoldKhoa"}),
    ]:
        for key, image in sprites(bundle, names).items():
            image.save(out / f"token_{key}.png", optimize=True)
    faction_icon().save(out / "event_Icon_BxhMonphai.png", optimize=True)
    for bundle, key in [("MiniEventBroadboard", "BXHTongKim"),
                        ("Guild_Activity_ColonyDispute_Achievement", "icon_chiencong")]:
        sprites(bundle, {key})[key].save(out / f"event_{key}.png", optimize=True)
    sprites("AutoFight", {"Icon_Muiten"})["Icon_Muiten"].save(out / "auto_arrow.png", optimize=True)
    from lucky_art import build as build_lucky
    build_lucky(out)
    from shell_art import build as build_shells
    build_shells(out)
    from skill_tree_art import build as build_tree
    build_tree(out)
    from crystal_art import build as build_crystals
    build_crystals(out)
    from enhance_art import build as build_enhance
    build_enhance(out)
    from refine_art import build as build_refine
    build_refine(out)
    from skill_bar_art import build_skill_bar
    build_skill_bar(out)
    from family_art import build as build_family
    build_family(out)
    from settings_art import build as build_settings
    build_settings(out)
    from advertise_art import build as build_advertise
    build_advertise(out)
    from disconnect_art import build as build_disconnect
    build_disconnect(out)
    from prayer_art import build as build_prayer
    build_prayer(out)
    import round_art
    round_art.build(out)
    sprites("Notification", {"Input_ThongBao"})["Input_ThongBao"].save(out / "Input_ThongBao.png", optimize=True)
    build_top(out)
    build_recharge(out)
    from query_art import build as build_query
    build_monthly(out)
    build_decoration(out)
    build_welfare(out)
    build_daily(out)
    build_milestones(out)
    from resource_bonus_art import build as build_resource_bonus
    build_resource_bonus(out)
    from submission_art import build as build_submission
    build_submission(out)
    from mini_frame_art import build as build_mini_frame
    build_mini_frame(out)
    from event_art import build as build_event_board
    build_event_board(out)
    from tooltip_art import build as build_tooltip
    build_tooltip(out)
    from login_art import build as build_login
    build_login(out)
    from hand_art import build as build_hand
    build_hand(out)
    build_query(out)
    build_bag(out)
    from bag_window_art import build as build_bag_window
    build_bag_window(out)
    export_loading(out)
    export_startup(out)
    from travel import travel_data
    from catalogs import catalogs
    from visuals import visuals, export_voice
    from journal import journal
    from goods import build as build_items
    build_items(out)
    from status_effects import build as build_effects
    build_effects(out)
    from spells import catalog
    (out / "spells.json").write_text(json.dumps(catalog(), ensure_ascii=False, separators=(",", ":")))
    from modifiers import symbols, formats
    from modifiers import gameplay_codes
    (out / "codes.json").write_text(json.dumps(gameplay_codes(), separators=(",", ":")))
    (out / "symbols.json").write_text(json.dumps({**symbols(), **formats()}, ensure_ascii=False, separators=(",", ":")))
    (out / "journal.json").write_text(json.dumps(journal(), ensure_ascii=False, separators=(",", ":")))
    appearance = visuals()
    appearance["round_guide"] = round_art.guide()
    from body_sets import pieces
    appearance["parts"] = {key.removesuffix("ByCode"): {str(code):row["ID"] for code,row in table.items()}
                           for key,table in pieces().items() if key.endswith("ByCode")}
    export_voice(out,appearance["cues"])
    (out / "voice-click.wav").write_bytes(read("Client", "Assets/Audio/UiClick.wav"))
    (out / "visuals.json").write_text(json.dumps(appearance, ensure_ascii=False, separators=(",", ":")))
    from map_packs import plan, blob
    from region_data import decode
    from catalogs import settings, reputation

    tables = catalogs()
    tables["reputation"] = reputation()
    grids = {key: oid for key, _, oid in plan()}
    bundles = {oid: blob("ClientResources", oid) for oid in set(grids.values())}
    rules = {oid: settings(ET.fromstring(files["mapsetting.xml"])) for oid, files in decode(bundles)}
    tables["rules"] = {key: rules[oid] for key, oid in grids.items()}
    (out / "tables.json").write_text(json.dumps(tables, ensure_ascii=False, separators=(",", ":")))
    (out / "travel.json").write_text(json.dumps(travel_data(), separators=(",", ":")))
    units = prepare(root)
    from body_sets import pieces, layers, position
    rules_by_sex = layers()
    parts = pieces()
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

    def sheet(key, stack, layers=None):
        atlas = Image.new("RGBA", (2048, 4096))
        u = v = 2
        line = 0
        meta = []
        for frame in stack:
            row = []
            if layers is not None:
                layers.append([])
            for im, pos, *layer in frame:
                box = im.getchannel("A").getbbox()
                if not box:
                    continue
                if layers is not None:
                    layers[-1].append(layer[0])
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
        for sex, prefix in [("Male",""),("Female","Female-")]:
            rules = rules_by_sex[sex]
            for action, weapon, ms in ACTIONS if variant == 0 else ACTIONS[:4]:
                frames = {}
                stacks = []
                for d in range(8):
                    for part in (
                        parts[sex+"Armor"][f"armor0{variant}"],
                        parts[sex+"Head"][f"helm0{variant}"],
                        parts[sex+"Weapon"][weapon],
                    ):
                        p = get(f"CharacterActionSet_*/Data/{part['BundleDir']}/{action}_{d}.unity3d")
                        for nm, im, offset in sprites(p):
                            layer, num = nm.split("_")
                            frames.setdefault(int(num), {})[index[layer]] = (im, offset)
                assert len(frames) % 8 == 0
                for i in range(len(frames)):
                    direction = i // (len(frames)//8)
                    indices = {part:position(rules,action,i,direction,part) for part in frames[i]}
                    assert min(indices.values()) >= 0
                    stacks.append([(*frames[i][k],indices[k]) for k in sorted(indices,key=indices.get)])
                print(action, len(stacks), flush=True)
                key = prefix + action
                ordering = []
                info[key] = {
                    "period": ms,
                    "count": len(stacks) // 8,
                    "poses": sheet(("alt-" if variant else "") + key, stacks, ordering),
                    "layers": ordering,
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
    portraits = {node.get("Sprite") for node in ET.fromstring(
        read("Client","Assets/config/roleavarta.xml")).findall("Avarta")}
    portraits.update(name for key in ("offices", "mantles") for row in tables[key] for name in row["SpriteNames"])
    portraits.update(("PK_HoaBinh","PK_ToDoi","Pk_Bang","Pk_TatCa","Pk_ThienAc","Pk_Custom","Background_bg_thongtin","Icon_Infor","Line_Infor"))
    portraits.update(("PK 1", "PK 2", "PK 3", "PK 4", "Icon_Doitruong", "Icon_Doivien", "Background_TheLuc", "Scene_HPThumb", "Scene_MPThumb"))
    portraits.update(appearance["elements"][name][field] for field in ("BigImage","SmallImage","NormalImage") for name in ("Metal", "Wood", "Water", "Fire", "Earth"))
    portraits.update(["Brn_ngua2","Btn_GM","cham","Btn_gan","Bottom_Icon_HaoHuu","Bottom_Icon_NhiemVu","Bottom_Icon_KyNangSong","Bottom_Icon_BangHoi","Bottom_Icon_CaiDat","Bottom_Icon_GiaToc","Bottom_Icon_HopThu","Bottom_Icon_TimNguoiChoi_2"])
    portraits.update(("Enemy Icon", "GrowPoint Icon", "Leader Icon", "Monster Icon", "NPC Minimap", "Other Icon", "Teammate Icon", "Teleport Icon"))
    portraits.update(f"{a}-{i}" for a in (1001,1022,1002,1023,1003,1024) for i in range(1,21))
    portraits.update(f"{key}-{n}" for key in (3479,3481,3480,3482,3496,3498,3492,3494,3499,3500) for n in range(1,2 if key in (3479,3481) else 11))
    shadow = root / "Effect_0/Data/Resources/Effect/DefaultShadow.unity3d"
    shadow_names = {"VONG (2)": "selection", "bong_nguoi": "role_foot_shadow", "bong_ngua": "role_ride_shadow"}
    for name, image, _ in sprites(shadow):
        if name in shadow_names:
            image.save(out / (shadow_names.pop(name) + ".png"))
        if not shadow_names:
            break
    if shadow_names:
        raise ValueError(f"Missing shadow sprites: {sorted(shadow_names)}")
    for nm, im, _ in sprites(root / "UI_0/Data/Resources/UI/MainGame/GMCommand.unity3d"):
        if nm in {"Input", "Btn_close", "chep-do", "Btn_xacnhan", "Background"}:
            im.save(out / ("editor_" + nm + ".png"))
    for nm, im, _ in sprites(root / "UI_0/Data/Resources/UI/MainGame/TeamFrame.unity3d"):
        if nm in {"Avatar","Background_Avatar","Btn_dongy","Btn_tuchoi",
                  "Btn_ThanhVien","Btn_ThanhVien_Active","Btn_xinvaodoi","Btn_xinvaodoi_active","Icon_Doitruong","Icon_Plus",
                  "Btn_TaoNhom","Btn_NhuongDoi","Btn_RoiNhom","Btn_TrucXuat","Btn_Close",
                  "Input_Class","Input_Class_Active","Input_Name_Level","Background"}:
            im.save(out / ("team_" + nm + ".png"))
    for nm, im, _ in sprites(root / "UI_0/Data/Resources/UI/MainGame/FriendBox.unity3d"):
        if nm in {"Btn_Haohuu","Btn_Haohuu_Active","Btn_Chan","Btn_Chan_Active","btn_kethu","btn_kethu_active","Btn_Prev","Btn_Prev_Disable","Btn_Next","Btn_Next_Disable"}:
            im.save(out / (nm + ".png"))
    for bundle in ("MainGame/MainUI", "RoleAvarta", "Elemental", "AnimatedTitle/Office", "AnimatedTitle/Mantle", "MainGame/LocalMapQuestIcon", "MainGame/StarIcon"):
        for nm, im, pos in sprites(root / f"UI_0/Data/Resources/UI/{bundle}.unity3d"):
            if nm in portraits or nm in [
                "Joytick",
                "Joytick_Click",
                "Btn_TayDanh",
                "Male_1",
                "Avarta_Class",
                "Avarta_ClassKhac",
                "Background_name",
                "Bottom_Icon_KyNang",
                "btn_dung", "btn_dung_active", "Loading_NhatDo", "Loading_NhatDo_Load",
                "Btn_Support_KhinhCong",
                "Btn_Support_Thien",
                "Icon_chat",
                "Background_Chat",
                "Background_Level",
                "Background_Physical", "ExpBar", "ExpBar_Thumb",
                "Background_HP",
                "Background_MP",
                "Bottom_Icon_NhanVat",
                "Bottom_Icon_TuiDo",
                "Skill Border Big",
            ]:
                im.save(out / (nm + ".png"))


def export_loading(out):
    bundle = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/LoadingMap.unity3d"))
    keys = {
        "Background": "map_back",
        "Background_processor": "map_track",
        "Background_processor_loading": "map_fill",
        "Background_processor_loading_2": "map_handle",
    }
    for obj in bundle.objects:
        if obj.type.name == "Sprite":
            sprite = obj.read()
            if sprite.m_Name in keys:
                sprite.image.save(out / (keys.pop(sprite.m_Name) + ".png"))
    if keys:
        raise ValueError("Missing loading artwork")


def export_startup(out):
    for name, key in (("LoadingGame", "config_back"), ("LoadingResources", "download_back")):
        data = read("ClientResources", f"UI_0/Data/Resources/UI/{name}.unity3d")
        for obj in UnityPy.load(data).objects:
            if obj.type.name == "Sprite":
                sprite = obj.read()
                if sprite.m_Name == "Background":
                    sprite.image.save(out / (key + ".png"))
                    break
        else:
            raise ValueError("Missing startup background")
