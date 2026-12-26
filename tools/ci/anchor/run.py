#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Run offline anchor checks on a fresh, NIC-free ARM64 OpenWrt image.

Use a reviewed checkout. The cache contains image.gz, boot.bin, feed/*.apk
and feed/<repository>/packages.adb. The known hashes are mandatory.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import select
import shutil
import subprocess
import tarfile
import tempfile
import time
import zlib

from report import summarize

FIXTURE = Path(__file__).resolve().parent
ROOT = FIXTURE.parents[2]
CORE = ROOT/'packages/ecmp-optimizer'
KNOWN = json.loads((ROOT/'tools/ci/arm/sources.json').read_text())['ow25']['arches']['aarch64_generic']


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def programs(work, payload, args):
    """Compile the fixtures without network access or writes to the source tree."""
    env = dict(PATH=os.environ['PATH'], HOME=str(work), CGO_ENABLED='0', GOOS='linux', GOARCH='arm64',
               GOARM64='v8.0', GOWORK='off', GOTOOLCHAIN='local', GOENV='off',
               GOCACHE=str(work/'go-cache'), GOPROXY='off', GOSUMDB='off', GOFLAGS='', TMPDIR=str(work))

    def build(name, source, *, test=False, overlay=None):
        dest = payload/name
        if args.bin_dir and name not in ('fixture', 'pressure'):
            binary = args.bin_dir/name
            if binary.is_symlink() or not binary.is_file():
                raise ValueError(f'Missing or invalid binary: {name}')
            shutil.copyfile(binary, dest)
            return
        cmd = ['go', 'test', '-c'] if test else ['go', 'build']
        if overlay:
            cmd.append(f'-overlay={overlay}')
        cmd += ['-trimpath', '-buildvcs=false', '-ldflags=-s -w', '-o', dest, source]
        subprocess.run(cmd, cwd=CORE, env=env, check=True)

    tests = {'core.test': '.', 'management.test': './management',
             'anchor.test': './cmd/ecmpilot-anchor', 'protocol.test': './anchorproto'}
    for name in args.tests:
        if not args.bin_dir and name not in tests:
            raise ValueError(f'Unknown test program: {name}')
        build(name, tests.get(name), test=True)
    if args.case == 'unit':
        return 'unmodified-tests'
    build('fixture', FIXTURE/'fixture.go')
    if args.case == 'topology':
        return 'fixture-only'
    build('pressure', FIXTURE.parent/'memory/fixture.go')
    build('ecmpilot-anchor', './cmd/ecmpilot-anchor')
    shutil.copyfile(CORE/'files/etc/init.d/ecmp-optimizer', payload/'init')
    shutil.copyfile(CORE/'files/usr/libexec/ecmp-optimizer-start', payload/'ecmp-optimizer-start')
    shutil.copyfile(CORE/'files/usr/libexec/ecmp-status.uc', payload/'ecmp-status.uc')
    shutil.copyfile(FIXTURE/'exercise.sh', payload/'exercise.sh')
    if args.case in ('limits', 'silent'):
        # These checks do not request the public-address diagnostic.
        build('ecmp-optimizer', '.')
        return 'supplied' if args.bin_dir else 'unmodified'
    # Only the disposable guest daemon may accept the two synthetic answers.
    # The source checkout, unit tests and release binaries retain the normal policy.
    overlay = work/'overlay.json'
    if not args.bin_dir:
        original = CORE/'internal/anchorcfg/config.go'
        source = original.read_text()
        signature = 'func PublicIPv4(a netip.Addr) bool {\n'
        if source.count(signature) != 1:
            raise ValueError('Unexpected diagnostic IPv4 policy')
        exception = ('\tif a == netip.MustParseAddr("198.51.100.129") || '
                     'a == netip.MustParseAddr("198.51.100.133") { return true }\n')
        fixture = work/'synthetic.go'
        fixture.write_text(source.replace(signature, signature + exception))
        overlay.write_text(json.dumps({'Replace': {str(original): str(fixture)}}))
    build('ecmp-optimizer', '.', overlay=overlay)
    return 'supplied' if args.bin_dir else 'documentation-addresses-only'


def prepare(work, args):
    sources = args.cache
    if digest(sources/'image.gz') != KNOWN['sha256'] or digest(sources/'boot.bin') != KNOWN['kernel']:
        raise ValueError('Unverified firmware or kernel')
    shutil.copyfile(sources/'boot.bin', work/'kernel.bin')
    (work/'fresh.img').write_bytes(zlib.decompress((sources/'image.gz').read_bytes(), 31))
    payload = work/'payload'
    payload.mkdir()
    for rel, value in KNOWN['feeds'].items():
        parent, name = rel.rsplit('/', 1)
        dest = payload/'feed'/parent.replace('/', '-')/name
        dest.parent.mkdir(parents=True, exist_ok=True)
        feed = sources/'feed'
        choices = list(feed.glob('*/packages.adb')) if name == 'packages.adb' else [feed/name]
        src = next((p for p in choices if p.is_file() and not p.is_symlink() and digest(p) == value), None)
        if not src:
            raise ValueError(f'Missing or changed cache entry: {rel}')
        if dest.exists():
            raise ValueError(f'Duplicate package {dest}')
        shutil.copyfile(src, dest)
    for script in ['guest.sh', 'topology.sh']:
        shutil.copyfile(FIXTURE/script, payload/script)
    policy = programs(work, payload, args)
    (payload/'tests').write_text(''.join(f'{name}\n' for name in args.tests))
    (payload/'test-filter').write_text(args.run+'\n')
    (payload/'case').write_text(args.case + '\n')
    hashes = {str(p.relative_to(payload)): digest(p) for p in sorted(payload.rglob('*')) if p.is_file()}
    (payload/'checksums').write_text(''.join(f'{value}  {p}\n' for p, value in hashes.items()))
    with tarfile.open(work/'input.tar', 'w', format=tarfile.USTAR_FORMAT) as tar:
        for p in sorted(payload.rglob('*')):
            tar.add(p, arcname=str(p.relative_to(payload)), recursive=False)
    with (work/'results.img').open('wb') as f:
        f.truncate(32 << 20)
    (args.output/'inputs.json').write_text(json.dumps(dict(kernel=KNOWN['kernel'], firmware=KNOWN['sha256'],
                                         case=args.case, build=policy, payload=hashes), indent=2)+'\n')


