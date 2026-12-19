"""sync chỉ tải file thiếu, chặn đổi tường và giữ bản cũ khi lỗi."""
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

import content_sync
from content_sync import Store, sync

with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    repo, root = tmp / "repo", tmp / "assets"

    def git(*args):
        return subprocess.run(["git", "-C", repo, "-c", "user.name=t", "-c", "user.email=t@example.invalid", *args],
                              check=True, stdout=subprocess.PIPE, text=True).stdout.strip()

    def commit(files):
        for name, data in files.items():
            path = repo / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data if isinstance(data, bytes) else json.dumps(data).encode())
        git("add", "-A")
        git("commit", "-qm", "x")
        return git("rev-parse", "HEAD")

    subprocess.run(["git", "init", "-q", "-b", "godot", repo], check=True)
    git("config", "uploadpack.allowFilter", "true")
    git("config", "uploadpack.allowAnySHA1InWant", "true")
    first = commit({
        "monster/a/Run.zip": b"one", "map/x/grid-2.zip": b"grid", "map/x/images.zip": b"art",
        "index/units.json": {"2": "monster/a/Run.zip"},
        "index/map/2.json": {"map": 2, "grid": "map/x/grid-2.zip", "images": "map/x/images.zip"},
        "base/world.zip": b"world", "base/loading.png": b"png",
        "base/catalog.json": {"loading": {"url": "loading.png", "sha256": "", "size": 0},
                              "packs": {"world": {"url": "world.zip", "sha256": "", "size": 0}}}})

    class Local(Store):
        wanted = []

        def info(self, ref):
            return {"commit": git("rev-parse", ref), "date": "", "title": "x"}

        def download(self, oids):
            self.wanted.append(set(oids))
            super().download(oids)

    sha = lambda data: hashlib.sha256(data).hexdigest()
    oid = lambda data: hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
    # Server đã có sẵn một gói trước lần sync đầu.
    (root / "packs").mkdir(parents=True)
    (root / f"packs/{sha(b'art')}.zip").write_bytes(b"art")
    old = root / "releases/ban-cu"
    (old / "main/v2").mkdir(parents=True)
    (old / "main/v2/catalog.json").write_text('{"packs": {}}')
    (old / "regions").mkdir()
    (root / "current").symlink_to("releases/ban-cu")
    open_store = lambda: Local(root, "x/y", repo.as_uri())

    sync(open_store(), "godot", False)
    assert (root / "current").resolve().name == first[:12]
    assert oid(b"art") not in Local.wanted[-1] and oid(b"one") in Local.wanted[-1]
    assert json.loads((root / "current/regions/units.json").read_text())["2"]["sha256"] == sha(b"one")
    assert (root / "current/main/v2/world.zip").read_bytes() == b"world"

    second = commit({"monster/a/Run.zip": b"two"})
    sync(open_store(), second, False)
    assert oid(b"two") in Local.wanted[-1] and oid(b"grid") not in Local.wanted[-1]
    assert (root / f"packs/{sha(b'one')}.zip").exists(), "Client đang mở vẫn cần gói của bản trước"

    def refused(ref, text):
        try:
            sync(open_store(), ref, False)
        except SystemExit as error:
            assert text in str(error), error
        else:
            raise AssertionError("Phải dừng: " + text)
        assert (root / "current").resolve().name == second[:12]

    content_sync.sys.stdin = open("/dev/null")
    third = commit({"map/x/grid-2.zip": b"moved"})
    refused(third, "Chưa chuyển")
    refused(commit({"monster/a/Extra.zip": b"spare"}), "monster/a/Extra.zip")
    git("rm", "-q", "monster/a/Extra.zip", "monster/a/Run.zip")
    refused(commit({}), "không có trong commit")
    sync(open_store(), third, True)
    assert (root / "current").resolve().name == third[:12]
    sync(open_store(), first[:12], True)
    assert (root / "current").resolve().name == first[:12]
print("PASS content sync")
