#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Assemble a verified installation kit and release assets from a clean checkout."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from urllib.parse import urlsplit
from urllib.request import urlopen

from build import ARCHES, ROOT, CORE, PANEL, checksums, run, tar_gz


def npm_sources(cache):
    """Include the exact library distributions consumed by the bundle."""
    lock = json.loads((ROOT / "packages/luci-app-ecmp-optimizer-next/package-lock.json").read_text())
    for name, data in sorted(lock["packages"].items()):
        if not name or name.startswith("node_modules/@esbuild/"):
            # esbuild's native, platform-specific executables are build tools.
            continue
        url = data["resolved"]
        parts = urlsplit(url)
        if parts.scheme != "https" or parts.netloc != "registry.npmjs.org":
            raise ValueError("Not an npm registry URL")
        path = parts.path[1:].replace("/", "_")
        if not path.endswith(".tgz") or len(path) > 90:
            raise ValueError(path)
        if cache:
            body = (cache / path).read_bytes()
        else:
            with urlopen(url, timeout=60) as response:
                body = response.read()
        if data["integrity"] != "sha512-" + base64.b64encode(hashlib.sha512(body).digest()).decode():
            raise ValueError(name + " failed verification")
        yield "vendor/npm/" + path, 0o644, body


def sources(version, cache):
    prefix = f"ECMPilot-{version}/"
    files = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")
    content = []
    for name in sorted(filter(None, files)):
        path = ROOT / name
        if path.is_symlink() or not path.is_file():
            raise ValueError(name)
        content.append((prefix + name, 0o755 if path.stat().st_mode & 0o111 else 0o644, path.read_bytes()))
    if not ({"VERSION", "LICENSE", "packages/ecmp-optimizer/main.go", "packages/luci-app-ecmp-optimizer-next/package-lock.json"} <= set(files)):
        raise SystemExit("Build a source archive from a tracked checkout")
    for name, mode, body in npm_sources(cache):
        content.append((prefix + name, mode, body))
    return tar_gz(content)


def kit(packages, version, revision, arch, keys):
    with tempfile.TemporaryDirectory() as tmp:
        staging = Path(tmp)
        for name in (CORE, PANEL):
            for package in (f"{name}-{revision}-{arch}.apk", f"{name}_{revision}_{arch}.ipk"):
                shutil.copyfile(packages / package, staging / package)
        for script in ["QUICKSTART.md", "install.sh", "auto-upgrade.sh", "rollback-keys"]:
            text = (ROOT / "packaging" / script).read_text()
            text = text.replace("@ARCH@", arch).replace("@SEMVER@", version).replace("@VERSION@", revision)
            (staging / script).write_text(text)
        checksums(staging, keys)
        return tar_gz([(f"ECMPilot-{version}-{arch}/" + f.name, 0o755 if f.name == "install.sh" else 0o644,
                        f.read_bytes()) for f in sorted(staging.iterdir())])


def router_asset(dest, version, fingerprint):
    # The v1.1.0 manifest is already frozen. Never extend a published kit.
    if tuple(map(int, version.split("."))) <= (1, 1, 0):
        return
    router = (ROOT / "packaging/install-router.sh").read_text()
    router = router.replace("@VERSION@", version).replace("@KEY_SHA256@", fingerprint)
    (dest / "install-router.sh").write_text(router)


def anchor_assets(dest, version, keys):
    # Bind this release's server installer to the same RSA key as its APKs.
    # The website pins the complete script separately, before it runs.
    digest = hashlib.sha256((keys / "ecmpilot.rsa.pub").read_bytes()).hexdigest()
    script = (ROOT / "packaging/anchor/install-anchor.sh").read_text()
    script = script.replace("@VERSION@", version).replace("@RSA_SHA256@", digest)
    (dest / "install-anchor.sh").write_text(script)
    with tempfile.TemporaryDirectory() as tmp:
        run(sys.executable, "-B", ROOT / "packaging/anchor/build.py", "--out", tmp)
        for arch in ("amd64", "arm64"):
            for name in [f"ECMPilot-Anchor-v{version}-linux-{arch}.tar.gz",
                         f"ecmpilot-anchor-v{version}-linux-{arch}"]:
                shutil.copyfile(Path(tmp) / name, dest / name)
    return digest


def sign_server_manifest(dest, keys):
    # Keep the original usign signature. Linux hosts can verify the same bytes
    # with their distribution's OpenSSL without installing router tools.
    signature = dest / "SHA256SUMS.rsa.sig"
    run("openssl", "dgst", "-sha256", "-sign", keys / "release.rsa",
        "-out", signature, dest / "SHA256SUMS")
    run("openssl", "dgst", "-sha256", "-verify", dest / "ecmpilot.rsa.pub",
        "-signature", signature, dest / "SHA256SUMS")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--packages", type=Path, required=True, help="Output root from build.py")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--keys", type=Path, required=True)
    parser.add_argument("--arch", choices=ARCHES + ["all"], default="x86_64")
    parser.add_argument("--npm-cache", type=Path, help="Verified library tarballs from an offline source archive")
    args = parser.parse_args()
    if args.keys.resolve().is_relative_to(ROOT):
        parser.error("Keep signing keys outside the source tree")
    version = (ROOT / "VERSION").read_text().strip()
    tag = f"v{version}"
    dest = args.out
    dest.mkdir(exist_ok=True, parents=True)
    if any(dest.iterdir()):
        parser.error("Release output must be empty")
    for arch in ARCHES if args.arch == "all" else [args.arch]:
        pkgs = (args.packages / arch).resolve()
        usign = os.environ.get("USIGN", "usign")
        apk = os.environ.get("APK", "apk")
        run(usign, "-V", "-p", (args.keys / "ecmpilot.pub").resolve(), "-m", "SHA256SUMS", "-x", "SHA256SUMS.sig", cwd=pkgs)
        run("sha256sum", "-c", "SHA256SUMS", cwd=pkgs)
        with tempfile.TemporaryDirectory() as tmp:
            shutil.copyfile(args.keys / "ecmpilot.rsa.pub", Path(tmp) / "ecmpilot.rsa.pub")
            run(apk, "--no-network", "--keys-dir", tmp, "--repositories-file", "/dev/null", "verify",
                *sorted(pkgs.glob("*.apk")))
        for name in (CORE, PANEL):
            for pkg in (f"{name}-{version}-r1-{arch}.apk", f"{name}_{version}-r1_{arch}.ipk"):
                shutil.copyfile(pkgs / pkg, dest / pkg)
        (dest / f"ECMPilot-{tag}-{arch}.tar.gz").write_bytes(kit(pkgs, version, version+"-r1", arch, args.keys))
    rsa_digest = anchor_assets(dest, version, args.keys)
    (dest / f"ECMPilot-{tag}-source.tar.gz").write_bytes(sources(version, args.npm_cache))
    fingerprint = hashlib.sha256((args.keys / "ecmpilot.pub").read_bytes()).hexdigest()
    router_asset(dest, version, fingerprint)
    notes = (ROOT / f"docs/releases/{tag}.md").read_text().replace("@KEY_SHA256@", fingerprint)
    (dest / "RELEASE.md").write_text(notes.replace("@RSA_SHA256@", rsa_digest))
    checksums(dest, args.keys)
    sign_server_manifest(dest, args.keys)
    print("Release public key SHA-256", fingerprint)


if __name__ == "__main__":
    main()
