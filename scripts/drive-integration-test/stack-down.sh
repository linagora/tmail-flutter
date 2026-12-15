#!/usr/bin/env bash
set -euo pipefail

[[ -n "${IT_WORK:-}" && -d "$IT_WORK" ]] || exit 0
work="$(cd "$IT_WORK" && pwd -P)"
state="$work/.it-state"
[[ -f "$state" && ! -L "$state" ]] || exit 0
read_state() { sed -n "s/^$1=//p" "$state" | tail -n 1; }
owner="$(read_state owner)"
[[ "${IT_RUN_OWNER:-$owner}" == "$owner" ]] || exit 0
[[ "$work" != / && "$(read_state work)" == "$work" && "$owner" =~ ^[0-9a-f]{16}$ ]] || exit 0
cd /

remove_labelled() {
  local resource="$1" ids id result=0
  local filter=(--filter label=tmail.it=drive --filter "label=tmail.it.run=$owner")
  if [[ "$resource" == container ]]; then
    ids="$(docker ps -aq "${filter[@]}")" || return 1
    for id in $ids; do docker rm -fv "$id" >/dev/null || result=1; done
  else
    ids="$(docker network ls -q "${filter[@]}")" || return 1
    for id in $ids; do docker network rm "$id" >/dev/null || result=1; done
  fi
  return "$result"
}

compose_down() (
  local module="$1" project="tmail_drive_${owner}_$1" ids id working_dir volumes names name label present=
  cd "$work/stack/$module" || return 1
  local compose=(docker compose --progress quiet --env-file ../.env -f docker-compose.yml -p "$project")
  ids="$(docker ps -aq --filter "label=com.docker.compose.project=$project")" || return 1
  for id in $ids; do
    working_dir="$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$id")" ||
      return 1
    [[ "$working_dir" == "$PWD" ]] || return 1
  done
  # Compose down -v also considers explicit volume names in the model.
  volumes="$("${compose[@]}" config --format json |
    jq -r '.volumes // {} | .[] | select(.external != true) | .name')" || return 1
  names="$(docker volume ls --format '{{.Name}}')" || return 1
  while IFS= read -r name; do
    [[ -n "$name" ]] || continue
    if grep -Fxq -- "$name" <<< "$names"; then
      present=1
      label="$(docker volume inspect --format '{{index .Labels "com.docker.compose.project"}}' "$name")" ||
        return 1
      [[ "$label" == "$project" ]] || return 1
    fi
  done <<< "$volumes"
  [[ -n "$ids" || -n "$present" ]] || return 0 # the module never started
  "${compose[@]}" down -v --remove-orphans
)

result=0
daemon="$(read_state docker_daemon)"
if [[ -n "$daemon" ]]; then
  if [[ "$(docker info --format '{{.ID}}')" != "$daemon" ]]; then
    printf '%s\n' "Docker cleanup requires the daemon used for setup. State retained in $work." >&2
    exit 1
  fi
  remove_labelled container || result=1
  for module in tmail_app cozy_stack twake_auth twake_db; do
    compose_down "$module" || result=1
  done
  remove_labelled network || result=1
fi

if [[ "$(read_state emulator_started)" == 1 && "$(read_state emulator_done)" != 1 ]]; then
  result=1
fi
if (( result )); then
  printf '%s\n' "Drive IT cleanup is incomplete. State retained in $work." >&2
  exit 1
fi
# The node build container runs as root: on Linux its files need a chown before rm.
if [[ "$(uname -s)" == Linux ]]; then
  docker run --rm -v "$work:/w" node:24 chown -R "$(id -u):$(id -g)" /w >/dev/null 2>&1 || true
fi
rm -rf -- "$work"
