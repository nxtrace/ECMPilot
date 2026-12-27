#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Check one signed package pair in an offline ARM64 guest on GitHub Actions."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import re
import select
import shutil
import subprocess
import tarfile
import tempfile
import time
import zlib

HERE = Path(__file__).resolve().parent
SYSTEMS = ("ow25", "ow24", "iw25", "iw24")
CPU = {"generic": "0xd08", "cortex-a53": "0xd03", "cortex-a72": "0xd08", "cortex-a76": "0xd0b"}


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def download(url, dest):
    subprocess.run(["curl", "-q", "-fsSL", "--proto", "=https", "--proto-redir", "=https",
                    "--retry", "3", "--max-time", "120", "--max-filesize", "67108864",
                    "--output", dest, url], check=True)
    return sha(dest)


def prepare_disk(tmp, base, board, cpu):
    # The ext4 images have a FAT boot partition. Ignore the fwtool trailer
    # outside the first gzip stream, after authenticating the entire download.
    compressed = tmp / "image.gz"
    if download(base + board["image"], compressed) != board["sha256"]:
        raise ValueError("Firmware hash mismatch")
    decoder = zlib.decompressobj(31)
    with compressed.open("rb") as src, (tmp / "system.img").open("wb") as dest:
        while chunk := src.read(65536):
            dest.write(decoder.decompress(chunk))
        dest.write(decoder.flush())
    if not decoder.eof:
        raise ValueError("Incomplete firmware")

    def copy(name, output):
        offset = 262144 if cpu == "generic" else 4194304
        subprocess.run(["mcopy", "-i", f"system.img@@{offset}", "::/" + name, output],
                       check=True, cwd=tmp, env=dict(os.environ, MTOOLS_SKIP_CHECK="1"))

    kernel = {"generic": "efi/openwrt/vmlinux", "cortex-a76": "kernel_2712.img"}.get(cpu, "kernel8.img")
    copy(kernel, "kernel.bin")
    if sha(tmp / "kernel.bin") != board["kernel"]:
        raise ValueError("Unexpected kernel in boot partition")
    if cpu in ("cortex-a53", "cortex-a72"):
        copy("bcm2710-rpi-3-b.dtb" if cpu == "cortex-a53" else "bcm2711-rpi-4-b.dtb", "guest.dtb")
        # The emulated Pi watchdog can reset the guest under TCG.
        subprocess.run(["fdtput", "-t", "s", "guest.dtb", "/soc/watchdog@7e100000",
                        "status", "disabled"], cwd=tmp, check=True)


def prepare_bundle(tmp, base, board, args, version, result):
    ci = tmp / "ci"
    dist = ci / "dist"
    dist.mkdir(parents=True)
    files = ["ecmpilot.pub", "ecmpilot.rsa.pub", "SHA256SUMS", "SHA256SUMS.sig"]
    for name in ("ecmp-optimizer", "luci-app-ecmp-optimizer"):
        files += [f"{name}-{version}-{args.arch}.apk", f"{name}_{version}_{args.arch}.ipk"]
    for file in files:
        shutil.copyfile(args.packages / file, dist / file)

    # APK requires each local packages.adb alongside the files it indexes.
    feed = ci / "feed"
    feed.mkdir()
    dirs, jobs = {}, {}
    for rel in board["feeds"]:
        folder, name = rel.rsplit("/", 1)
        sub = dirs.setdefault(folder, f"repo{len(dirs)}") if name.endswith((".apk", ".adb")) else ""
        path = feed / sub / name
        path.parent.mkdir(exist_ok=True)
        jobs[path] = rel
    rolling = f"packages/{args.arch}/"
    changed_ipk = {}
    digests = result["dependencies"] = {}
    with ThreadPoolExecutor(max_workers=4) as pool:
        futures = {rel: pool.submit(download, base + rel, path) for path, rel in jobs.items()}
        for rel, future in futures.items():
            digest = digests[rel] = future.result()
            if digest == board["feeds"][rel]:
                continue
            # Only architecture feeds roll between point releases. The guest
            # authenticates APK indexes and checks changed IPKs before install.
            if not rel.startswith(rolling) or not rel.endswith((".ipk", ".apk", "/packages.adb")):
                raise ValueError(f"Archive hash mismatch: {rel}")
            print("Verifying updated feed file in guest:", rel, digest, flush=True)
            if rel.endswith(".ipk"):
                repo, filename = rel.removeprefix(rolling).split("/")
                changed_ipk.setdefault(repo, []).append(f"{digest} {filename}\n")
    for repo, changed in changed_ipk.items():
        folder = feed / ("signed-" + repo)
        folder.mkdir()
        for name in ("Packages.gz", "Packages.sig"):
            rel = rolling + repo + "/" + name
            digests[rel] = download(base + rel, folder / name)
        (folder / "changed").write_text("".join(changed))
    (feed / "SHA256SUMS").write_text("".join(
        f"{digests[rel]}  {path.relative_to(feed)}\n" for path, rel in jobs.items()))
    shutil.copyfile(HERE / "guest.sh", ci / "guest.sh")
    env = dict(os.environ, GOOS="linux", GOARCH="arm64", CGO_ENABLED="0",
               GOWORK="off", GOTOOLCHAIN="local", GOPROXY="off", GOFLAGS="")
    subprocess.run(["go", "build", "-buildvcs=false", "-trimpath", "-o", ci / "peer", HERE / "peer.go"],
                   cwd=tmp, env=env, check=True)
    with tarfile.open(tmp / "bundle.tar", "w", format=tarfile.USTAR_FORMAT) as tar:
        tar.add(ci, arcname="ci")
    return {name: sha(dist / name) for name in files if name.endswith(".apk" if args.system.endswith("25") else ".ipk")}


