#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Verify signed release files and match them to successful hosted router jobs."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tarfile
import tempfile

from matrix import ARM, X86

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build import ARCHES, CORE, DEPS, PANEL, ROOT

REPO = os.environ["GITHUB_REPOSITORY"]
VERSION = (ROOT / "VERSION").read_text().strip()
PUBLIC = {"ecmpilot.pub", "ecmpilot.rsa.pub"}
SIGNATURE = {"SHA256SUMS", "SHA256SUMS.sig"}


def run(*args, **kwargs):
    return subprocess.check_output(args, **kwargs)


def api(endpoint):
    return json.loads(run("gh", "api", f"repos/{REPO}/{endpoint}"))


def require(ok, what):
    if not ok:
        raise ValueError(what)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def manifest(folder, files, *, server=False):
    signatures = SIGNATURE | ({"SHA256SUMS.rsa.sig"} if server else set())
    names = {p.name for p in folder.iterdir()}
    require(names == files | PUBLIC | signatures, f"Unexpected files in {folder}")
    expected = "".join(f"{digest(folder / name)}  {name}\n" for name in sorted(names - signatures))
    require((folder / "SHA256SUMS").read_text() == expected, "Incomplete checksums")
    run("usign", "-V", "-p", "ecmpilot.pub", "-m", "SHA256SUMS", "-x", "SHA256SUMS.sig", cwd=folder)


def packages(arch):
    files = set()
    for name in (CORE, PANEL):
        files.add(f"{name}-{VERSION}-r1-{arch}.apk")
        files.add(f"{name}_{VERSION}-r1_{arch}.ipk")
    return files


def identity(folder, name, arch):
    if name.endswith(".ipk"):
        return digest(folder / name)
    apk = ["apk", "--no-network", "--repositories-file", "/dev/null", "--keys-dir", folder]
    run(*apk, "verify", folder / name)
    dump = run(*apk, "adbdump", folder / name)
    signature = rb"(?m)^# sig .+: OK$"
    require(len(re.findall(signature, dump)) == 1, f"Missing APK signature for {name}")
    for field in ("license: GPL-3.0-only", f"arch: {arch}", f"version: {VERSION}-r1"):
        require(field.encode() in dump, f"{name} missing {field}")
    # The public release has a fresh signing key. Compare all ADB fields,
    # including the package identity, scripts, metadata and file hashes.
    return hashlib.sha256(re.sub(signature, b"", dump).strip()).hexdigest()


def check_kit(release, kit, arch):
    prefix = f"./ECMPilot-{VERSION}-{arch}/"
    scripts = {"install.sh", "QUICKSTART.md", "auto-upgrade.sh", "rollback-keys"}
    with tempfile.TemporaryDirectory() as tmp, tarfile.open(release / kit) as archive:
        folder = Path(tmp)
        for entry in archive:
            name = Path(entry.name).name
            require(entry.isfile() and entry.name == prefix + name, entry.name)
            require(entry.mode == (0o755 if name == "install.sh" else 0o644), name)
            contents = archive.extractfile(entry).read()
            with (folder / name).open("xb") as out:
                out.write(contents)
            if name in scripts:
                template = (ROOT / "packaging" / name).read_text()
                expected = template.replace("@ARCH@", arch).replace("@SEMVER@", VERSION)
                require(contents == expected.replace("@VERSION@", VERSION + "-r1").encode(), name)
            elif name not in SIGNATURE:
                require(contents == (release / name).read_bytes(), name)
        manifest(folder, packages(arch) | scripts)


def check_router(release):
    router = (ROOT / "packaging/install-router.sh").read_text()
    # Never publish a kit that cannot stage a rollback for the current stable release.
    stable = json.loads((ROOT / "docs/public/releases.json").read_text())
    previous = stable["tag"].removeprefix("v")
    public_key, = (item["sha256"] for item in stable["assets"] if item["name"] == "ecmpilot.pub")
    pins = (ROOT / "packaging/rollback-keys").read_text().splitlines()
    require([line for line in pins if line.startswith(previous + " ")] == [previous + " " + public_key],
            f"Missing or conflicting rollback key for {previous}")
    for key, name in [("core_deps", CORE), ("panel_deps", PANEL)]:
        expected = set(DEPS[name].split())
        if name == PANEL:
            expected -= set(DEPS[CORE].split()) | {CORE}
        deps = re.search(rf"^{key}='([^']+)'$", router, re.M)
        require(deps and set(deps[1].split()) == expected, f"Installer dependencies: {name}")
    expected = router.replace("@VERSION@", VERSION).replace("@KEY_SHA256@", digest(release / "ecmpilot.pub"))
    require((release / "install-router.sh").read_bytes() == expected.encode(), "Router installer mismatch")
    run("sh", "-n", release / "install-router.sh")


