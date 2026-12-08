#!/bin/bash
# Runs one shard of the Android Patrol suite on a booted emulator against a local backend pool.
# Usage: patrol-android-ci.sh <shard-index> <shard-count>
# Sharding is AndroidJUnitRunner's numShards/shardIndex: one Dart test is the unit, split by test-name hash.
set -uo pipefail

SHARD_INDEX="${1:?usage: patrol-android-ci.sh <shard-index> <shard-count>}"
SHARD_COUNT="${2:?usage: patrol-android-ci.sh <shard-index> <shard-count>}"
ROOT_DIR="$PWD"
CI_LOGS="${CI_LOGS:-$ROOT_DIR/ci-logs}"
mkdir -p "$CI_LOGS"
HOST=10.0.2.2 # the emulator's alias for the host
RESET_PORT=9999
# Each test leases a fresh slot; the others boot while it runs.
POOL_SIZE="${POOL_SIZE:-2}"
RESET_SERVER_PID=""
MONITOR_PID=""
WATCHDOG_PID=""
STARTED=$SECONDS

timing() {
    echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ') $*" | tee -a "$CI_LOGS/timing.txt"
}

cleanup() {
    cd "$ROOT_DIR" || return 0
    [ -n "$MONITOR_PID" ] && kill "$MONITOR_PID" 2>/dev/null
    [ -n "$WATCHDOG_PID" ] && kill "$WATCHDOG_PID" 2>/dev/null
    [ -n "$RESET_SERVER_PID" ] && kill "$RESET_SERVER_PID" 2>/dev/null
    wait "$RESET_SERVER_PID" 2>/dev/null
    bash "$ROOT_DIR/scripts/ci-backend-teardown.sh" "$CI_LOGS/backend.log"
    rm -f backend-docker/jwt_privatekey backend-docker/jwt_publickey
    if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
        echo "shard $SHARD_INDEX/$SHARD_COUNT: exit ${PATROL_EXIT:-unset}, $(( SECONDS - STARTED ))s" >> "$GITHUB_STEP_SUMMARY"
    fi
    return 0
}
trap cleanup EXIT

export PATH="$PATH:$HOME/.pub-cache/bin"
dart pub global activate patrol_cli 4.3.1 || exit 1

cd backend-docker || exit 1
openssl genpkey -algorithm rsa -pkeyopt rsa_keygen_bits:4096 -out jwt_privatekey || exit 1
openssl rsa -in jwt_privatekey -pubout -out jwt_publickey || exit 1
cd "$ROOT_DIR" || exit 1

timing "backend pool start"
POOL_URLS=$(python3 -c 'import sys; print(",".join(f"http://{sys.argv[1]}:{8100 + i}" for i in range(int(sys.argv[2]))))' "$HOST" "$POOL_SIZE") || exit 1
RESET_PORT="$RESET_PORT" POOL_SIZE="$POOL_SIZE" POOL_URLS="$POOL_URLS" POOL_LOG_DIR="$CI_LOGS" WORK_DIR="$ROOT_DIR" \
    python3 scripts/backend-reset-server.py > "$CI_LOGS/backend-reset-server.log" 2>&1 &
RESET_SERVER_PID=$!
deadline=$(( SECONDS + 300 ))
until grep -q "pool ready" "$CI_LOGS/backend-reset-server.log"; do
    if ! kill -0 "$RESET_SERVER_PID" 2>/dev/null || (( SECONDS >= deadline )); then
        echo "ERROR: backend pool did not become ready:"
        tail -n 50 "$CI_LOGS/backend-reset-server.log"
        exit 1
    fi
    sleep 1
done
timing "backend pool ready"

# Samples every 10 s. Files in ci-logs die with a lost runner, so low memory is also sent as a workflow annotation (max 8, 1 per minute).
(
    warned=0; last_warn=-60
    while sleep 10; do
        avail=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)
        {
            date -u +%T; free -m | sed -n 2,3p
            echo "load: $(cut -d' ' -f1-3 /proc/loadavg)  psi: $(tr '\n' ' ' < /proc/pressure/memory 2>/dev/null) | $(head -1 /proc/pressure/cpu 2>/dev/null)"
            vmstat 1 2 | tail -1
            ps -eo rss,pcpu,comm --sort=-rss | head -6
        } >> "$CI_LOGS/resources.txt"
        if [ "$avail" -lt 1000 ] && [ "$warned" -lt 8 ] && (( SECONDS - last_warn >= 60 )); then
            echo "::warning title=low memory shard $SHARD_INDEX::available=${avail}MiB $(free -m | awk '/Swap/ {print "swap_used=" $3 "/" $2}') $(ps -eo rss,comm --sort=-rss | sed -n 2,3p | tr '\n' ' ') t=$(( SECONDS - STARTED ))s"
            warned=$(( warned + 1 )); last_warn=$SECONDS
        fi
    done
) 2>/dev/null &
MONITOR_PID=$!

