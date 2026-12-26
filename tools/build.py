#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Build a matched core and LuCI pair. Signing keys stay outside the checkout."""
import argparse
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
EPOCH = int(os.environ.get("SOURCE_DATE_EPOCH", 1767225600))
ARCHES = ["x86_64", "aarch64_generic", "aarch64_cortex-a53", "aarch64_cortex-a72", "aarch64_cortex-a76"]
CORE = "ecmp-optimizer"
PANEL = "luci-app-ecmp-optimizer"
DEPS = {
    CORE: "firewall4 nftables-json conntrack uci ubus ucode ucode-mod-ubus ucode-mod-uloop ucode-mod-fs procd kmod-nft-core kmod-nft-nat",
    PANEL: "luci-base rpcd uci nftables-json ecmp-optimizer",
}
DESC = {
    CORE: "ECMP-aware IPv4 TCP source port selection",
    PANEL: "ECMPilot dashboards and configuration for LuCI",
}
SCRIPTS = {
    CORE: {"postinst": "core-start", "prerm": "core-stop"},
    PANEL: {"postinst": "luci-reload", "postrm": "luci-reload"},
}
HOOKS = {
    "postinst": ["post-install", "post-upgrade"],
    "prerm": ["pre-deinstall", "pre-upgrade"],
    "postrm": ["post-deinstall"],
}


def run(*args, **kwargs):
    subprocess.run(args, check=True, **kwargs)


def tar_gz(items):
    """Create a reproducible OpenWrt tarball, including directory entries."""
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream, mode="w", format=tarfile.USTAR_FORMAT) as tar:
        for name, mode, data in items:
            entry = tarfile.TarInfo("./" + name)
            entry.mtime = EPOCH
            entry.mode = mode
            entry.uname = entry.gname = "root"
            if data is None:
                entry.type = tarfile.DIRTYPE
                tar.addfile(entry)
            else:
                entry.size = len(data)
                tar.addfile(entry, io.BytesIO(data))
    # Normalize the OS byte across Python versions.
    data = gzip.compress(stream.getvalue(), compresslevel=9, mtime=0)
    return data[:9] + b"\xff" + data[10:]


def ipk(stage, name, version, arch, out, *, require_core=None):
    depends = ', '.join(DEPS[name].split())
    if require_core:
        depends = depends.replace(CORE, f"{CORE} (= {require_core})")
    payload = []
    size = 0
    for path in sorted(stage.rglob("*")):
        data = path.read_bytes() if path.is_file() else None
        size += len(data or b"")
        payload.append((path.relative_to(stage).as_posix(), path.stat().st_mode & 0o777, data))
    control = f"""Package: {name}
Version: {version}
Architecture: {arch}
Depends: {depends}
Section: net
License: GPL-3.0-only
Maintainer: ECMPilot contributors
Installed-Size: {size}
Description: {DESC[name]}
"""
    metadata = [("control", 0o644, control.encode())]
    if name == CORE:
        metadata.append(("conffiles", 0o644, b"/etc/config/ecmp_optimizer\n"))
    for hook, script in SCRIPTS[name].items():
        metadata.append((hook, 0o755, (ROOT / "packaging" / script).read_bytes()))
    package = tar_gz([
        ("debian-binary", 0o644, b"2.0\n"),
        ("control.tar.gz", 0o644, tar_gz(metadata)),
        ("data.tar.gz", 0o644, tar_gz(payload)),
    ])
    (out / f"{name}_{version}_{arch}.ipk").write_bytes(package)


def apk(stage, name, version, arch, out, keys, *, require_core=None):
    depends = DEPS[name]
    if require_core:
        depends = depends.replace(CORE, f"{CORE}={require_core}")
    tool = os.environ.get("APK", "apk")
    dest = out / f"{name}-{version}-{arch}.apk"
    cmd = [tool, "mkpkg", "--compat", "3.0.5", "--xattrs=no", "--files", stage,
           "--info", f"name:{name}", "--info", f"version:{version}", "--info", f"arch:{arch}",
           "--info", "license:GPL-3.0-only", "--info", f"description:{DESC[name]}",
           "--info", f"depends:{depends}", "--output", dest]
    for hook, script in SCRIPTS[name].items():
        for action in HOOKS[hook]:
            cmd.extend(["--script", f"{action}:{ROOT / 'packaging' / script}"])
    if keys:
        cmd.extend(["--sign-key", keys / "release.rsa"])
    if os.getuid() and shutil.which("fakeroot"):
        # Only the private staging tree is affected, in a fake ownership namespace.
        cmd = ["fakeroot", "sh", "-ec", 'chown -R 0:0 "$1"; shift; exec "$@"', "sh", stage, *cmd]
    run(*cmd)
    meta = subprocess.check_output([tool, "--allow-untrusted", "adbdump", dest], text=True)
    owners = re.findall(r"^\s+(?:user|group): (.+)$", meta, re.M)
    if not owners or set(owners) != {"root"}:
        dest.unlink()
        raise SystemExit("APK needs root:root metadata. Install fakeroot on the build host.")


