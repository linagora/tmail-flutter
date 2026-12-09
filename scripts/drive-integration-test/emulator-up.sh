#!/usr/bin/env bash
set -euo pipefail
umask 077

die() { printf '%s\n' "$*" >&2; exit 1; }
: "${IT_WORK:?Set IT_WORK to the Drive IT scratch directory}"
IT_WORK="$(cd "$IT_WORK" && pwd -P)"
state="$IT_WORK/.it-state"
if [[ ! -f "$state" || -L "$state" ]] || ! grep -Fxq "work=$IT_WORK" "$state"; then
  die "Run stack-up.sh first."
fi
if grep -Fxq 'emulator_started=1' "$state"; then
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
  *) die "No Android 34 image selected for this host architecture." ;;
esac
image="system-images;android-34;google_apis;$arch"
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
sdkmanager "$image" > "$IT_WORK/sdkmanager.log" 2>&1 || die "Unable to install the Android 34 image."
printf 'no\n' | avdmanager create avd -n "$name" -k "$image" \
  -p "$ANDROID_AVD_HOME/$name.avd" > "$IT_WORK/avdmanager.log" 2>&1 || die "Unable to create $name."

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

nohup emulator -avd "$name" -datadir "$ANDROID_AVD_HOME/$name.avd" -port 5554 \
  -writable-system -no-snapshot -no-audio -no-window -dns-server 127.0.0.1 \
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
[[ "$(device emu avd name | tr -d '\r' | sed -n '1p')" == "$name" ]] ||
  die "ADB connected to an unexpected AVD."

ca="$IT_WORK/stack/twake_auth/traefik/ssl/root-ca.crt"
hash="$(openssl x509 -subject_hash_old -noout -in "$ca")"
device root
device disable-verity
device reboot
wait_for_boot
device root
device remount
system_cert="/system/etc/security/cacerts/$hash.0"
user_dir=/data/misc/user/0/cacerts-added
device shell "mkdir -p '$user_dir' && chown system:system '$user_dir' && chmod 700 '$user_dir'"
device push "$ca" "$system_cert"
device push "$ca" "$user_dir/$hash.0"
device shell "chmod 644 '$system_cert' '$user_dir/$hash.0' && chown system:system '$user_dir/$hash.0'"
device reboot
wait_for_boot
ping="$(device shell ping -c1 -W 2 jmap.twake.local)"
grep -Eq '^PING jmap\.twake\.local \(10\.0\.2\.2\)' <<< "$ping" ||
  die "Emulator DNS did not resolve jmap.twake.local to 10.0.2.2."
