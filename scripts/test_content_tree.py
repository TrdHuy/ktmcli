"""publish dựng đúng gói, chỉ mục và báo lỗi khi cây có gói thừa."""
import hashlib
import json
import tempfile
import zipfile
from pathlib import Path

from bundled_outfit import used
from content_tree import publish

with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    tree = root / "tree"
    files = {"character/Male/Armor/a/Run_0.zip": b"one", "character/Male/Armor/a/Run_1.zip": b"one",
             "map/x/grid-2.zip": b"grid", "map/x/images.zip": b"art", "base/world.zip": b"world", "base/loading.png": b"png"}
    for name, data in files.items():
        (tree / name).parent.mkdir(parents=True, exist_ok=True)
        (tree / name).write_bytes(data)
    (tree / "index/map").mkdir(parents=True)
    (tree / "index/layers-Run.json").write_text(json.dumps(
        {"Male/Armor/a": {"0": "character/Male/Armor/a/Run_0.zip", "1": "character/Male/Armor/a/Run_1.zip", "2": None}}))
    (tree / "index/map/2.json").write_text(json.dumps({"map": 2, "grid": "map/x/grid-2.zip", "images": "map/x/images.zip"}))
    (tree / "base/catalog.json").write_text(json.dumps({
        "loading": {"url": "loading.png", "md5": "", "sha256": "", "size": 0},
        "packs": {"world": {"url": "world.zip", "sha256": "", "size": 0}}}))

    def entry(data):
        sha = hashlib.sha256(data).hexdigest()
        return {"url": f"regions/{sha}.zip", "size": len(data), "sha256": sha}

    cdn = root / "cdn"
    publish(tree, cdn)
    assert json.loads((cdn / "regions/layers-Run.json").read_text()) == {
        "Male/Armor/a": {"0": entry(b"one"), "1": entry(b"one"), "2": None}}
    area = {"map": 2, "grid": entry(b"grid"), "images": entry(b"art")}
    assert json.loads((cdn / "regions/2.json").read_text()) == area
    assert json.loads((cdn / "regions/offline.json").read_text()) == [area]
    assert len(list(cdn.glob("regions/*.zip"))) == 3
    catalog = json.loads((cdn / "catalog.json").read_text())
    assert catalog["packs"]["world"]["sha256"] == entry(b"world")["sha256"] and catalog["packs"]["world"]["size"] == 5
    assert catalog["loading"]["md5"] == hashlib.md5(b"png").hexdigest()
    # Gói ASTC đi cùng đường với gói PNG: chỉ mục riêng, công tắc giữ nguyên (KiemTheMobile#361).
    (tree / "astc4x4").mkdir()
    (tree / "astc4x4/Run_0.zip").write_bytes(b"packed")
    (tree / "index/layers.json").write_text(json.dumps({"textures": {"astc4x4": 1}}))
    (tree / "index/layers-Run.astc4x4.json").write_text(json.dumps({"Male/Armor/a": {"0": "astc4x4/Run_0.zip"}}))
    publish(tree, root / "packed")
    assert json.loads((root / "packed/regions/layers.json").read_text()) == {"textures": {"astc4x4": 1}}
    assert json.loads((root / "packed/regions/layers-Run.astc4x4.json").read_text()) == {
        "Male/Armor/a": {"0": entry(b"packed")}}
    (tree / "character/extra.zip").write_bytes(b"spare")
    try:
        publish(tree, root / "other")
    except SystemExit as error:
        assert "character/extra.zip" in str(error)
    else:
        raise AssertionError("Không phát hiện gói thừa")
    (tree / "character/extra.zip").unlink()

    # actors.zip ghi lại các gói lớp đã dùng. Đổi một gói lớp mà không ghép lại thì publish từ chối.
    rows = {}
    for name in used():
        (tree / name).parent.mkdir(parents=True, exist_ok=True)
        (tree / name).write_bytes(name.encode())
        folder, clip = name.removeprefix("character/").removesuffix(".zip").rsplit("/", 1)
        action, direction = clip.rsplit("_", 1)
        rows.setdefault(action, {}).setdefault(folder, {})[direction] = name
    for action, table in rows.items():
        (tree / f"index/layers-{action}.json").write_text(json.dumps(table))
    with zipfile.ZipFile(tree / "base/actors.zip", "w") as pack:
        pack.writestr("sources.json", json.dumps({n: hashlib.sha256(n.encode()).hexdigest() for n in used()}))
    publish(tree, root / "matching")
    (tree / "character/Male/Armor/armor00/FreeRun_3.zip").write_bytes(b"new suit")
    try:
        publish(tree, root / "stale")
    except SystemExit as error:
        assert "character/Male/Armor/armor00/FreeRun_3.zip" in str(error)
    else:
        raise AssertionError("Không phát hiện actors.zip cũ hơn armor00")
print("PASS content tree")