def payload(stage, name, version, arch):
    panel = name == PANEL
    project = ROOT / "packages" / name
    shutil.copytree(project / "files", stage)
    notices = stage / "usr/share/doc" / name
    notices.mkdir(parents=True)
    for src in [ROOT / "LICENSE", ROOT / "licenses/Go-LICENSE", ROOT / "licenses/Go-PATENTS"]:
        shutil.copyfile(src, notices / src.name)
    ldflags = "-s -w"
    if panel:
        dist = ROOT / "packages" / (PANEL + "-next") / "dist"
        ids = json.loads((dist / "assets.json").read_text())
        resources = Path("www/luci-static/resources")
        for filename in ["view/ecmp-optimizer.js", "ecmp/next-licenses.txt",
                         f"ecmp/next-{ids['jsId']}.js", f"ecmp/next-{ids['cssId']}.css"]:
            shutil.copyfile(dist / resources / filename, stage / resources / filename)
        target = stage / "usr/libexec/rpcd/luci.ecmp_optimizer"
        project /= "rpc"
        ldflags += f" -X main.expectedVersion={version}"
    else:
        updater = stage / "usr/libexec/ecmpilot-update"
        updater.write_text(updater.read_text().replace("@VERSION@", version))
        target = stage / "usr/sbin/ecmp-optimizer"
        ldflags += f" -X main.packageVersion={version}"
    target.parent.mkdir(exist_ok=True, parents=True)
    env = dict(os.environ, GOOS="linux", GOARCH="amd64" if arch == "x86_64" else "arm64",
               CGO_ENABLED="0", GOWORK="off", GOTOOLCHAIN="local", GOAMD64="v1", GOARM64="v8.0", GOFLAGS="")
    run("go", "build", "-trimpath", "-buildvcs=false", "-ldflags", ldflags, "-o", target, ".", cwd=project, env=env)
    for path in [stage, *stage.rglob("*")]:
        if path.is_symlink():
            raise SystemExit(f"Unexpected symlink: {path}")
        executable = (path.is_dir() or path == target or path.parent == stage / "etc/init.d" or
                      path == stage / "usr/libexec/ecmp-optimizer-start")
        path.chmod(0o755 if executable else 0o644)
        os.utime(path, (EPOCH, EPOCH))


def checksums(out, keys):
    if keys:
        for pub in ["ecmpilot.rsa.pub", "ecmpilot.pub"]:
            shutil.copyfile(keys / pub, out / pub)
    manifest = out / "SHA256SUMS"
    manifest.write_text("".join(
        f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}\n"
        for p in sorted(out.iterdir()) if p.is_file() and not p.name.startswith("SHA256SUMS")
    ))
    if keys:
        usign = os.environ.get("USIGN", "usign")
        run(usign, "-S", "-m", manifest, "-s", keys / "release.sec", "-x", out / "SHA256SUMS.sig",
            "-c", "ECMPilot distribution")
        run(usign, "-V", "-m", manifest, "-p", out / "ecmpilot.pub", "-x", out / "SHA256SUMS.sig")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--arch", choices=ARCHES + ["all"], default="x86_64")
    parser.add_argument("--format", choices=["apk", "ipk", "both"], default="both")
    parser.add_argument("--out", type=Path, default=ROOT / "out")
    parser.add_argument("--keys", type=Path, help="Directory containing the dedicated release keys")
    parser.add_argument("--revision", type=int, default=1)
    parser.add_argument("--core-only", action="store_true")
    args = parser.parse_args()
    if args.revision < 0:
        parser.error("Invalid revision")
    version = (ROOT / "VERSION").read_text().strip() + f"-r{args.revision}"
    keys = args.keys.resolve() if args.keys else None
    if keys and keys.is_relative_to(ROOT):
        parser.error("Keep signing keys outside the source tree")
    for arch in ARCHES if args.arch == "all" else [args.arch]:
        out = args.out.resolve() / arch
        out.mkdir(parents=True, exist_ok=True)
        if any(out.iterdir()):
            parser.error(f"Use an empty output directory: {out}")
        with tempfile.TemporaryDirectory() as temp:
            for name in ([CORE] if args.core_only else [CORE, PANEL]):
                stage = Path(temp) / name
                payload(stage, name, version, arch)
                if args.format in ["both", "ipk"]:
                    ipk(stage, name, version, arch, out)
                if args.format in ["both", "apk"]:
                    apk(stage, name, version, arch, out, keys)
        checksums(out, keys)
        print(out)


if __name__ == "__main__":
    main()
