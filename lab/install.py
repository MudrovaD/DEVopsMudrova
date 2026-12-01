"""Install the Jenkins WAR and exact plugin set for the LifeDays lab."""
import base64
import hashlib
import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys

target = Path(sys.argv[1]).resolve()
plugins = target / "plugins"
plugins.mkdir(parents=True, exist_ok=True)
lock = json.loads(Path(__file__).with_name("jenkins-lock.json").read_text())

def install(item):
    path, entry = item
    expected = base64.b64decode(entry["sha256"])
    if path.exists() and hashlib.sha256(path.read_bytes()).digest() == expected:
        return
    temp = path.with_suffix(".part")
    subprocess.run(["curl", "-fsSL", "--retry", "3", "--max-time", "240",
                    entry["url"], "-o", str(temp)], check=True)
    if hashlib.sha256(temp.read_bytes()).digest() != expected:
        raise ValueError(f"SHA-256 mismatch for {path.name}")
    temp.replace(path)
    print(path.name, flush=True)

items = [(target / "jenkins.war", lock["core"])]
items += [(plugins / (name + ".jpi"), data) for name, data in lock["plugins"].items()]
with ThreadPoolExecutor(max_workers=8) as pool:
    list(pool.map(install, items))
