#!/usr/bin/env bash
# Requires Docker, Android SDK (API 36 image and accepted licenses), patrol_cli, jq,
# openssl, envsubst, Bash 4+, Python 3, permission to bind UDP 53, and >=30 GB free.
# Downloads (clones, Drive/Mail builds) live in IT_CACHE until the last queued run exits; IT_CACHE_KEEP=1 keeps them.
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
stage_pids=()
sampler_pid=
cleanup() {
  local code=$? failed=0
  trap - EXIT
  trap '' INT TERM
  [[ -z "$sampler_pid" ]] || kill -- "-$sampler_pid" 2>/dev/null || true
  local pid
  for pid in ${stage_pid:+"$stage_pid"} "${stage_pids[@]}"; do
    kill -TERM -- "-$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  done
  bash "$here/emulator-down.sh" || failed=1
  bash "$here/stack-down.sh" || failed=1
  # The downloads stay for any run still queued; the last one out clears them, pass or fail.
  (source "$here/cache.sh" && cache_release "$IT_RUN_OWNER") || failed=1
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

# The emulator boots while the stack builds; stack-up must have written .it-state first.
bring_up() {
  bash "$here/stack-up.sh" &
  local stack_pid=$!
  stage_pids=("$stack_pid")
  local deadline=$((SECONDS + 30))
  until grep -q "^work=" "$IT_WORK/.it-state" 2>/dev/null; do
    if ! kill -0 "$stack_pid" 2>/dev/null || (( SECONDS >= deadline )); then
      printf 'stack-up did not start.\n' >&2
      return 1
    fi
    sleep 1
  done
  bash "$here/emulator-up.sh" boot &
  local boot_pid=$!
  stage_pids+=("$boot_pid")
  # Poll both: a failed stage stops the wait at once, and a PID is waited on only once.
  local running=("$stack_pid" "$boot_pid") pid next
  while (( ${#running[@]} > 0 )); do
    next=()
    for pid in "${running[@]}"; do
      if kill -0 "$pid" 2>/dev/null; then
        next+=("$pid")
      else
        wait "$pid" || return $?  # stage_pids stays set so cleanup stops the other stage
      fi
    done
    running=("${next[@]}")
    sleep 1
  done
  stage_pids=()
}

# CI only: resource samples, and an early stop that keeps the log if memory runs out.
if [[ "${GITHUB_ACTIONS:-}" == true && "$(uname -s)" == Linux ]]; then
  bash "$here/resource-sampler.sh" "$$" >&2 &
  sampler_pid=$!
fi
if [[ -n "${IT_TARGETS:-}" ]]; then
  read -r -a targets <<<"$IT_TARGETS"
else
  targets=(integration_test/tests/drive/drive_setup_smoke_test.dart)
fi
runs="${RUNS:-1}"
[[ "$runs" =~ ^[1-9][0-9]*$ ]] || { printf 'RUNS must be a positive integer.\n' >&2; exit 2; }
(( ${#targets[@]} > 0 )) || { printf 'IT_TARGETS selects no test.\n' >&2; exit 2; }
if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
  # Build before the stack and the emulator exist: the Gradle memory peak must not overlap them.
  # The log stays outside IT_WORK, which stack-up.sh requires to be empty.
  build_args=()
  for target in "${targets[@]}"; do build_args+=(--target "$target"); done
  # The network and yarn work of the stack overlaps the build; set -m gives it its own group.
  bash "$here/prefetch.sh" > "${RUNNER_TEMP:-/tmp}/drive-it-prefetch.log" 2>&1 &
  prefetch_pid=$!
  stage_pids=("$prefetch_pid")
  phase_start=$SECONDS
  stage patrol build android "${build_args[@]}" > "${RUNNER_TEMP:-/tmp}/drive-it-patrol-build.log" 2>&1 || {
    tail -n 80 "${RUNNER_TEMP:-/tmp}/drive-it-patrol-build.log" >&2
    exit 1
  }
  printf 'Phase build: %ss\n' "$(( SECONDS - phase_start ))"
  # The caches are warm: free the 6 GiB daemon and give the test run a 2 GiB one, since it stays
  # alive for the whole instrumentation next to the stack and the emulator.
  (cd android && ./gradlew --stop > /dev/null 2>&1) || true
  sed -i 's/-Xmx6g/-Xmx2g/' "$HOME/.gradle/gradle.properties"
  wait "$prefetch_pid" || {
    printf 'Prefetch failed; stack-up.sh fetches what is missing.\n' >&2
    tail -n 20 "${RUNNER_TEMP:-/tmp}/drive-it-prefetch.log" >&2
  }
  grep '^Prefetch took' "${RUNNER_TEMP:-/tmp}/drive-it-prefetch.log" || true
  stage_pids=()
fi
phase_start=$SECONDS
bring_up || exit "$?"
stage bash "$here/emulator-up.sh" configure
# Helper the tests call to reset the stack before each test and verify Drive after it.
nohup python3 -I "$here/it-agent.py" > "$IT_WORK/agent.log" 2>&1 < /dev/null &
agent_pid=$!
stage_pids+=("$agent_pid")
deadline=$((SECONDS + 10))
until curl -q -s -f --noproxy '*' http://127.0.0.1:8098/health > /dev/null; do
  if ! kill -0 "$agent_pid" 2>/dev/null || (( SECONDS >= deadline )); then
    cat "$IT_WORK/agent.log" >&2
    printf 'The Drive IT agent did not start.\n' >&2
    exit 1
  fi
  sleep 1
done
printf 'Phase stack: %ss\n' "$(( SECONDS - phase_start ))"
phase_start=$SECONDS
target_args=()
for target in "${targets[@]}"; do target_args+=(--target "$target"); done
for run in $(seq 1 "$runs"); do
  run_id="$(date +%s)000"
  adb -s emulator-5554 logcat -G 16M
  adb -s emulator-5554 logcat -c
  printf 'Running %s, iteration %s.\n' "${targets[*]}" "$run"
  stage patrol test "${target_args[@]}" \
    --device emulator-5554 --tags=drive \
    --dart-define=USERNAME=user1 --dart-define=PASSWORD=user1 \
    --dart-define=BASIC_AUTH_EMAIL=user1@twake.local --dart-define=BASIC_AUTH_URL=https://jmap.twake.local \
    --dart-define=DRIVE_IT_RUN_ID="$run_id" \
    --dart-define=DRIVE_IT_GATE_URL=http://10.0.2.2:8099 \
    --dart-define=DRIVE_IT_AGENT_URL=http://10.0.2.2:8098 \
    > "$IT_WORK/patrol.log" 2>&1 || {
    status=$?
    grep -a -A14 "EXCEPTION CAUGHT" "$IT_WORK/patrol.log" | head -n 80 >&2 || true
    tail -n 120 "$IT_WORK/patrol.log" >&2
    adb -s emulator-5554 logcat -b events,main -d 2>&1 | grep -E 'am_kill|am_proc_died|AndroidRuntime|FATAL|Process .* died|am_crash|lowmemorykiller|ANR in|Instrumentation' | tail -n 40 >&2 || true
    adb -s emulator-5554 logcat -d -s flutter 2>&1 | grep -E 'DnsLookupManager|LoginController|DiscoveredServer|driveIntent|DriveOrganizer|DriveSaveSession|savetodrive|SaveToDrive' | cut -c1-300 | tail -n 80 >&2 || true
    adb -s emulator-5554 exec-out screencap -p > "${IT_FAIL_SCREENSHOT:-$IT_WORK/drive-it-fail.png}" 2>/dev/null || true
    docker logs --tail 60 tmail-backend >&2 2>&1 || true
    printf '::group::Fault gate trace\n' >&2
    docker logs --timestamps drive-it-fault-gate >&2 2>&1 || true
    printf '::endgroup::\n' >&2
    printf 'Agent log:\n' >&2
    tail -n 60 "$IT_WORK/agent.log" >&2
    printf 'Patrol failed in iteration %s. The logcat and screenshot above come from the end of the run, not from the failing test; the gate trace covers the whole run (screenshot: set IT_FAIL_SCREENSHOT to keep it past teardown).\n' "$run" >&2
    exit "$status"
  }
  [[ -z "${IT_GATE_LOG:-}" ]] || docker logs drive-it-fault-gate 2>&1 | tail -n "$IT_GATE_LOG"
  printf 'Agent log:\n'
  tail -n 60 "$IT_WORK/agent.log"
done
printf 'Phase tests: %ss\n' "$(( SECONDS - phase_start ))"