def boot(work, args):
    hvf = platform.system() == 'Darwin' and platform.machine() == 'arm64' and not args.tcg
    accel = 'hvf' if hvf else 'tcg,thread=single'
    cpu = 'host' if accel == 'hvf' else 'cortex-a72'
    cmd = ['qemu-system-aarch64', '-machine', 'virt,highmem=on,gic-version=3', '-accel', accel, '-cpu', cpu,
           '-m', '512M', '-smp', '2', '-nodefaults', '-display', 'none', '-monitor', 'none',
           '-serial', 'stdio', '-nic', 'none', '-no-reboot', '-kernel', 'kernel.bin', '-append',
           'console=ttyAMA0,115200 root=/dev/vda2 rootwait rootfstype=ext4 rw noinitrd ecmpilot_anchor_lab=1',
           '-drive', 'file=fresh.img,format=raw,if=virtio,snapshot=on',
           '-drive', 'file=input.tar,format=raw,if=virtio,readonly=on',
           '-drive', 'file=results.img,format=raw,if=virtio']
    if not hvf:
        # Functional coverage only: virtual instruction time is not a CPU benchmark.
        cmd += ['-icount', 'shift=0,sleep=on']
    (args.output/'qemu.json').write_text(json.dumps(cmd)+'\n')
    env = dict(PATH=os.environ['PATH'], HOME=str(work), TMPDIR=str(work), LC_ALL='C')
    vm = subprocess.Popen(cmd, cwd=work, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, bufsize=0, env=env)
    buf = b''
    try:
        with (args.output/'serial.log').open('wb') as trace:
            def wait(expr, seconds):
                nonlocal buf
                end = time.monotonic()+seconds
                while time.monotonic() < end:
                    m = re.search(expr, buf)
                    if m:
                        buf = buf[m.end():]
                        return m
                    if select.select([vm.stdout], [], [], .5)[0]:
                        data = os.read(vm.stdout.fileno(), 16384)
                        if not data:
                            raise RuntimeError('QEMU exited early')
                        buf = (buf+data)[-65536:]
                        trace.write(data)
                        trace.flush()
                raise TimeoutError(expr)
            wait(rb'Please press Enter|root@.*?# ', 100)
            vm.stdin.write(b'\r')
            prompt = rb'root@[^\r\n#]+# '
            wait(prompt, 35)
            time.sleep(6)
            for line in [b'umask 077; mkdir /root/ci && cd /root/ci',
                         b'tar xf /dev/vdb && sh guest.sh; sync; poweroff -f']:
                # Discard partial input if a busy console dropped a byte.
                # Submit a command only once, after its full echo arrives.
                for attempt in range(3):
                    vm.stdin.write(b'\x15')
                    time.sleep(.1)
                    buf = b''
                    for ch in line:
                        vm.stdin.write(bytes([ch]))
                        time.sleep(.03)
                    try:
                        wait(re.escape(line), 3)
                        break
                    except TimeoutError:
                        if attempt == 2:
                            raise
                vm.stdin.write(b'\r')
                if line.startswith(b'umask'):
                    wait(prompt, 12)
            while True:
                phase = wait(rb'LAB_STAGE ([a-zA-Z0-9_-]+)\r*\n', 600 if hvf else 1800)[1].decode()
                print(time.strftime('%H:%M:%S'), phase, flush=True)
                if phase == 'exported':
                    break
            vm.wait(timeout=20)
    finally:
        if vm.poll() is None:
            vm.terminate()
            try:
                vm.wait(7)
            except subprocess.TimeoutExpired:
                vm.kill()
                vm.wait()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--cache', required=True, type=Path)
    ap.add_argument('--case', required=True, choices=['unit', 'topology', 'full', 'limits', 'recover', 'silent'])
    ap.add_argument('--tests', nargs='+', default=[])
    ap.add_argument('--run', default='.')
    ap.add_argument('--output', required=True, type=Path)
    ap.add_argument('--bin-dir', type=Path, help='Supply trusted Linux ARM64 binaries instead of compiling the product')
    ap.add_argument('--tcg', action='store_true')
    args = ap.parse_args()
    if args.case == 'unit' and not args.tests:
        ap.error('Select at least one reviewed Linux test program')
    if any(not re.fullmatch(r'[a-zA-Z0-9_-]+\.test', name) for name in args.tests):
        ap.error('Invalid test name')
    if any(c in args.run for c in ('\r', '\n', '\0')):
        ap.error('Invalid test pattern')
    os.umask(0o077)
    args.output.mkdir()
    with tempfile.TemporaryDirectory(prefix='anchor-', dir=args.output.resolve()) as tmp:
        work = Path(tmp)
        prepare(work, args)
        boot(work, args)
        with tarfile.open(work/'results.img', 'r:') as archive:
            for item in archive:
                if item.isdir() and item.name in ('.', './'):
                    continue
                name = item.name.removeprefix('./')
                if not item.isfile() or not re.fullmatch(r'[a-zA-Z0-9_-]+\.(jsonl?|log|txt)', name):
                    raise RuntimeError('Invalid evidence entry')
                with (args.output/name).open('xb') as f:
                    shutil.copyfileobj(archive.extractfile(item), f)
    if (args.output/'exit.txt').read_text().strip() != '0':
        raise RuntimeError('Guest check failed')
    result = summarize(args.output)
    (args.output/'summary.json').write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps(result))


if __name__ == '__main__':
    main()
