#!/usr/bin/env bash
# Download cache shared by the Drive IT scripts (source it; needs `die` and Bash 4+).
# Stateless resources (git clones, Drive/Mail builds) are fetched once and kept while any run is
# registered. The last run to leave clears them, pass or fail; IT_CACHE_KEEP=1 keeps them for a dev loop.
IT_CACHE="${IT_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/tmail-drive-it}"

cache_lock() {
  mkdir -p -- "$IT_CACHE"
  until mkdir "$IT_CACHE/.lock" 2>/dev/null; do
    cache_reclaim_dead_lock
    sleep 2
  done
  printf '%s\n' "$$" > "$IT_CACHE/.lock/pid"
}

# A lock stays while its holder lives; a cancelled run leaves a dead holder's lock to the next caller at once.
cache_reclaim_dead_lock() {
  local holder
  holder="$(cat "$IT_CACHE/.lock/pid" 2>/dev/null)" || holder=
  if [[ -n "$holder" ]]; then
    kill -0 "$holder" 2>/dev/null || rm -rf -- "$IT_CACHE/.lock"
  else  # the holder may still be writing its pid; only a lock without one for a minute is abandoned
    find "$IT_CACHE/.lock" -maxdepth 0 -mmin +1 -exec rm -rf {} + 2>/dev/null || true
  fi
}

# Only the holder removes the lock; a lock reclaimed by another runner is not ours to delete.
cache_unlock() {
  [[ "$(cat "$IT_CACHE/.lock/pid" 2>/dev/null)" == "$$" ]] && rm -rf -- "$IT_CACHE/.lock" 2>/dev/null
  return 0
}

cache_die() { cache_unlock; die "$@"; }

# Marks the run as queued; $PPID is the runner that owns the stack.
cache_register() {
  cache_lock
  mkdir -p -- "$IT_CACHE/active"
  printf '%s\n' "$PPID" > "$IT_CACHE/active/$1"
  cache_unlock
}

# Drops the run, forgets runs whose runner is gone, and clears the cache when none is left.
cache_release() {
  [[ -d "$IT_CACHE/active" ]] || return 0
  cache_lock
  rm -f -- "$IT_CACHE/active/$1"
  local entry
  for entry in "$IT_CACHE"/active/*; do
    [[ -e "$entry" ]] || continue
    kill -0 "$(cat "$entry")" 2>/dev/null || rm -f -- "$entry"
  done
  if [[ -z "${IT_CACHE_KEEP:-}" && -z "$(ls -A "$IT_CACHE/active")" ]]; then
    rm -rf -- "$IT_CACHE"/clone-* "$IT_CACHE"/build-* "$IT_CACHE"/active
  fi
  cache_unlock
}

# cache_clone NAME REPO SHA: prints the cached clone of REPO at SHA.
cache_clone() {
  local dir="$IT_CACHE/clone-$1-${3:0:12}"
  cache_lock
  if [[ ! -d "$dir/.git" ]]; then
    rm -rf -- "$dir.tmp"
    git clone -q "$2" "$dir.tmp" && git -C "$dir.tmp" checkout -q --detach "$3" && mv "$dir.tmp" "$dir" ||
      cache_die "Unable to fetch $2."
  fi
  cache_unlock
  printf '%s\n' "$dir"
}

# cache_app_build NAME REPO SHA OWNER: prints the cached yarn build of REPO at SHA (build output + manifest).
cache_app_build() {
  local out="$IT_CACHE/build-$1-${3:0:12}" src="$IT_WORK/$1-src"
  cache_lock
  if [[ ! -f "$out/manifest.webapp" ]]; then
    rm -rf -- "$out.tmp" "$src"
    git clone -q "$2" "$src" && git -C "$src" checkout -q --detach "$3" || cache_die "Unable to fetch $2."
    # The container runs as root: hand the tree back so the host rm below does not fail file by file on Linux.
    docker run --rm -q --label tmail.it=drive --label "tmail.it.run=$4" -v "$src:/app" -w /app node:24 \
      sh -c 'corepack enable && YARN_ENABLE_SCRIPTS=false yarn install --immutable && yarn build; s=$?; chown -R "$0:$1" /app; exit $s' \
      "$(id -u)" "$(id -g)" \
      > "$IT_WORK/$1-build.log" 2>&1 || { tail -n 30 "$IT_WORK/$1-build.log" >&2; cache_die "Unable to build $1."; }
    mkdir "$out.tmp" && cp -R "$src/build/." "$out.tmp/" && cp "$src/manifest.webapp" "$out.tmp/" &&
      mv "$out.tmp" "$out" || cache_die "Unable to store the $1 build."
    rm -rf -- "$src"
  fi
  cache_unlock
  printf '%s\n' "$out"
}
