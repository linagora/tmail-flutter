#!/usr/bin/env bash
# CI head start: fetches the stack images and builds Drive while Gradle builds the test APKs.
# Best effort: stack-up.sh fetches whatever is missing. It does not register in the cache,
# so it never clears what it fetched.
set -euo pipefail
set +x
umask 077
die() { printf '%s\n' "$*" >&2; exit 1; }
here="$(cd "$(dirname "$0")" && pwd -P)"
source "$here/cache.sh"
IT_WORK="$(mktemp -d)"
export IT_WORK
trap 'rm -rf -- "$IT_WORK"' EXIT

stack="$IT_WORK/stack"
cp -R -- "$(cache_clone workplace-docker "$WORKPLACE_DOCKER_REPO" "$WORKPLACE_DOCKER_SHA")" "$stack"
git -C "$stack" apply "$here/stack.patch"
write_stack_env "$here/stack.env.template" "$stack/.env"
# One `docker pull` argument line per image; a service pinned to a platform is pulled for it.
pulls=(nginx:alpine python:3.12-alpine node:24)
for module in "${STACK_MODULES[@]}"; do
  model="$(cd "$stack/$module" &&
    docker compose --env-file ../.env -f docker-compose.yml config --format json)"
  while IFS= read -r pull; do
    pulls+=("$pull")
  done < <(jq -r --arg unused "$UNUSED_SERVICES" \
    '.services | to_entries[] | select(.key | IN($unused | split(" ")[]) | not)
      | .value | (if .platform then "--platform=" + .platform + " " else "" end) + .image' <<< "$model")
done
printf '%s\n' "${pulls[@]}" | sort -u | xargs -L 1 -P 4 docker pull -q &
pull_pid=$!
cache_app_build drive "$DRIVE_REPO" "$DRIVE_SHA" "${IT_RUN_OWNER:-prefetch}" > /dev/null
wait "$pull_pid"
printf 'Prefetch took %ss.\n' "$SECONDS"