def check_source(source):
    tracked = set(run("git", "ls-files", "-z").decode().split("\0")) - {""}
    lock = json.loads((ROOT / "packages" / (PANEL + "-next") / "package-lock.json").read_text())
    vendor = {"vendor/npm/" + item["resolved"].split("registry.npmjs.org/")[1].replace("/", "_")
              for name, item in lock["packages"].items() if name and not name.startswith("node_modules/@esbuild/")}
    # release.py already verifies the npm archive bytes against the lockfile.
    remaining = tracked | vendor
    with tarfile.open(source) as archive:
        for entry in archive:
            prefix = f"./ECMPilot-{VERSION}/"
            name = entry.name.removeprefix(prefix)
            require(entry.isfile() and entry.name.startswith(prefix) and name in remaining, entry.name)
            remaining.remove(name)
            if name in tracked:
                require(archive.extractfile(entry).read() == (ROOT / name).read_bytes(), name)
    require(not remaining, "Incomplete source archive")


def verify_jobs(release, notes):
    ids = set(re.findall(rf"https://github.com/{re.escape(REPO)}/actions/runs/(\d+)", notes))
    needed = {"arm64 ({system}, {arch})".format(**c) for c in ARM}
    needed.update("x86-router ({ram}, {version}, {mode})".format(**c) for c in X86)
    final = {name: identity(release, name, arch) for arch in ARCHES for name in packages(arch)}
    inputs = ["packages", "packaging", "tools/build.py", "VERSION", "LICENSE", "licenses"]
    for run_id in sorted(ids):
        ref = f"actions/runs/{run_id}"
        info = api(ref)
        require(info["event"] == "push" and info["path"] == ".github/workflows/ci.yml"
                and info["head_branch"].startswith("codex/verified-"), ref)
        run("git", "diff", "--exit-code", "--quiet", info["head_sha"], "HEAD", "--", *inputs)
        jobs = api(ref + "/jobs?per_page=100")["jobs"]
        passed = {j["name"] for j in jobs if j["conclusion"] == "success"}
        require("check" in passed and passed & needed, f"No new passing jobs in {ref}")
        with tempfile.TemporaryDirectory() as tmp:
            run("gh", "run", "download", run_id, "--repo", REPO, "--name", "candidate", "--dir", tmp)
            for arch in ARCHES:
                folder = Path(tmp) / arch
                manifest(folder, packages(arch))
                for name in packages(arch):
                    require(identity(folder, name, arch) == final[name], f"{name} differs from {ref}")
        print("Verified", ref, sorted(passed & needed))
        needed -= passed
    require(not needed, f"Missing successful jobs: {sorted(needed)}")


def main(release):
    source = f"ECMPilot-v{VERSION}-source.tar.gz"
    files = {source, "RELEASE.md"}
    for arch in ARCHES:
        kit = f"ECMPilot-v{VERSION}-{arch}.tar.gz"
        files.update(packages(arch) | {kit})
        check_kit(release, kit, arch)
    # Rebuild from the same checkout to reject stale, incomplete or mixed
    # server kits without depending on a second external artifact service.
    with tempfile.TemporaryDirectory() as tmp:
        run(sys.executable, "-B", ROOT / "packaging/anchor/build.py", "--out", tmp)
        for machine in ("amd64", "arm64"):
            for name in [f"ECMPilot-Anchor-v{VERSION}-linux-{machine}.tar.gz",
                         f"ecmpilot-anchor-v{VERSION}-linux-{machine}"]:
                require(digest(release / name) == digest(Path(tmp) / name), f"Anchor mismatch: {name}")
                files.add(name)
    rsa_digest = digest(release / "ecmpilot.rsa.pub")
    script = (ROOT / "packaging/anchor/install-anchor.sh").read_text()
    expected = script.replace("@VERSION@", VERSION).replace("@RSA_SHA256@", rsa_digest)
    require((release / "install-anchor.sh").read_text() == expected, "Installer mismatch")
    if tuple(map(int, VERSION.split("."))) > (1, 1, 0):
        check_router(release)
        files.add("install-router.sh")
    manifest(release, files | {"install-anchor.sh"}, server=True)
    run("openssl", "dgst", "-sha256", "-verify", "ecmpilot.rsa.pub",
        "-signature", "SHA256SUMS.rsa.sig", "SHA256SUMS", cwd=release)
    check_source(release / source)
    template = (ROOT / f"docs/releases/v{VERSION}.md").read_text()
    notes = (release / "RELEASE.md").read_text()
    template = template.replace("@KEY_SHA256@", digest(release / "ecmpilot.pub"))
    require(notes == template.replace("@RSA_SHA256@", rsa_digest), "Release notes")
    verify_jobs(release, notes)
    for asset in sorted(release.iterdir()):
        print("ASSET", digest(asset), asset.name)


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
