#!/usr/bin/env bash
set -euo pipefail
umask 077

die() {
  printf '%s\n' "$*" >&2
  if [[ -f "${IT_WORK:-}/emulator.log" ]]; then
    tail -n 30 "$IT_WORK/emulator.log" >&2
    cp "$IT_WORK/emulator.log" "${TMPDIR:-/tmp}/drive-it-emulator-last.log" 2>/dev/null || true
  fi
  exit 1
}
: "${IT_WORK:?Set IT_WORK to the Drive IT scratch directory}"
mode="${1:-all}"
case "$mode" in
  all|boot|configure) ;;
  *) printf 'Usage: emulator-up.sh [boot|configure|all]\n' >&2; exit 2 ;;
esac
IT_WORK="$(cd "$IT_WORK" && pwd -P)"
state="$IT_WORK/.it-state"
if [[ ! -f "$state" || -L "$state" ]] || ! grep -Fxq "work=$IT_WORK" "$state"; then
  die "Run stack-up.sh first."
fi
if [[ "$mode" == configure ]]; then
  grep -Fxq 'emulator_started=1' "$state" || die "Run emulator-up.sh boot first."
elif grep -Fxq 'emulator_started=1' "$state"; then
  die "Emulator setup already started in this scratch directory."
fi

sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
if [[ -n "$sdk" ]]; then
  export PATH="$sdk/platform-tools:$sdk/emulator:$sdk/cmdline-tools/latest/bin:$PATH"
fi
export ANDROID_AVD_HOME="$IT_WORK/avd"
name=tmail-drive-it
serial=emulator-5554
device() { adb -s "$serial" "$@"; }

case "$(uname -m)" in
  arm64|aarch64) arch=arm64-v8a ;;
  x86_64|amd64) arch=x86_64 ;;
  *) die "No Android image selected for this host architecture." ;;
esac
image="${IT_ANDROID_IMAGE:-system-images;android-36;google_apis;$arch}"
if [[ "$mode" != configure ]]; then
  devices="$(adb devices)"
  if grep -Eq "^${serial}[[:space:]]" <<< "$devices"; then
    die "$serial is already in use."
  fi
  python3 - <<'PY' || die "Emulator ports 5554 and 5555 must be free."
import socket
with socket.socket() as console, socket.socket() as adb:
    console.bind(("127.0.0.1", 5554))
    adb.bind(("127.0.0.1", 5555))
PY

  printf 'emulator_started=1\n' >> "$state"
  mkdir -p "$ANDROID_AVD_HOME"
  sdk_root="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
  # An installed image needs no download; sdkmanager would only re-check the remote list.
  [[ -n "$sdk_root" && -f "$sdk_root/${image//;//}/source.properties" ]] ||
    sdkmanager "$image" > "$IT_WORK/sdkmanager.log" 2>&1 || die "Unable to install the Android image $image."
  printf 'no\n' | avdmanager create avd -n "$name" -k "$image" \
    -p "$ANDROID_AVD_HOME/$name.avd" > "$IT_WORK/avdmanager.log" 2>&1 || die "Unable to create $name."

  # The Drive page in Chrome pushes the default 2 GB guest into the low-memory killer.
  avd_config="$ANDROID_AVD_HOME/$name.avd/config.ini"
  sed -i.bak '/^hw.ramSize/d' "$avd_config" && rm -f "$avd_config.bak"
  printf 'hw.ramSize=4096\n' >> "$avd_config"

  record_pid() {
    local role="$1" pid="$2" started
    started="$(ps -p "$pid" -o lstart=)" || die "$role exited during startup."
    printf '%s_pid=%s\n%s_start=%s\n' "$role" "$pid" "$role" "$started" >> "$state"
  }

  here="$(cd "$(dirname "$0")" && pwd -P)"
  nohup python3 -I "$here/lan-dns.py" 10.0.2.2 > "$IT_WORK/dns.log" 2>&1 < /dev/null &
  dns_pid=$!
  record_pid dns "$dns_pid"
  deadline=$((SECONDS + 10))
  until grep -Fxq 'dns up 10.0.2.2' "$IT_WORK/dns.log"; do
    if ! kill -0 "$dns_pid" 2>/dev/null || (( SECONDS >= deadline )); then
      die "LAN DNS could not bind UDP port 53. Check port availability and bind permissions."
    fi
    sleep 1
  done

  # Headless Linux runners have no host GPU.
  gpu=host
  [[ "$(uname -s)" == Linux ]] && gpu=swiftshader_indirect
  nohup emulator -avd "$name" -datadir "$ANDROID_AVD_HOME/$name.avd" -port 5554 \
    -no-snapshot -no-audio -no-window -cores 2 -gpu "$gpu" -dns-server 127.0.0.1 \
    > "$IT_WORK/emulator.log" 2>&1 < /dev/null &
  emulator_pid=$!
  record_pid emulator "$emulator_pid"
  wait_for_boot() {
    local deadline=$((SECONDS + 300)) boot
    while (( SECONDS < deadline )); do
      kill -0 "$emulator_pid" 2>/dev/null || die "Android emulator exited during boot."
      boot="$(device shell getprop sys.boot_completed 2>/dev/null || true)"
      [[ "${boot//$'\r'/}" == 1 ]] && return 0
      sleep 2
    done
    die "Android emulator did not finish booting."
  }
  wait_for_boot
  # adbd restarts when it switches to root: wait until a shell really runs as uid 0.
  root_device() {
    local deadline=$((SECONDS + 60))
    while (( SECONDS < deadline )); do
      device root > /dev/null 2>&1 || true
      device wait-for-device
      [[ "$(device shell id -u 2>/dev/null | tr -d '\r')" == 0 ]] && return 0
      sleep 1
    done
    die "adbd did not switch to root."
  }
  root_device
