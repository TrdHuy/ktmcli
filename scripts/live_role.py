"""Đưa nhân vật chuyển động của Sketch vào gói `intro`: live_role.py <Sketch>/UI/ThuyMac/nhan-vat-dong <thư mục ảnh của gói>."""

import json
import shutil
import sys
from pathlib import Path

FILES = {"than.png": "_body.png", "ngoc.png": "_charm.png", "nhieu.png": "_noise.png", "truong.bin": ".bin"}
# Trên khung 1080: người cao 710, gót chân cách mép dưới 234, khớp mặt sân của nền Thủy Mặc.
PLACE = {"stand": 710, "base": 234}


def build(source, out):
    for sex, name in enumerate(("nam", "nu")):
        key = f"role_intro_live_{sex}"
        for origin, suffix in FILES.items():
            shutil.copyfile(source / name / origin, out / (key + suffix))
        data = json.loads((source / name / "thong_so.json").read_text())
        table = {
            "frame": data["khung"], "body": data["than"], "charm": data["ngoc"],
            "field": data["truong"][:4], "grid": data["truong"][4:],
            "center": data["tam"], "foot": data["chan"], "height": data["cao"],
            "reveal": data["hien"], "loop": data["lap"], **PLACE,
        }
        (out / (key + ".json")).write_text(json.dumps(table, separators=(",", ":")))


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(sys.argv[2]))
