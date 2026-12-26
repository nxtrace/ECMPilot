#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# A fresh runner pulls both platforms. No foreign binary needs to be run.
set -euo pipefail
ref="$IMAGE:$GITHUB_REF_NAME"
index="$RUNNER_TEMP/index.json"
docker buildx imagetools inspect "$ref" | tee "$RUNNER_TEMP/manifest.txt"
index_digest=$(awk '$1 == "Digest:" {print $2; exit}' "$RUNNER_TEMP/manifest.txt")
[[ "$index_digest" =~ ^sha256:[0-9a-f]{64}$ ]]
docker buildx imagetools inspect --raw "$IMAGE@$index_digest" > "$index"
jq -e '[.manifests[].platform | .os + "/" + .architecture] | sort == ["linux/amd64","linux/arm64"]' "$index"
for arch in amd64 arm64; do
  digest=$(jq -er --arg arch "$arch" '.manifests[] | select(.platform.architecture == $arch) | .digest' "$index")
  [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]
  platform="linux/$arch"
  target="$IMAGE@$digest"
  docker pull --platform "$platform" "$target"
  docker image inspect "$target" | jq -e --arg arch "$arch" --arg revision "$GITHUB_SHA" --arg tag "$GITHUB_REF_NAME" '
    .[0] | .Architecture == $arch and .Os == "linux" and
    .Config.User == "65532:65532" and
    .Config.Entrypoint == ["/usr/local/bin/ecmpilot-anchor"] and
    .Config.Labels["org.opencontainers.image.source"] == "https://github.com/nxtrace/ECMPilot" and
    .Config.Labels["org.opencontainers.image.revision"] == $revision and
    .Config.Labels["org.opencontainers.image.version"] == $tag'
  id=$(docker create --platform "$platform" "$target" -version)
  docker cp "$id:/usr/local/bin/ecmpilot-anchor" "$RUNNER_TEMP/pulled-$arch"
  docker rm "$id"
  cmp "$RUNNER_TEMP/pulled-$arch" "$RUNNER_TEMP/anchor-$arch/ecmpilot-anchor"
  sha256sum "$RUNNER_TEMP/pulled-$arch"
  if [[ "$arch" == amd64 ]]; then
    test "$(docker run --rm --network none --cap-drop ALL --read-only --security-opt no-new-privileges:true "$target" -version)" = 'ECMPilot Anchor 1.5.0'
  fi
done
