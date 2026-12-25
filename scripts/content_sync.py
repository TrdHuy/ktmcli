"""Đưa server asset sang đúng một commit của repo gói nội dung.

  version  cho biết server đang dùng commit nào
  sync     chuyển sang commit, nhánh hoặc bản có sẵn; mặc định là nhánh godot

Thư mục asset gồm packs/ (gói, dùng chung), releases/<commit>/ (chỉ mục và gói chính) và liên kết
current. Git chỉ tải danh sách file của commit, rồi tải những file server chưa có. Các bước tải và
kiểm tra làm xong mới đổi current, nên lỗi giữa chừng không ảnh hưởng bản đang chạy.
"""
import argparse
import fcntl
import hashlib
import json
import shutil
import subprocess
import sys
from collections import Counter
from datetime import datetime
from pathlib import Path

from content_tree import check_outfit, indexes, write_catalog, write_indexes

BRANCH = "godot"


class Store:
    def __init__(self, root, repo, url=None):
        self.root, self.repo = root, repo
        self.url = url or f"https://github.com/{repo}.git"
        self.packs, self.releases, self.git_dir = root / "packs", root / "releases", root / "repo.git"
        self.cache = root / "blobs.json"
        self.blobs = json.loads(self.cache.read_bytes()) if self.cache.exists() else {}

    def git(self, *args, data=None):
        run = subprocess.run(["git", "--git-dir", self.git_dir, *args], input=data, capture_output=True)
        if run.returncode:
            sys.stderr.write(run.stderr.decode(errors="replace"))
            run.check_returncode()
        return run.stdout

    def api(self, path):
        return json.loads(subprocess.run(["gh", "api", f"repos/{self.repo}/{path}"], check=True,
                                         stdout=subprocess.PIPE).stdout)

    def info(self, ref):
        """Đổi tên nhánh hoặc mã rút gọn thành commit đầy đủ."""
        row = self.api(f"commits/{ref}")
        return {"commit": row["sha"], "date": row["commit"]["committer"]["date"],
                "title": row["commit"]["message"].splitlines()[0]}

    def active(self):
        current = self.root / "current"
        file = current / "release.json"
        return current.resolve().name, json.loads(file.read_bytes()) if file.exists() else {}

    def remember(self):
        """Ghi nhận các gói đã có sẵn trên server, để không tải lại."""
        known = {row[0] for row in self.blobs.values()}
        fresh = [p for p in self.packs.glob("*.zip") if p.stem not in known]
        if len(fresh) > 1000:
            print(f"Ghi nhận {len(fresh)} gói đã có trên server, chỉ làm một lần...", flush=True)
        for path in fresh:
            self.add(path.read_bytes(), path.stem)
        self.save()

    def add(self, data, expected=None):
        sha = hashlib.sha256(data).hexdigest()
        if expected and sha != expected:
            raise SystemExit(f"Gói trên server bị hỏng: {expected}.zip")
        oid = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
        self.blobs[oid] = [sha, len(data)]
        return sha

    def save(self):
        part = self.cache.with_suffix(".part")
        part.write_text(json.dumps(self.blobs))
        part.replace(self.cache)

    def tree(self, commit):
        if not self.git_dir.exists():
            subprocess.run(["git", "init", "-q", "--bare", self.git_dir], check=True)
            self.git("remote", "add", "origin", self.url)
            self.git("config", "remote.origin.promisor", "true")
            self.git("config", "remote.origin.partialclonefilter", "blob:none")
        self.git("fetch", "-q", "--no-tags", "--depth=1", "--filter=blob:none", "origin", commit)
        rows = {}
        for line in self.git("ls-tree", "-r", "-z", commit).decode().split("\0"):
            if line:
                meta, name = line.split("\t", 1)
                rows[name] = meta.split()[2]
        return rows

    def download(self, oids):
        oids = sorted(set(oids))
        have = self.git("cat-file", "--batch-all-objects", "--batch-check=%(objectname)").decode().split()
        need = [oid for oid in oids if oid not in set(have)]
        if need:
            self.git("-c", "fetch.negotiationAlgorithm=noop", "fetch", "-q", "--no-tags", "--no-write-fetch-head",
                     "--filter=blob:none", "--stdin", "origin", data="\n".join(need).encode() + b"\n")

    def read(self, oid):
        return self.git("cat-file", "blob", oid)

    def has(self, oid):
        row = self.blobs.get(oid)
        path = self.packs / f"{row[0]}.zip" if row else None
        return bool(path) and path.is_file() and path.stat().st_size == row[1]

    def prepare(self, info):
        commit = info["commit"]
        final = self.releases / commit[:12]
        if final.is_dir():
            return final
        tree = self.tree(commit)
        packs = {n: oid for n, oid in tree.items() if n.endswith(".zip") and not n.startswith("base/")}
        plain = {n: oid for n, oid in tree.items() if n.startswith(("base/", "index/"))}
        if not any(n.startswith("index/") for n in plain) or "base/catalog.json" not in plain:
            raise SystemExit("Commit này không có index/ và base/ như nhánh godot.")
        self.remember()
        missing = {oid: n for n, oid in packs.items() if not self.has(oid)}
        print(f"Commit có {len(packs)} gói, server thiếu {len(missing)} gói.", flush=True)
        self.download([*missing, *plain.values()])
        for oid in missing:
            data = self.read(oid)
            sha = self.add(data)
            part = self.packs / f"{sha}.part"
            part.write_bytes(data)
            part.replace(self.packs / f"{sha}.zip")
        self.save()

        part = self.releases / f".{final.name}.part"
        shutil.rmtree(part, ignore_errors=True)
        (part / "regions").mkdir(parents=True)
        (part / "main/v2").mkdir(parents=True)
        base = part / "base"
        base.mkdir()
        for name, oid in plain.items():
            if name.startswith("base/"):
                (base / Path(name).name).write_bytes(self.read(oid))
        files = {n: self.read(oid) for n, oid in plain.items() if n.startswith("index/")}

        def entry(name):
            if name not in packs:
                raise SystemExit(f"Chỉ mục trỏ tới gói không có trong commit: {name}")
            return self.blobs[packs[name]]

        if (base / "actors.zip").exists():
            check_outfit(base / "actors.zip", lambda name: entry(name)[0])
        write_indexes(indexes(files, packs, entry), part / "regions")
        write_catalog(base, part / "main/v2")
        shutil.rmtree(base)
        (part / "main/mode").write_text("v2\n")
        (part / "release.json").write_text(json.dumps(
            {**info, "synced": datetime.now().astimezone().isoformat(timespec="seconds")}, ensure_ascii=False))
        part.rename(final)
        return final

    def changes(self, target):
        """In phần khác với bản đang chạy, trả về các map bị đổi tường hoặc cổng."""
        old, new = self.root / "current", target
        def items(value, found):
            if isinstance(value, dict):
                if "sha256" in value:
                    found.add(value["sha256"])
                for v in value.values():
                    items(v, found)
            elif isinstance(value, list):
                for v in value:
                    items(v, found)
            return found
        read = lambda folder: {p.stem: json.loads(p.read_bytes()) for p in (folder / "regions").glob("*.json")}
        before, after = read(old), read(new)
        kinds = Counter()
        for key in before.keys() | after.keys():
            if key == "offline":
                continue
            now, past = items(after.get(key), set()), items(before.get(key), set())
            count = max(len(now - past), len(past - now))
            if count:
                kind = "map" if key.isdigit() else key.split("-")[0]
                kinds[{"layers": "nhân vật", "units": "quái", "spells": "kỹ năng"}.get(kind, kind)] += count
        rows = lambda folder: json.loads((folder / "main/v2/catalog.json").read_bytes())["packs"]
        main = [k for k, v in rows(new).items() if rows(old).get(k, {}).get("sha256") != v["sha256"]]
        for kind, count in sorted(kinds.items()):
            print(f"  {kind}: {count} gói thêm, đổi hoặc bỏ")
        if main:
            print("  gói chính:", ", ".join(main))
        if not kinds and not main:
            print("  không có gói nào khác")
        return sorted((int(k) for k in before.keys() & after.keys() if k.isdigit()
                       and before[k]["grid"]["sha256"] != after[k]["grid"]["sha256"]))

    def switch(self, target):
        part = self.root / ".current"
        part.unlink(missing_ok=True)
        part.symlink_to(Path("releases") / target.name)
        part.replace(self.root / "current")


