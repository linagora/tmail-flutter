#!/usr/bin/env bash
# Puts Chrome on the emulator in a known state: no first run, no sign-in or notification
# prompt, no LemonLDAP session left over from the previous test.
set -euo pipefail

serial=emulator-5554
device() { adb -s "$serial" "$@"; }

chrome_setup() {
  device shell 'printf "%s\n" "_ --disable-fre --no-default-browser-check --no-first-run" > /data/local/tmp/chrome-command-line && chmod 644 /data/local/tmp/chrome-command-line'
  device shell pm grant --user 0 com.android.chrome android.permission.POST_NOTIFICATIONS
  device shell cmd role add-role-holder --user 0 android.app.role.BROWSER com.android.chrome
  device shell am force-stop --user 0 com.android.chrome
}

chrome_reset() {
  [[ "$(device shell pm clear --user 0 com.android.chrome | tr -d '\r')" == Success ]] ||
    { printf '%s\n' 'Unable to clear Chrome.' >&2; return 1; }
  chrome_setup
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  chrome_reset
fi