fi
[[ "$mode" != boot ]] || exit 0
ca="$IT_WORK/stack/twake_auth/traefik/ssl/root-ca.crt"
hash="$(openssl x509 -subject_hash_old -noout -in "$ca")"
# No reboot: stage the system CAs plus ours in a copy and bind it over the Conscrypt APEX store,
# which is what Dart, Chrome and the WebView read on API 34+.
apex_certs=/apex/com.android.conscrypt/cacerts
staged=/data/local/tmp/it-cacerts
device shell "rm -rf '$staged' && mkdir -p '$staged' && cp '$apex_certs'/* '$staged'/" ||
  die "Unable to copy the system CA store."
device push "$ca" "$staged/$hash.0"
device shell "chown -R root:root '$staged' && chmod 755 '$staged' && chmod 644 '$staged'/* && chcon -R u:object_r:system_security_cacerts_file:s0 '$staged'" ||
  die "Unable to label the staged CA store."
user_dir=/data/misc/user/0/cacerts-added
device shell "mkdir -p '$user_dir' && chown system:system '$user_dir' && chmod 755 '$user_dir'" ||
  die "Unable to create $user_dir."
device push "$ca" "$user_dir/$hash.0" > /dev/null || die "Unable to push the CA to $user_dir."
device shell "chmod 644 '$user_dir/$hash.0' && chown system:system '$user_dir/$hash.0'" ||
  die "Unable to set permissions on the user-store CA."
device shell "mount --bind '$staged' $apex_certs" ||
  die "Unable to bind the CA store over $apex_certs."
# A zygote can respawn right after boot: bind and verify against fresh pids, retry on a stale one.
bind_zygotes() {
  local zygote zygote64
  for zygote in $(device shell pidof zygote zygote64 | tr -d '\r'); do
    device shell "nsenter --mount=/proc/$zygote/ns/mnt -- mount --bind '$staged' $apex_certs" || return 1
  done
  zygote64="$(device shell pidof zygote64 | tr -d '\r')"
  [[ -n "$zygote64" ]] || return 1
  device shell "nsenter --mount=/proc/$zygote64/ns/mnt -- test -f $apex_certs/$hash.0"
}
for attempt in 1 2 3 4 5; do
  bind_zygotes && break
  (( attempt < 5 )) || die "Stack CA is not visible to apps in $apex_certs."
  sleep 3
done
# A system ANR dialog after a loaded boot covers the login tab for the whole run.
device shell settings put global hide_error_dialogs 1
for scale in window_animation_scale transition_animation_scale animator_duration_scale; do
  device shell settings put global "$scale" 0
done
device shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null || true
dns_deadline=$((SECONDS + 60))
until grep -Eq '^PING jmap\.twake\.local \(10\.0\.2\.2\)' <<< "$(device shell ping -c1 -W 2 jmap.twake.local 2>&1 || true)"; do
  (( SECONDS < dns_deadline )) || die "Emulator DNS did not resolve jmap.twake.local to 10.0.2.2."
  sleep 2
done
