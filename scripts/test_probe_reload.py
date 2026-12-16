"""Exercise cold start and reload in two local headless processes with isolated storage."""

import os
from pathlib import Path
import subprocess
import tempfile


def run():
    script = Path(__file__).resolve()
    godot = os.environ.get("G", os.environ.get("GODOT", "godot"))
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder).resolve()
        env = dict(PATH=os.environ["PATH"], HOME=str(root), XDG_DATA_HOME=str(root))
        for phase in ("cold", "warm"):
            result = subprocess.run(
                [godot, "--headless", "--path", script.parents[1] / "client", "--script",
                 script.with_suffix(".gd"), "--quit-after", "60", "--", phase, root],
                env=env, capture_output=True, text=True, timeout=20, check=True)
            assert f"PASS reload {phase}" in result.stdout and "ERROR" not in result.stderr, result
            print(result.stdout.strip())


if __name__ == "__main__":
    run()
