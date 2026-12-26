"""Prepare pinned inputs for a trusted manual run, without persisting credentials."""
import base64
import json
import os
from pathlib import Path
import subprocess

from inputs import REPOS, STICK_SOURCES

SUFFIXES = {"Client": ".Client", "ClientResources": ".Client.Resources_001", "Extension": ".GameServer.Extension"}


def select(repos, owner, suffix):
    matches = [r["full_name"] for r in repos
               if r["owner"]["login"].casefold() == owner.casefold() and r["name"].endswith(suffix)]
    if len(matches) != 1:
        raise SystemExit(f"Expected one readable input ending in {suffix}, found {len(matches)}")
    return matches[0]


def main():
    token = os.environ.pop("GH_TOKEN", "")
    if not token:
        raise SystemExit("KIEMTHE_PROJECT_TOKEN is required for the pinned checkouts.")
    owner = os.environ["GITHUB_REPOSITORY_OWNER"]
    repos = json.loads(subprocess.check_output(
        ["gh", "api", "--paginate", "--slurp", "user/repos?per_page=100"],
        env=dict(os.environ, GH_TOKEN=token)))
    available = [repo for page in repos for repo in page]
    auth = base64.b64encode(("x-access-token:" + token).encode()).decode()
    print("::add-mask::" + auth, flush=True)
    env = dict(os.environ, GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="http.https://github.com/.extraheader",
               GIT_CONFIG_VALUE_0="AUTHORIZATION: basic " + auth, GIT_TERMINAL_PROMPT="0")
    for alias, revision in REPOS.items():
        repo = select(available, owner, SUFFIXES[alias])
        folder = Path(os.environ["INPUT_ROOT"]) / alias
        folder.mkdir(parents=True)
        def git(*args):
            subprocess.run(["git", *args], cwd=folder, env=env, check=True)
        git("init", "--quiet")
        git("remote", "add", "origin", "https://github.com/" + repo + ".git")
        git("config", "remote.origin.promisor", "true")
        git("config", "remote.origin.partialclonefilter", "blob:none")
        git("fetch", "--quiet", "--no-tags", "--depth=1", "--filter=blob:none", "origin", revision)
        git("cat-file", "-e", revision + "^{commit}")
        # Populate the reference suite before dropping authentication. Never check
        # out the trees (case collisions are possible on a macOS volume).
        if alias == "Client":
            folders = ["Assets/Scripts", "Assets/Plugins/SharpZLib", "Assets/Plugins/ImportantDLLs",
                       "Assets/config", "Assets/StreamingAssets/Version.xml", "tests/ClientBaseline",
                       "Assets/Resources/KiemVu/Prefabs/UINew", *STICK_SOURCES]
            blobs = subprocess.check_output(
                ["git", "ls-tree", "-r", "--format=%(objectname)", revision, "--", *folders],
                cwd=folder, env=env)
            subprocess.run(["git", "fetch", "--quiet", "--no-tags", "--no-write-fetch-head", "origin", "--stdin"],
                           input=blobs, cwd=folder, env=env, check=True)
    subprocess.run(["python3", "scripts/fixture.py"], env=env, check=True)


if __name__ == "__main__":
    main()
