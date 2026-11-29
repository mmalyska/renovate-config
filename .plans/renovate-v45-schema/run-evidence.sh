#!/usr/bin/env bash
# Read-only: prints one part of a Renovate run log. Writes nothing outside a temporary directory.
#
#   bash run-evidence.sh <owner/repo> <run id> globals   # the engine's environment config
#   bash run-evidence.sh <owner/repo> <run id> warnings  # engine version and targeted diagnostics
#   bash run-evidence.sh <owner/repo> <run id> deps      # one sorted line per extracted dependency
#
# deps columns: manager, file, depName, currentValue, currentDigest, skipReason, updates (type@branch).
# The run must have used LOG_LEVEL=debug. Exit 1 means the block was not found: that is NOT RUN, not PASS.
set -euo pipefail

repo=${1:?owner/repo}
run=${2:?run id}
mode=${3:?globals, warnings or deps}

tmp=$(mktemp -d)
trap 'rm -f "$tmp/log" "$tmp/block"; rmdir "$tmp"' EXIT

# Strip colour codes and the "job<TAB>step<TAB>timestamp " prefix of `gh run view --log`.
gh run view "$run" --repo "$repo" --log |
  sed -E 's/(\x1b|\^\[)\[[0-9;]*m//g; s/^[^\t]*\t[^\t]*\t[^ ]* ?//' >"$tmp/log"

# The lines that follow the first log message matching $1, up to the next log message.
block() {
  awk -v start="$1" '
    f && /(TRACE|DEBUG| INFO| WARN|ERROR|FATAL):/ { exit }
    f { print }
    !f && $0 ~ start { f = 1 }
  ' "$tmp/log" >"$tmp/block"
  [ -s "$tmp/block" ] || { echo "block not found: $1" >&2; exit 1; }
}

case $mode in
globals)
  block 'DEBUG: Env config'
  grep -v '"token"' "$tmp/block"
  ;;
warnings)
  grep -q 'Repository finished' "$tmp/log" || { echo "run did not finish a repository" >&2; exit 1; }
  grep -m1 '"renovateVersion"' "$tmp/log"
  echo "global-option warnings: $(grep -c 'is a global option reserved only' "$tmp/log" || true)"
  echo "config validation failures: $(grep -c 'Config validation failed' "$tmp/log" || true)"
  ;;
deps)
  block 'DEBUG: packageFiles with updates'
  { echo '{'; cat "$tmp/block"; echo '}'; } |
    jq -r '
      .config | to_entries[] | .key as $manager | .value[] | .packageFile as $file | .deps[]
      | [ $manager, $file, (.depName // ""), (.currentValue // ""), (.currentDigest // ""), (.skipReason // ""),
          ([.updates[]? | "\(.updateType)@\(.branchName)"] | sort | join(",")) ]
      | @tsv' |
    LC_ALL=C sort
  ;;
*)
  echo "unknown mode: $mode" >&2
  exit 2
  ;;
esac