def qemu(tmp, system, cpu, icount):
    cmd = ["qemu-system-aarch64", "-display", "none", "-monitor", "none",
           "-serial", "stdio", "-no-reboot", "-nodefaults", "-kernel", "kernel.bin"]
    # Functional checks only. Instruction time is independent of host TCG throughput.
    if icount:
        cmd += ["-accel", "tcg,thread=single", "-icount", "shift=0,sleep=on"]
    else:
        cmd += ["-accel", "tcg"]
    common = "rootwait rootfstype=ext4 rw ecmpilot_ci=1"
    if cpu == "generic":
        cmd += ["-machine", "virt", "-cpu", "cortex-a72", "-m", "512M", "-smp", "1" if system == "iw24" else "2",
                "-append", "root=/dev/vda2 console=ttyAMA0,115200 noinitrd " + common,
                "-drive", "file=system.img,if=virtio,format=raw,snapshot=on",
                "-drive", "file=bundle.tar,if=virtio,format=raw,readonly=on"]
        if system in ("ow25", "iw25"):
            # An empty hub can stall virtio TX on both 25.12 kernels.
            # Test traffic only uses the internal veth pairs.
            cmd += ["-nic", "none"]
        else:
            cmd += ["-netdev", "hubport,id=nic0,hubid=0", "-device", "virtio-net-pci,netdev=nic0,romfile="]
        return cmd, "tar -xf /dev/vdb -C /tmp"

    # The Pi kernels use their own storage drivers. Put the guest-only files
    # past the root partition and round the emulated SD card to a power of two.
    disk = tmp / "system.img"
    bundle = tmp / "bundle.tar"
    offset = (disk.stat().st_size + 4095) // 4096
    with disk.open("r+b") as out, bundle.open("rb") as src:
        out.seek(offset * 4096)
        shutil.copyfileobj(src, out)
        out.truncate(1 << (out.tell() - 1).bit_length())
    cmd += ["-nic", "none"]
    if cpu == "cortex-a76":
        dev = "/dev/nvme0n1"
        cmd += ["-machine", "virt,gic-version=3", "-cpu", cpu, "-m", "768M", "-smp", "2",
                "-append", f"earlycon=pl011,mmio32,0x09000000 console=ttyAMA0,115200 root={dev}p2 " + common,
                "-drive", "file=system.img,if=none,id=rootfs,format=raw", "-device", "nvme,serial=fixture,drive=rootfs"]
    else:
        model, dev, uart = ("raspi3b", "/dev/mmcblk0", "0x3f201000") if cpu == "cortex-a53" else (
            "raspi4b", "/dev/mmcblk1", "0xfe201000")
        # With instruction time, let Linux idle the secondary cores instead
        # of leaving them in the Pi firmware's secondary boot loop.
        limit = "" if icount else "maxcpus=1 "
        cmd += ["-machine", model, "-dtb", "guest.dtb",
                "-append", limit + f"console=ttyAMA1,115200 earlycon=pl011,mmio32,{uart} root={dev}p2 " + common,
                "-drive", "file=system.img,if=sd,format=raw"]
    blocks = (bundle.stat().st_size + 4095) // 4096
    return cmd, f"dd if={dev} bs=4096 skip={offset} count={blocks} 2>/dev/null | tar -xf - -C /tmp"


