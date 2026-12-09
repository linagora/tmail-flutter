#!/usr/bin/env bash
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck source=scripts/drive-integration-test/drive-reset.sh
source "$here/drive-reset.sh"

run_id="${1:-}"
if [[ $# != 1 || ! "$run_id" =~ ^[0-9]+$ ]]; then
  printf '%s\n' 'Usage: bash drive-verify.sh <numeric-run-id>' >&2
  exit 2
fi
drive_session
folder_listing() {
  local folder result
  folder="$(drive_folder "$1")" || { printf 'Unable to find %s.\n' "$1" >&2; return 1; }
  result="$(drive_entries "$folder")" || return 1
  jq -ce 'if .next == null then .items else error("Cozy listing exceeded one page") end' <<< "$result"
}
mail="$(folder_listing /Downloads/Mail)"
organize="$(folder_listing '/IT Organize')"

jq -en --arg id "$run_id" --argjson mail "$mail" --argjson organize "$organize" '
  def names: map(select(.type == "file") | .name);
  ($mail | names) as $downloads |
  ($organize | names) as $moved |
  ("one-" + $id + ".txt") as $one |
  if ($moved | map(select(. == $one)) | length) != 1 or ($downloads | index($one)) != null then
    error("Expected the single-save file only in IT Organize")
  elif any(["a", "b", "c"][]; . as $letter |
    ($letter + "-" + $id + ".") as $prefix |
    ($downloads | map(select(startswith($prefix) and length > ($prefix | length))) | length) != 1
  ) then error("Expected one copy of each Save All file in Downloads/Mail")
  elif any(($mail + $organize)[].name; contains(" (1)")) then
    error("Found a duplicate-name suffix in a Drive test folder")
  else true end
' >/dev/null
printf 'Drive files verified for run %s.\n' "$run_id"
