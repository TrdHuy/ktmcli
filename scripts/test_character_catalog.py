"""Verify character manifests and audio against the pinned source and published packs."""
import json
import sys
from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZipFile

import test_layer_packs
from inputs import read
from layer_packs import routes, sources
from visuals import sounds


def check(regions, world):
    data = json.loads((regions / "layers.json").read_bytes())
    data.pop("textures", None)  # công tắc loại hình nén, không có trong bảng của Unity (#361)
    assert data == json.loads(json.dumps(routes()))
    actions = {pose for weapon in data["actions"].values()
               for mode in weapon.values() for pose in mode.values() if pose}
    available = {action for action, *_ in sources()}
    # The placeholder Null weapon and the mounted combat idle have no bundles.
    assert actions - available == {
        "NormalRun", "NormalWalk", "FreeStand2", "FreeStand3", "RideFightStand"}
    assert available == {path.stem[7:].split(".")[0] for path in regions.glob("layers-*.json")}
    xml = ElementTree.fromstring(read("Client", "Assets/config/characteractionset.xml"))
    with ZipFile(world) as archive:
        appearance = json.loads(archive.read("visuals.json"))
        parts = appearance["parts"]
        assert len(parts) == 9
        for key, table in parts.items():
            path = key.replace("Male", "Male/").replace("Female", "Female/")
            assert table == {str(int(row.attrib["Code"])): row.attrib["ID"]
                             for row in xml.findall(path + "/Set")}
        # The final node wins for duplicate numeric codes in the source XML.
        assert parts["MaleHead"]["1"] == "helm11"
        expected = sounds()
        for key in ("male", "female", "voice"):
            assert appearance["cues"][key] == expected[key]
        clips = {row["SoundName"] for sex in ("male", "female")
                 for row in expected[sex].values() if row["SoundName"]}
        missing = {name for name in clips if f"voice-{name}.wav" not in archive.namelist()}
        assert missing == {"sb004"}
    print("PASS", len(actions), "action names,", sum(map(len, parts.values())),
          "equipment codes,", len(clips) - len(missing), "character clips")
    test_layer_packs.DEST = regions
    test_layer_packs.check([])


if __name__ == "__main__":
    check(Path(sys.argv[1]), Path(sys.argv[2]))
