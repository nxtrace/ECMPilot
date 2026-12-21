#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Prepare scratch contexts from verified release bytes. Never run a downloaded script.
set -euo pipefail
test "$GITHUB_REPOSITORY" = nxtrace/ECMPilot
test "$GITHUB_REF" = refs/tags/v1.1.0
test "$(cat VERSION)" = 1.1.0
test "$(git rev-parse HEAD)" = "$GITHUB_SHA"
[[ "$RELEASE_RUN_ID" =~ ^[1-9][0-9]*$ && "$RSA_SHA256" =~ ^[0-9a-f]{64}$ ]]
gh api "repos/$GITHUB_REPOSITORY/actions/runs/$RELEASE_RUN_ID" |
  jq -e --arg repo "$GITHUB_REPOSITORY" --arg sha "$GITHUB_SHA" --arg tag "$GITHUB_REF_NAME" '
    .repository.full_name == $repo and .head_repository.full_name == $repo and
    .event == "push" and .name == "Build and verify" and .path == ".github/workflows/ci.yml" and
    .head_branch == $tag and .head_sha == $sha and .status == "completed" and .conclusion == "success"'
release="$RUNNER_TEMP/signed-packages"
mkdir -m 700 "$release"
gh run download "$RELEASE_RUN_ID" -R "$GITHUB_REPOSITORY" -n packages -D "$release"
unset GH_TOKEN
(
  cd "$release"
  echo "$RSA_SHA256  ecmpilot.rsa.pub" | sha256sum -c -
  openssl dgst -sha256 -verify ecmpilot.rsa.pub -signature SHA256SUMS.rsa.sig SHA256SUMS
  sha256sum --strict --quiet -c SHA256SUMS
)
for arch in amd64 arm64; do
  kit="ECMPilot-Anchor-$GITHUB_REF_NAME-linux-$arch"
  raw="ecmpilot-anchor-$GITHUB_REF_NAME-linux-$arch"
  # sha256sum -c alone cannot reject an extra unsigned artifact.
  for f in "$raw" "$kit.tar.gz"; do
    (cd "$release"; sha256sum "$f") | grep -Fxf - "$release/SHA256SUMS"
  done
  context="$RUNNER_TEMP/anchor-$arch"
  mkdir "$context"
  install -m 755 "$release/$raw" "$context/ecmpilot-anchor"
  tar -xOzf "$release/$kit.tar.gz" "./$kit/ecmpilot-anchor" | cmp - "$context/ecmpilot-anchor"
  for f in Dockerfile .dockerignore compose.image.yaml LICENSE Go-LICENSE Go-PATENTS NOTICE.md; do
    tar -xOzf "$release/$kit.tar.gz" "./$kit/$f" > "$context/$f"
    case "$f" in
      Dockerfile|.dockerignore|compose.image.yaml) cmp "packaging/anchor/$f" "$context/$f" ;;
      Go-*) cmp "licenses/$f" "$context/$f" ;;
      *) cmp "$f" "$context/$f" ;;
    esac
  done
  machine=X86-64
  if [[ "$arch" == arm64 ]]; then machine=AArch64; fi
  readelf -h "$context/ecmpilot-anchor" | grep -F "$machine"
  readelf -l "$context/ecmpilot-anchor" > "$RUNNER_TEMP/$arch.segments"
  if grep -E 'INTERP|DYNAMIC' "$RUNNER_TEMP/$arch.segments"; then exit 1; fi
done
ANCHOR_ALLOW=127.0.0.1/32 docker compose -f packaging/anchor/compose.image.yaml config --quiet