def console(tmp, cmd, stage, expect, evidence):
    machine = cmd[cmd.index("-machine") + 1]
    # The Pi and the single-core ImmortalWrt 24.10 guest can miss early input.
    confirm_uart = "-icount" in cmd and (machine.startswith("raspi") or evidence.get("system") == "iw24")
    evidence["machine"] = machine
    proc = subprocess.Popen(cmd, cwd=tmp, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, bufsize=0)
    log = bytearray()

    def wait(pattern, seconds, offset=0):
        until = time.monotonic() + seconds
        while time.monotonic() < until:
            if match := re.search(pattern, log[offset:]):
                return match
            if select.select([proc.stdout], [], [], 0.5)[0]:
                chunk = os.read(proc.stdout.fileno(), 65536)
                if not chunk:
                    break
                log.extend(chunk)
        raise RuntimeError(f"Guest did not reach {pattern!r}")

    def send(line):
        data = (line + "\r").encode()
        for i in range(0, len(data), 8):
            proc.stdin.write(data[i:i+8])
            time.sleep(0.025)

    def launch(line):
        if not confirm_uart:
            send(line)
            return
        # The UART may drop bytes during boot. Only press Enter after
        # checking the entire echoed command, allowing for terminal wrapping.
        data = line.encode()
        for _ in range(3):
            start = len(log)
            try:
                for pos in range(0, len(data), 4):
                    block = data[pos:pos+4]
                    offset = len(log)
                    proc.stdin.write(block)
                    wait(rb"[\r\n]*".join(re.escape(bytes([ch])) for ch in block), 6, offset)
                    time.sleep(0.025)
            except RuntimeError:
                if proc.poll() is not None:
                    raise
            else:
                if data in log[start:].replace(b"\r", b"").replace(b"\n", b""):
                    proc.stdin.write(b"\r")
                    return
            offset = len(log)
            proc.stdin.write(b"\x03")
            wait(rb"root@.*?# ", 10, offset)
        raise RuntimeError("UART did not echo the full command")

    try:
        wait(rb"Please press Enter|init complete|root@.*?# ", 360 if confirm_uart else 180)
        # Serial input may arrive while the UART is still being initialized.
        attempts = 6 if confirm_uart else 1
        for attempt in range(attempts):
            send("")
            try:
                wait(rb"root@.*?# ", 20 if confirm_uart else 45)
                break
            except RuntimeError:
                if proc.poll() is not None or attempt + 1 == attempts:
                    raise
        if confirm_uart:
            wait(rb"done loading kernel modules from /etc/modules\.d/", 90)
        time.sleep(0.4)
        for _ in range(3):
            offset = len(log)
            send("pwd")
            try:
                wait(rb"\n/(?:root)?\r*\n", 8, offset)
                break
            except RuntimeError:
                if proc.poll() is not None:
                    raise
        else:
            raise RuntimeError("Guest console not ready")
        launch(f"sleep 4; {stage} && sh /tmp/ci/guest.sh {expect}; echo CI_RC=$?")
        if wait(rb"CI_RC=(\d+)", 1050)[1] != b"0":
            raise RuntimeError("Guest validation failed")
        result = re.search(rb"CI_PASS\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)", log)
        board = re.search(rb"CI_SYSTEM (\S+) (\S+) (\S+) (\S+)", log)
        if not result or not board:
            raise RuntimeError("Guest did not report its results")
        send("sync; poweroff -f")
        port, available, connected, conflicts, original, preferred = map(int, result.groups())
        return dict(kernel=board[4].decode(), preferred_port=port, available=available,
                    probes_connected=connected, conflicts=conflicts,
                    original_heartbeats=original, preferred_heartbeats=preferred)
    except Exception:
        for line in log.decode(errors="replace").splitlines()[-35:]:
            print("guest |", line[:500])
        raise
    finally:
        evidence["learning_guard_samples"] = [
            token.decode() for token in re.findall(rb"CI_LEARN \d+ ([a-z_]+)", log)
        ]
        try:
            proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--system", choices=SYSTEMS, required=True)
    parser.add_argument("--arch", choices=["aarch64_" + k for k in CPU], required=True)
    parser.add_argument("--packages", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--icount", action="store_true", help="Use QEMU instruction time for functional checks")
    args = parser.parse_args()
    if os.getenv("GITHUB_ACTIONS") != "true":
        parser.error("Run the ARM64 matrix only in GitHub Actions")
    os.umask(0o077)
    system = json.loads((HERE / "sources.json").read_text())[args.system]
    board = system["arches"][args.arch]
    cpu = args.arch.removeprefix("aarch64_")
    base = f"https://downloads.{system['vendor']}.org/releases/{system['release']}/"
    version = (HERE.parents[2] / "VERSION").read_text().strip() + "-r1"
    if not re.fullmatch(r"\d+\.\d+\.\d+-r1", version):
        parser.error("Expected a stable release version")
    vendor = "OpenWrt" if system["vendor"] == "openwrt" else "ImmortalWrt"
    expect = f"{vendor} {system['release']} {args.arch} {version} {CPU[cpu]}"
    result = dict(ok=False, system=args.system, release=system["release"], arch=args.arch,
                  accelerator="tcg,thread=single" if args.icount else "tcg",
                  icount="shift=0,sleep=on" if args.icount else None,
                  version=version, image=base + board["image"], sha256=board["sha256"])
    started = time.monotonic()
    try:
        with tempfile.TemporaryDirectory() as work:
            tmp = Path(work)
            print("Preparing", expect, flush=True)
            prepare_disk(tmp, base, board, cpu)
            result["packages"] = prepare_bundle(tmp, base, board, args, version, result)
            cmd, stage = qemu(tmp, args.system, cpu, args.icount)
            print("Starting", cmd[cmd.index("-machine") + 1], flush=True)
            result.update(console(tmp, cmd, stage, expect, result))
            result.update(ok=True, panel_compatible=True)
    finally:
        result["elapsed_seconds"] = round(time.monotonic() - started, 2)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(result, indent=2) + "\n")
        # The host-side artifact uploader runs outside the build container.
        args.output.chmod(0o644)
        print(json.dumps({k: v for k, v in result.items() if k != "dependencies"}))


if __name__ == "__main__":
    main()
