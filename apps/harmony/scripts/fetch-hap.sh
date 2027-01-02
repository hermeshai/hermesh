#!/usr/bin/env bash
# Fetches the newest dev HAP that harmony-beta.yml built for a pushed commit, to the desktop by default:
#   apps/harmony/scripts/fetch-hap.sh [branch] [dest-dir]
#
# Waits for a build that is still queued or running, so it can follow `git push` directly, and keeps the commit in the
# file name: <dest-dir>/Hermesh-harmony-arm64-unsigned-<sha>.hap
# Needs `gh` logged in to the repository the branch is pushed to. That is the one gh picks for this clone: when there
# is more than one remote, an `upstream` say, name the fork once with `gh repo set-default`.
set -euo pipefail

cd "$(dirname "$0")/../../.."
BRANCH="${1:-$(git rev-parse --abbrev-ref HEAD)}"
DEST="${2:-$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")}"

# GitHub registers a push's run a few seconds after the push: wait for the run of the commit now on the remote.
PUSHED="$(git rev-parse -q --verify "$BRANCH@{u}" 2>/dev/null || true)"
for _ in 1 2 3 4 5 6; do
  read -r RUN_ID RUN_SHA RUN_URL <<< "$(gh run list --workflow harmony-beta.yml --branch "$BRANCH" --event push --limit 1 \
    --json databaseId,headSha,url --jq '.[0] | [.databaseId, .headSha, .url] | @tsv')"
  if [ -n "$RUN_ID" ] && { [ -z "$PUSHED" ] || [ "$RUN_SHA" = "$PUSHED" ]; }; then
    break
  fi
  sleep 5
done
if [ -z "$RUN_ID" ]; then
  echo "error: no harmony-beta push run on $BRANCH: push a change under apps/harmony/ first; on a fork, enable Actions once on its Actions page" >&2
  exit 1
fi
if [ -n "$PUSHED" ] && [ "$RUN_SHA" != "$PUSHED" ]; then
  echo "› no run for pushed commit ${PUSHED:0:12}; taking the newest build, of ${RUN_SHA:0:12}" >&2
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "› waiting for harmony-beta run $RUN_ID (commit ${RUN_SHA:0:12}): $RUN_URL"
if ! gh run watch "$RUN_ID" --exit-status --interval 15 > "$TMP/watch.log"; then
  tail -n 30 "$TMP/watch.log"
  echo "error: run $RUN_ID did not succeed: $RUN_URL" >&2
  exit 1
fi

mkdir -p "$DEST"
gh run download "$RUN_ID" --dir "$TMP"
for file in "$TMP"/*/*; do
  [ -f "$file" ] || continue
  out="$DEST/$(basename "${file%.*}")-${RUN_SHA:0:12}.${file##*.}"
  mv -f "$file" "$out"
  echo "› $out"
done
