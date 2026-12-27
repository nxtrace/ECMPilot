# Build from source

[简体中文](zh/build.md) · [Licenses and source](../NOTICE.md) · [Install](install.md)

Use a separate Linux build host. The reference tools are Go 1.27.5, Node.js 24 with npm 11, Python 3.12, Git, OpenSSL 3 and GNU tar. Install a C toolchain, CMake, Meson, Ninja, pkg-config, OpenSSL and zlib headers, curl, zstd and fakeroot. The CI job lists Ubuntu package names. The Go modules target Go 1.23 or newer, use the standard library and resolve the shared management code locally.

Use a clean checkout of the release tag or unpack the matching `ECMPilot-v1.6.0-source.tar.gz` after verifying its signed checksum. Work from the project root. Use a new directory outside the checkout for keys.

```sh
set -eu
umask 077
work=$(mktemp -d)
tools/host-tools.sh "$work/host"
export PATH="$work/host:$PATH"
export GOTOOLCHAIN=local GOWORK=off CGO_ENABLED=0
go -C packages/ecmp-optimizer test ./...
go -C packages/luci-app-ecmp-optimizer/rpc test ./...
(
    cd packages/luci-app-ecmp-optimizer-next
    npm ci --ignore-scripts --no-audit --no-fund
    npm run build
)
tools/make-keys.sh "$work/keys"
python3 tools/build.py --keys "$work/keys" --out "$work/packages"
(
    cd "$work/packages/x86_64"
    usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
    sha256sum -c SHA256SUMS
    apk --no-network --keys-dir "$PWD" --repositories-file /dev/null verify ./*.apk
)
```

`tools/host-tools.sh` verifies the archive hashes of apk-tools 3.0.5 and usign before building them. For disconnected builds, place the two named archives in `$work/host` beforehand. The full release source includes exact npm registry distributions under `vendor/npm`. The native esbuild executable for the build host is a separate tool. To populate an offline npm cache, use the lockfile to verify all distributions, including that executable's platform package, and run `npm ci` with a prefilled cache and `--offline`. The ordinary commands above use the public registries.

For a standalone service, omit the Node.js steps and add `--core-only` to `tools/build.py`. The options `--format ipk` and `--format apk` limit output. The default architecture is `x86_64`. Use `--arch all` on both build and release commands for x86_64 and the four [experimental ARM64 kits](compatibility.md). Use a fresh output directory per build. Non-root APK builds need fakeroot to set package ownership.

## Distribution

From a clean Git checkout containing exactly the source to publish, build both formats and run the following in the same shell.

```sh
python3 tools/release.py --packages "$work/packages" --keys "$work/keys" --out "$work/release"
(
    cd "$work/release"
    usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
    openssl dgst -sha256 -verify ecmpilot.rsa.pub -signature SHA256SUMS.rsa.sig SHA256SUMS
    sha256sum -c SHA256SUMS
    sha256sum ecmpilot.pub ecmpilot.rsa.pub
)
```

The release tool also builds both Linux Anchor binaries and archives. The installer pins the RSA public key digest for this release. Both usign and OpenSSL verify the same manifest. A [separate workflow](../.github/workflows/anchor-image.yml) packages the verified executables into a multi-platform image.

Signed router kits include the automatic upgrade script and the historical key fingerprints in `packaging/rollback-keys`. After publication, `node tools/docs/release.mjs` verifies the release manifest and installers and appends the new fingerprint. Commit the file with the website metadata. Retain old entries for routers that skip releases.

The source archive uses Git-tracked names. The release tool verifies each npm archive against `package-lock.json`. To reuse the verified npm archives, pass `--npm-cache /path/to/vendor/npm`. Keep private keys separate, never in packages, the checkout, CI artifacts or logs. A local build uses your key. Check the public-key fingerprint through an authenticated channel before installing.

All Go builds remove local paths and VCS stamps. The default package timestamp is 1767225600. Retain the same tool versions, source and `SOURCE_DATE_EPOCH` when comparing builds. Different keys change signatures, public keys and signed archives. Compare IPK bytes and the unsigned content identity printed by `apk adbdump` on verified APKs, or compare the unpacked files.

The [workflow](../.github/workflows/ci.yml) checks pushes and pull requests. Full kit tags must match `VERSION`. The [LuCI 1.0.0-r2 update](development/changes.md) uses the separate `luci-v1.0.0-r2` tag and replaces only the original dashboard package. The job creates new signing keys per run and publishes only the public material to a draft. Verify the fingerprint, source, checksums, packages and release notes before manual publication. Every release requires a fresh trust check.