def version(store):
    name, info = store.active()
    if not info:
        print(f"Server asset đang dùng bản \"{name}\", không gắn với commit nào trên GitHub.")
    else:
        print("Commit:  ", info["commit"][:12], "-", info["title"])
        print("Ngày:    ", info["date"])
        print("Đã sync: ", info["synced"])
        print("Link:    ", f"https://github.com/{store.repo}/tree/{info['commit']}")
    latest = store.info(BRANCH)
    if latest["commit"] == info.get("commit"):
        print(f"Đây là commit mới nhất của nhánh {BRANCH}.")
    else:
        print(f"Mới nhất trên nhánh {BRANCH}: {latest['commit'][:12]} - {latest['title']}")


def sync(store, ref, yes):
    with (store.root / "sync.lock").open("w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit("Đang có lệnh sync khác chạy.")
        target = store.releases / ref
        if "/" in ref or ref.startswith(".") or not target.is_dir():
            target = store.prepare(store.info(ref))
        if target.resolve() == (store.root / "current").resolve():
            print("Server đã ở đúng bản này:", target.name)
            return
        previous = store.active()[0]
        print(f"So với bản đang chạy ({previous}):")
        maps = store.changes(target)
        if maps:
            print("CHÚ Ý: đổi dữ liệu tường hoặc cổng của map", ", ".join(map(str, maps)))
            print("GameServer phải dùng cùng dữ liệu map, nếu không nhân vật có thể bị chặn hoặc kéo lùi.")
            if not yes:
                if not sys.stdin.isatty() or input("Vẫn chuyển? [y/N] ").strip().lower() != "y":
                    raise SystemExit("Chưa chuyển, server vẫn dùng bản cũ. Muốn chuyển thì thêm --yes.")
        store.switch(target)
        print(f"Đã chuyển sang {target.name}. Mở lại app để tải. Quay lại: sync {previous}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--root", type=Path, required=True, help="thư mục asset trên server")
    parser.add_argument("--repo", default="TrdHuy/KiemTheMobile.Client.Resources_001")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("version")
    command = commands.add_parser("sync")
    command.add_argument("ref", nargs="?", default=BRANCH)
    command.add_argument("--yes", action="store_true", help="chuyển cả khi có thay đổi tường hoặc cổng")
    args = parser.parse_args()
    try:
        if args.command == "version":
            version(Store(args.root, args.repo))
        else:
            sync(Store(args.root, args.repo), args.ref, args.yes)
    except subprocess.CalledProcessError as error:
        raise SystemExit(f"Lệnh lỗi, server vẫn dùng bản cũ: {' '.join(map(str, error.cmd[:6]))}")
