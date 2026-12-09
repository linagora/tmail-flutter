#!/usr/bin/env bash
set -euo pipefail

[[ -n "${IT_WORK:-}" && -d "$IT_WORK" ]] || exit 0
work="$(cd "$IT_WORK" && pwd -P)"
state="$work/.it-state"
[[ -f "$state" && ! -L "$state" ]] || exit 0
read_state() { sed -n "s/^$1=//p" "$state" | tail -n 1; }
[[ "$(read_state work)" == "$work" && "$(read_state emulator_started)" == 1 ]] || exit 0
owner="$(read_state owner)"
[[ "${IT_RUN_OWNER:-$owner}" == "$owner" && "$owner" =~ ^[0-9a-f]{16}$ ]] || exit 0
[[ "$(read_state emulator_done)" != 1 ]] || exit 0

sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
if [[ -n "$sdk" ]]; then
  export PATH="$sdk/platform-tools:$sdk/emulator:$sdk/cmdline-tools/latest/bin:$PATH"
fi
export ANDROID_AVD_HOME="$work/avd"
name=tmail-drive-it
serial=emulator-5554

same_process() {
  local role="$1" pid="$2" start stats
  [[ "$pid" =~ ^[1-9][0-9]*$ ]] || return 1
  start="$(read_state "${role}_start")"
  [[ -n "$start" && "$(ps -p "$pid" -o lstart= 2>/dev/null)" == "$start" ]] || return 1
  stats="$(ps -p "$pid" -o stat= 2>/dev/null)" || return 1
  [[ "$stats" != Z* ]]
}

stop_process() {
  local role="$1" pid deadline
  pid="$(read_state "${role}_pid")"
  same_process "$role" "$pid" || return 0
  kill "$pid" 2>/dev/null || true
  deadline=$((SECONDS + 15))
  while same_process "$role" "$pid"; do
    if (( SECONDS >= deadline )); then
      kill -KILL "$pid" 2>/dev/null || true
      sleep 1
      if same_process "$role" "$pid"; then return 1; fi
      return 0
    fi
    sleep 1
  done
}

result=0
if same_process emulator "$(read_state emulator_pid)" &&
    [[ "$(adb -s "$serial" emu avd name 2>/dev/null | tr -d '\r' | sed -n '1p')" == "$name" ]]; then
  for app in com.linagora.android.teammail.test com.linagora.android.teammail; do
    adb -s "$serial" uninstall "$app" >/dev/null 2>&1 || true
  done
  adb -s "$serial" emu kill >/dev/null 2>&1 || true
fi
stop_process emulator || result=1
stop_process dns || result=1
if (( result == 0 )) && [[ -f "$ANDROID_AVD_HOME/$name.ini" ]]; then
  avdmanager delete avd -n "$name" || result=1
fi
if (( result )); then
  printf '%s\n' 'Unable to finish Drive IT emulator cleanup.' >&2
  exit 1
fi
printf 'emulator_done=1\n' >> "$state"
