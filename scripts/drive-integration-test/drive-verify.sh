#!/usr/bin/env bash
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck source=scripts/drive-integration-test/drive-reset.sh
source "$here/drive-reset.sh"

# Each expect line is DRIVE_IT_EXPECT|<folder path>|<exact file name>|<count>.
require=0
if [[ "${1:-}" == --require ]]; then require=1; shift; fi
expect_file="${1:-}"
if [[ $# != 1 || ! -f "$expect_file" ]]; then
  printf '%s\n' 'Usage: bash drive-verify.sh [--require] <expect-file>' >&2
  exit 2
fi
expected_total="$(awk -F '|' '
  $1 == "DRIVE_IT_EXPECT_TOTAL" {
    if (NF != 2 || $2 !~ /^[0-9]+$/) exit 1
    total += $2
    found = 1
  }
  END { if (found) print total }
' "$expect_file")" || { printf 'Unable to read DRIVE_IT_EXPECT_TOTAL lines.\n' >&2; exit 1; }
if [[ "$require" == 1 && -z "$expected_total" ]]; then
  printf 'No DRIVE_IT_EXPECT_TOTAL line was logged.\n' >&2
  exit 1
fi
drive_session
folder_names() {
  local folder result
  folder="$(drive_folder "$1")" || { printf 'Unable to find %s.\n' "$1" >&2; return 1; }
  result="$(drive_entries "$folder")" || return 1
  jq -ce 'if .next == null then [.items[] | select(.type == "file") | .name] else error("Cozy listing exceeded one page") end' <<< "$result"
}
checked=0
while IFS='|' read -r _ folder name count; do
  [[ -n "$folder" ]] || continue
  actual="$(folder_names "$folder" | jq --arg n "$name" '[.[] | select(. == $n)] | length')"
  [[ "$actual" == "$count" ]] || {
    printf 'Expected %s x %s in %s, found %s.\n' "$count" "$name" "$folder" "$actual" >&2
    exit 1
  }
  checked=$((checked + 1))
done < <(grep '^DRIVE_IT_EXPECT|' "$expect_file" | sort -u)
if [[ -n "$expected_total" && "$checked" != "$expected_total" ]]; then
  printf 'Drive expectation count mismatch: checked %s unique DRIVE_IT_EXPECT lines, but DRIVE_IT_EXPECT_TOTAL lines sum to %s.\n' \
    "$checked" "$expected_total" >&2
  exit 1
fi
# A duplicate-name suffix means Drive saved a second copy.
for folder in /Downloads/Mail '/IT Organize'; do
  # A target that saves nothing never creates the folder; one that must save has to find it.
  names="$(folder_names "$folder")" || { [[ "$require" == 1 ]] && exit 1; continue; }
  if jq -e 'any(.[]; contains(" (1)"))' <<< "$names" >/dev/null; then
    printf 'Found a duplicate-name suffix in %s.\n' "$folder" >&2
    exit 1
  fi
done
if [[ "$require" == 1 && "$checked" == 0 ]]; then
  printf 'No DRIVE_IT_EXPECT line was logged.\n' >&2
  exit 1
fi
printf 'Drive files verified (%s expectations).\n' "$checked"
