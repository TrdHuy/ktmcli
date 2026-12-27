"""Đóng client/src/infra/content/opening.zip: hình của màn mở đầu, có sẵn trong app nên hiện được trước khi tải bất cứ gì.

Nguồn là hình tự vẽ trong repo Sketch, thư mục UI/ThuyMac/asset. Cần Pillow.
"""

import argparse
import io
import json
from pathlib import Path
import zipfile

from PIL import Image

OUTPUT = Path(__file__).resolve().parents[1] / "client/src/infra/content/opening.zip"
# Tên món -> (nhóm, bề ngang tối đa, chất lượng). Bề ngang theo cỡ vẽ trên màn 2400x1080.
PIECES = {"nen_tai": ("vao-game", 1774, 82), "logo": ("vao-game", 960, 90),
          "tien_do_khung": ("chung", 1264, 88), "tien_do_ruot": ("chung", 1244, 85)}


def pack(assets, output):
    sizes = {}
    with zipfile.ZipFile(output, "w", zipfile.ZIP_STORED) as archive:
        for name, (group, width, quality) in PIECES.items():
            picture = Image.open(assets / group / "mon" / f"{name}.png")
            if picture.width > width:
                picture = picture.resize((width, round(picture.height * width / picture.width)), Image.LANCZOS)
            data = io.BytesIO()
            picture.save(data, "webp", quality=quality, method=6)
            sizes[name] = {"rong": picture.width, "cao": picture.height}
            archive.writestr(zipfile.ZipInfo(name + ".webp"), data.getvalue())
        archive.writestr(zipfile.ZipInfo("ui.json"), json.dumps({"schema": "kiemthe.ui.thuymac.v1", "mon": sizes}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets", type=Path, help="thư mục UI/ThuyMac/asset của Sketch")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    pack(args.assets, args.output)
    print(args.output, args.output.stat().st_size)
