#!/usr/bin/env bash
set -euo pipefail
set +x

drive_session() {
  : "${IT_WORK:?Set IT_WORK to the Drive IT scratch directory}"
  local cozy
  cozy="$(sed -n 's/^cozy=//p' "$IT_WORK/.it-state" | tail -n 1)"
  [[ "$cozy" =~ ^[0-9a-f]{64}$ ]] || { printf '%s\n' 'No Cozy container recorded.' >&2; return 1; }
  drive_ca="$IT_WORK/stack/twake_auth/traefik/ssl/root-ca.crt"
  drive_host=user1.localtest.me
  drive_url="https://$drive_host"
  drive_token="$(docker exec "$cozy" cozy-stack instances token-cli "$drive_host" io.cozy.files 2>/dev/null |
    tail -n 1)"
  [[ "$drive_token" =~ ^[A-Za-z0-9._~-]+$ ]] || { printf '%s\n' 'No Cozy file token returned.' >&2; return 1; }
}

drive_api() {
  printf 'Authorization: Bearer %s\n' "$drive_token" |
    curl -q --header @- --header 'Accept: application/vnd.api+json' --noproxy '*' \
      --cacert "$drive_ca" --resolve "$drive_host:443:127.0.0.1" --max-time 30 "$@"
}

drive_folder() {
  local path="$1" response status
  response="$(drive_api -sS -w '\n%{http_code}' --get --data-urlencode "Path=$path" "$drive_url/files/metadata")" ||
    return 1
  status="${response##*$'\n'}"
  case "$status" in
    200) jq -er '.data.id | select(type == "string" and length > 0) | @uri' <<< "${response%$'\n'*}" ;;
    404) return 4 ;;
    *) printf 'Cozy folder lookup failed for %s (HTTP %s).\n' "$path" "$status" >&2; return 1 ;;
  esac
}

drive_entries() {
  local folder="$1"
  drive_api -fsS "$drive_url/files/$folder?page%5Blimit%5D=500" |
    jq -ce '
      .data.relationships.contents.data as $contents |
      if (.data.relationships.contents | type) != "object" then error("Missing Cozy folder contents")
      elif ($contents != null and ($contents | type) != "array") then error("Invalid Cozy folder contents") else
        (.included // [] | INDEX(.id)) as $docs |
        {next: (.links.next // null), items: [
          ($contents // [])[] | $docs[.id] // error("Missing Cozy file entry") |
          {id, name: .attributes.name, type: .attributes.type}
        ]}
      end
    '
}

reset_folder() {
  local path="$1" folder entries files file status previous=
  if folder="$(drive_folder "$path")"; then
    while :; do
      entries="$(drive_entries "$folder")"
      files="$(jq -r '.items[] | select(.type == "file") | .id | @uri' <<< "$entries")"
      if [[ -z "$files" ]]; then
        jq -e '.next == null' <<< "$entries" >/dev/null ||
          { printf 'Unable to reach all files in %s.\n' "$path" >&2; return 1; }
        return 0
      fi
      if [[ "$files" == "$previous" ]]; then
        printf 'Trashing files in %s made no progress.\n' "$path" >&2
        return 1
      fi
      previous="$files"
      while IFS= read -r file; do
        drive_api -fsS -X DELETE "$drive_url/files/$file" >/dev/null
      done <<< "$files"
    done
  else
    status=$?
    [[ "$path" == /Downloads/Mail && "$status" == 4 ]] ||
      { printf 'Unable to reset %s.\n' "$path" >&2; return 1; }
  fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  drive_session
  reset_folder /Downloads/Mail
  reset_folder '/IT Organize'
  drive_api -fsS -X DELETE "$drive_url/files/trash" >/dev/null
fi
