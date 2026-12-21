#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Only a disposable hosted Linux runner. Keep both endpoints on loopback.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]]
[[ ! -e /etc/ecmpilot-anchor && ! -e /usr/local/lib/ecmpilot-anchor ]]
umask 077
dir=$(mktemp -d "$RUNNER_TEMP/anchor-release.XXXXXXXX")
PYTHONPATH=tools python3 -B - "$dir" "$RUNNER_TEMP/keys" <<'PY'
from pathlib import Path
import sys
from release import anchor_assets, checksums, sign_server_manifest
dest, keys = map(Path, sys.argv[1:])
anchor_assets(dest, Path("VERSION").read_text().strip(), keys)
checksums(dest, keys)
sign_server_manifest(dest, keys)
PY
cd "$dir"
sha256sum -c SHA256SUMS
usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
manage() { sudo -n bash "$dir/install-anchor.sh" --non-interactive "$@"; }
manage install --allow 127.0.0.1/32 --listen-ip 127.0.0.1 --public-ip 192.0.2.30 --assets "$dir"
trap 'manage uninstall --yes' EXIT
pid() { systemctl show -p MainPID --value "ecmpilot-anchor@$1.service"; }
anchor=$(pid anchor)
check=$(pid check)
[[ $anchor -gt 0 && $check -gt 0 && $anchor != "$check" ]]
manage update --assets "$dir"
[[ $anchor == "$(pid anchor)" && $check == "$(pid check)" ]]
printf '\nchanged\n' >> SHA256SUMS
if manage update --assets "$dir"; then exit 1; fi
[[ $anchor == "$(pid anchor)" && $check == "$(pid check)" ]]
manage uninstall --yes --instance check
manage status --instance anchor
[[ $anchor == "$(pid anchor)" ]]
manage uninstall --yes --instance anchor
trap - EXIT
[[ ! -e /usr/local/lib/ecmpilot-anchor/check && ! -e /usr/local/lib/ecmpilot-anchor/anchor ]]
