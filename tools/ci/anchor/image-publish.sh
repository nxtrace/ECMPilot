#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
ref="$IMAGE:$GITHUB_REF_NAME"
context="$RUNNER_TEMP/anchor-multi"
mkdir "$context"
for arch in amd64 arm64; do
  mkdir "$context/$arch"
  install -m 755 "$RUNNER_TEMP/anchor-$arch/ecmpilot-anchor" "$context/$arch/"
done
for f in LICENSE Go-LICENSE Go-PATENTS NOTICE.md; do
  install -m 644 "$RUNNER_TEMP/anchor-amd64/$f" "$context/"
done
# The single-architecture Dockerfile also works without buildx. Change only
# the COPY source in this isolated context, which contains no credentials.
sed 's|^COPY ecmpilot-anchor |ARG TARGETARCH\
COPY ${TARGETARCH}/ecmpilot-anchor |' "$RUNNER_TEMP/anchor-amd64/Dockerfile" > "$context/Dockerfile"
grep -Fx 'COPY ${TARGETARCH}/ecmpilot-anchor /usr/local/bin/ecmpilot-anchor' "$context/Dockerfile"

# Upload content by digest first. A failed run can resume without replacing
# an existing version tag, and a new GHCR package needs no staging tags.
docker buildx create --name anchor-publish --driver docker-container --use
docker buildx build --platform linux/amd64,linux/arm64 --network none \
  --provenance=false --sbom=false --metadata-file "$RUNNER_TEMP/build.json" \
  --label "org.opencontainers.image.source=$GITHUB_SERVER_URL/$GITHUB_REPOSITORY" \
  --label "org.opencontainers.image.revision=$GITHUB_SHA" \
  --label "org.opencontainers.image.version=$GITHUB_REF_NAME" \
  --label org.opencontainers.image.licenses=GPL-3.0-only \
  --output "type=image,name=$IMAGE,push-by-digest=true,name-canonical=true,push=true" "$context"
digest=$(jq -er '."containerimage.digest"' "$RUNNER_TEMP/build.json")
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]
docker buildx imagetools inspect --raw "$IMAGE@$digest" > "$RUNNER_TEMP/candidate.json"
jq -e '[.manifests[].platform | .os + "/" + .architecture] | sort == ["linux/amd64","linux/arm64"]' "$RUNNER_TEMP/candidate.json"
if docker buildx imagetools inspect "$ref" > /dev/null 2>"$RUNNER_TEMP/lookup.err"; then
  echo "$ref already exists. Leaving it unchanged for the pull check."
else
  cat "$RUNNER_TEMP/lookup.err"
  grep -Eiq '(: not found$|manifest unknown|404 Not Found)' "$RUNNER_TEMP/lookup.err"
  docker buildx imagetools create --tag "$ref" "$IMAGE@$digest"
fi
