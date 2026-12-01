#!/usr/bin/env bash
set -euo pipefail
: "${GITHUB_REPOSITORY:?}" "${GITHUB_SHA:?}"
tag=v2.1.1-preview
apk=hash-infinity-v2.1.1.apk
source=hash-infinity-v2.1.1-keyfix-source.zip
err=$(mktemp)
trap 'rm -f "$err"' EXIT
if assets=$(gh api "repos/$GITHUB_REPOSITORY/releases/tags/$tag" --jq '.assets[].name' 2>"$err"); then
  published=$(gh api "repos/$GITHUB_REPOSITORY/git/trees/$tag" --jq ".tree[] | select(.path == \"$source\") | .sha")
  current=$(git hash-object "$source")
  if [[ "$published" != "$current" ]]; then
    echo '::error::Source changed under an existing release tag. Bump the version before publishing.' >&2
    exit 1
  fi
  for asset in "$apk" "$source"; do
    if ! grep -Fxq -- "$asset" <<< "$assets"; then
      echo "::error::Existing release is missing $asset; inspect it before retrying." >&2
      exit 1
    fi
  done
  echo 'Existing release has the same source and both assets; preserving published files. Bump the version to publish a rebuilt APK.'
  exit 0
fi
if ! grep -Eq '\(HTTP 404\)' "$err"; then
  cat "$err" >&2
  echo '::error::Could not verify release status; refusing to publish.' >&2
  exit 1
fi
gh release create "$tag" "$apk" "$source" --target "$GITHUB_SHA" --prerelease --title 'Hash Infinity v2.1.1 preview' --notes 'Gemini API key format fix. Android preview uses a debug signature. Back up workspace data before replacing a differently signed preview. Web app: https://ad67rizz.github.io/hash-infinity/'
