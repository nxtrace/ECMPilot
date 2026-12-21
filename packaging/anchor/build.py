#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Build matching static Linux Anchor binaries and archives. release.py signs the manifest."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from build import tar_gz

ARCHES = ("amd64", "arm64")
FILES = ("ecmpilot-anchor.service", "anchor.env.example", "auth.conf.example",
         "Dockerfile", ".dockerignore", "compose.yaml", "compose.auth.yaml", "compose.image.yaml")


def archive(version, arch):
    env = dict(os.environ, GOOS="linux", GOARCH=arch, GOAMD64="v1", GOARM64="v8.0",
               GOFLAGS="", GOWORK="off", GOTOOLCHAIN="local", GOPROXY="off", CGO_ENABLED="0")
    name = f"ECMPilot-Anchor-v{version}-linux-{arch}"
    with tempfile.TemporaryDirectory() as temp:
        binary = Path(temp) / "ecmpilot-anchor"
        subprocess.run(["go", "build", "-trimpath", "-buildvcs=false", "-ldflags",
                        f"-s -w -X main.version={version}", "-o", binary, "./cmd/ecmpilot-anchor"],
                       cwd=ROOT / "packages/ecmp-optimizer", env=env, check=True)
        payload = binary.read_bytes()
        items = [(name, 0o755, None), (f"{name}/{binary.name}", 0o755, payload)]
    files = [HERE / n for n in FILES]
    files += [ROOT / "LICENSE", ROOT / "NOTICE.md", ROOT / "licenses/Go-LICENSE", ROOT / "licenses/Go-PATENTS"]
    for path in files:
        if path.is_symlink() or not path.is_file():
            raise ValueError(f"Invalid package file {path.name}")
        items.append((f"{name}/{path.name}", 0o644, path.read_bytes()))
    return name + ".tar.gz", tar_gz(items), payload


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--arch", choices=ARCHES, help="default: both")
    parser.add_argument("--out", type=Path, default=ROOT / "out/anchor")
    args = parser.parse_args()
    version = (ROOT / "VERSION").read_text().strip()
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        parser.error("Invalid VERSION")
    args.out.mkdir(parents=True, exist_ok=True)
    if any(args.out.iterdir()):
        parser.error("Use an empty output directory")
    sums = []
    for arch in ([args.arch] if args.arch else ARCHES):
        name, data, binary = archive(version, arch)
        raw = f"ecmpilot-anchor-v{version}-linux-{arch}"
        for filename, body in [(name, data), (raw, binary)]:
            path = args.out / filename
            path.write_bytes(body)
            if filename == raw:
                path.chmod(0o755)
            sums.append(f"{hashlib.sha256(body).hexdigest()}  {filename}\n")
            print(path)
    (args.out / "SHA256SUMS").write_text("".join(sums))


if __name__ == "__main__":
    main()
