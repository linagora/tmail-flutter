#!/usr/bin/env bash
# Requires Docker, Android SDK (API 34 and accepted licenses), patrol_cli, jq,
# openssl, envsubst, Bash 4+, Python 3, permission to bind UDP 53, and >=30 GB free.
set -euo pipefail
set +x
umask 077

here="$(cd "$(dirname "$0")" && pwd -P)"
IT_RUN_OWNER="$(openssl rand -hex 8)"
export IT_RUN_OWNER
scratch=
if [[ -z "${IT_WORK:-}" ]]; then
  scratch="$(mktemp -d)"
  IT_WORK="$scratch"
elif [[ "$IT_WORK" != /* ]]; then
  IT_WORK="$PWD/$IT_WORK"
fi
export IT_WORK
cd "$here/../.."
sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
if [[ -n "$sdk" ]]; then
  export PATH="$sdk/platform-tools:$PATH"
fi

stage_pid=
cleanup() {
  local code=$? failed=0
  trap - EXIT
  trap '' INT TERM
  if [[ -n "$stage_pid" ]]; then
    kill -TERM -- "-$stage_pid" 2>/dev/null || true
    wait "$stage_pid" 2>/dev/null || true
  fi
  bash "$here/emulator-down.sh" || failed=1
  bash "$here/stack-down.sh" || failed=1
  if [[ -n "$scratch" && -d "$scratch" ]]; then
    rmdir "$scratch" 2>/dev/null || true
  fi
  (( code != 0 )) || code=$failed
  exit "$code"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Put each stage in its own process group so a signal to the runner stops its children.
set -m
stage() {
  "$@" &
  stage_pid=$!
  local status=0
  wait "$stage_pid" || status=$?
  stage_pid=
  return "$status"
}

stage bash "$here/stack-up.sh"
stage bash "$here/emulator-up.sh"
serial=emulator-5554
for run in $(seq 1 "${RUNS:-1}"); do
  stage bash "$here/drive-reset.sh"
  adb -s "$serial" logcat -c
  printf 'Running Patrol iteration %s.\n' "$run"
  stage patrol test --target integration_test/tests/drive/save_to_drive_test.dart \
    --device emulator-5554 --tags=drive \
    --dart-define=USERNAME=user1 --dart-define=PASSWORD=user1 \
    --dart-define=BASIC_AUTH_EMAIL=user1@twake.local --dart-define=BASIC_AUTH_URL=https://jmap.twake.local \
    > "$IT_WORK/patrol.log" 2>&1 || {
    status=$?
    printf 'Patrol failed in iteration %s.\n' "$run" >&2
    exit "$status"
  }
  run_id="$(adb -s "$serial" logcat -d |
    awk 'match($0, /DRIVE_IT_RUN_ID=[0-9]+/) { id = substr($0, RSTART + 16, RLENGTH - 16) }
      END { if (id == "") exit 1; print id }')" ||
    { printf 'No Drive run ID in logcat for iteration %s.\n' "$run" >&2; exit 1; }
  stage bash "$here/drive-verify.sh" "$run_id"
done