timing "patrol start (shard $SHARD_INDEX/$SHARD_COUNT)"
# If the pipeline outlives the Patrol timeout, dump what still runs so the hang is diagnosable.
( sleep $(( ${PATROL_TIMEOUT_MIN:-35} * 60 + 120 )); { date -u +%T; ps -eo pid,ppid,etimes,stat,args --forest; } > "$CI_LOGS/hang-processes.txt" 2>&1; for p in $(pgrep -f 'GradleDaemon|KotlinCompileDaemon'); do timeout 30 jcmd "$p" Thread.print > "$CI_LOGS/hang-threads-$p.txt" 2>&1; done ) >/dev/null 2>&1 &
WATCHDOG_PID=$!
# Maven Central rate limits (HTTP 429) can fail the build before any test runs; retry only that case.
ATTEMPT_LOG="$CI_LOGS/patrol-attempt.log"
: > "$CI_LOGS/patrol-android.log"
for attempt in 1 2 3; do
    attempt_started=$SECONDS
    # Gradle turns these project properties into instrumentation arguments for the connected test task.
    GRADLE_OPTS="${GRADLE_OPTS:-} -Dorg.gradle.project.android.testInstrumentationRunnerArguments.numShards=$SHARD_COUNT -Dorg.gradle.project.android.testInstrumentationRunnerArguments.shardIndex=$SHARD_INDEX" \
    timeout --kill-after=60 "${PATROL_TIMEOUT_MIN:-35}m" patrol test -v \
        --tags=android \
        --exclude-tags=memory \
        --dart-define=USERNAME=bob \
        --dart-define=PASSWORD=bob \
        --dart-define=ADDITIONAL_MAIL_RECIPIENT=alice@example.com \
        --dart-define=BASIC_AUTH_EMAIL=bob@example.com \
        --dart-define=BASIC_AUTH_URL="http://$HOST:8100" \
        --dart-define=RESET_SERVER_URL="http://$HOST:$RESET_PORT" \
        --dart-define=ACCOUNT_SWITCH_LOADING_SHOW_DELAY_MS=0 2>&1 \
        | tee "$ATTEMPT_LOG" | perl scripts/ci-console-filter.pl "$CI_LOGS/patrol-android.log"
    PATROL_EXIT=${PIPESTATUS[0]}
    cat "$ATTEMPT_LOG" >> "$CI_LOGS/patrol-android.log"
    if [ "$PATROL_EXIT" -eq 0 ] || (( SECONDS - attempt_started > 600 )) || ! grep -q "Received status code 429" "$ATTEMPT_LOG"; then
        break
    fi
    [ "$attempt" -eq 3 ] && break
    timing "patrol attempt $attempt hit Maven 429, retrying in $(( attempt * 60 ))s"
    sleep $(( attempt * 60 ))
done
if [ "$PATROL_EXIT" -eq 124 ] || [ "$PATROL_EXIT" -eq 137 ]; then
    echo "ERROR: patrol exceeded ${PATROL_TIMEOUT_MIN:-35} min"
    sudo dmesg -T | grep -iE 'out of memory|killed process' | tail -20 | tee "$CI_LOGS/oom.txt"
    for p in $(pgrep -f 'GradleDaemon|KotlinCompileDaemon'); do timeout 30 jcmd "$p" Thread.print > "$CI_LOGS/threads-$p.txt" 2>&1; done
    tail -n 20 "$CI_LOGS/resources.txt"
fi
timing "patrol end (exit $PATROL_EXIT)"

if [ "$PATROL_EXIT" -ne 0 ]; then
    adb -s emulator-5554 logcat -d -t 20000 > "$CI_LOGS/logcat.txt" 2>&1 || true
fi
exit "$PATROL_EXIT"
