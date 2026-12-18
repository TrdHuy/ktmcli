"""Write the GM help list of the pinned Unity client to the ignored out/ folder."""
import json
import re
from pathlib import Path

from inputs import read

SOURCE = "Assets/Scripts/FSPlay/KiemVu/UI/Main/GMCommand/UIGMCommand.cs"
ROW = re.compile(r'new KeyValuePair<string, string>\("((?:[^"\\]|\\.)*)",\s*"((?:[^"\\]|\\.)*)"\)')


def rows(text):
    lines = [line for line in text.splitlines() if not line.strip().startswith("//")]
    return [list(match.groups()) for match in ROW.finditer("\n".join(lines))]


if __name__ == "__main__":
    found = rows(read("Client", SOURCE).decode("utf-8-sig"))
    if not found:
        raise SystemExit("No command rows in the pinned source")
    target = Path("out/gm-commands.json")
    target.parent.mkdir(exist_ok=True)
    target.write_text(json.dumps(found, ensure_ascii=False), encoding="utf-8")
    print("WROTE", target, len(found))
