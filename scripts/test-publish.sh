#!/usr/bin/env bash
set -euo pipefail
script=$(realpath "${1:-scripts/publish-preview.sh}")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir bin
export PATH="$work/bin:$PATH" GITHUB_REPOSITORY=example/repo GITHUB_SHA=123
export LOG="$work/calls"
printf 'source fixture' > hash-infinity-v2.1.1-keyfix-source.zip
export HASH=$(git hash-object hash-infinity-v2.1.1-keyfix-source.zip)
cat > bin/gh <<'MOCK'
#!/usr/bin/env bash
case "$1 $2" in
  'api repos/example/repo/releases/tags/v2.1.1-preview')
    case "$SCENARIO" in
      new) echo 'gh: Not Found (HTTP 404)' >&2; exit 1;;
      denied) echo 'gh: Forbidden (HTTP 403)' >&2; exit 1;;
      missing) echo hash-infinity-v2.1.1.apk;;
      *) printf '%s\n' hash-infinity-v2.1.1.apk hash-infinity-v2.1.1-keyfix-source.zip;;
    esac;;
  'api repos/example/repo/git/trees/v2.1.1-preview')
    if [[ "$SCENARIO" == changed ]]; then echo different; elif [[ "$SCENARIO" == lookupfail ]]; then exit 1; else echo "$HASH"; fi;;
  'release create') echo create >> "$LOG";;
  *) echo 'Unexpected command' >&2; exit 99;;
esac
MOCK
chmod +x bin/gh
for case in new same changed missing denied lookupfail; do
  export SCENARIO=$case
  : > "$LOG"
  status=0
  bash "$script" > output 2>&1 || status=$?
  case "$case" in
    new) [[ "$status" == 0 && $(cat "$LOG") == create ]];;
    same) [[ "$status" == 0 && ! -s "$LOG" ]];;
    *) [[ "$status" != 0 && ! -s "$LOG" ]];;
esac
  echo "PASS: $case"
done
