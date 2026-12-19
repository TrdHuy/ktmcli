#!/usr/bin/env python3
"""Record which commit a component build used, in the form the parent repository checks."""
import json
import os
from pathlib import Path
import subprocess
import sys

from release import ROOT, SETTINGS, read_version


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def main(output):
    children = []
    for line in git("config", "-f", ".gitmodules", "--get-regexp", r"\.path$").splitlines():
        key, path = line.split(" ", 1)
        url = git("config", "-f", ".gitmodules", key.removesuffix("path") + "url")
        # These libraries are compiled from source here, they have no build of their own.
        children.append({"path": path, "repo": url.removeprefix("https://github.com/").removesuffix(".git"),
                         "sha": git("ls-tree", "HEAD", "--", path).split()[2], "status": "source"})
    version, code = read_version((ROOT / SETTINGS).read_text())
    output.mkdir(parents=True)
    identity = {"schema": 1, "repository": os.environ["GITHUB_REPOSITORY"],
                "source_sha": os.environ["SOURCE_SHA"], "scope": os.environ["BUILD_SCOPE"]}
    (output / "build-metadata.json").write_text(json.dumps({
        **identity, "version": version, "version_code": code,
        "dependencies": {**identity, "children": children}}, indent=2) + "\n")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
