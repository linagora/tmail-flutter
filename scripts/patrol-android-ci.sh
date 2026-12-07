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
STARTED=$SECONDS

timing() {
    echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ') $*" | tee -a "$CI_LOGS/timing.txt"
}

cleanup() {
    cd "$ROOT_DIR" || return 0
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

timing "patrol start (shard $SHARD_INDEX/$SHARD_COUNT)"
# Gradle turns these project properties into instrumentation arguments for the connected test task.
GRADLE_OPTS="${GRADLE_OPTS:-} -Dorg.gradle.project.android.testInstrumentationRunnerArguments.numShards=$SHARD_COUNT -Dorg.gradle.project.android.testInstrumentationRunnerArguments.shardIndex=$SHARD_INDEX" \
patrol test -v \
    --tags=android \
    --exclude-tags=memory \
    --dart-define=USERNAME=bob \
    --dart-define=PASSWORD=bob \
    --dart-define=ADDITIONAL_MAIL_RECIPIENT=alice@example.com \
    --dart-define=BASIC_AUTH_EMAIL=bob@example.com \
    --dart-define=BASIC_AUTH_URL="http://$HOST:8100" \
    --dart-define=RESET_SERVER_URL="http://$HOST:$RESET_PORT" \
    --dart-define=ACCOUNT_SWITCH_LOADING_SHOW_DELAY_MS=0 2>&1 \
    | tee "$CI_LOGS/patrol-android.log" | perl scripts/ci-console-filter.pl "ci-logs/patrol-android.log"
PATROL_EXIT=${PIPESTATUS[0]}
timing "patrol end (exit $PATROL_EXIT)"

if [ "$PATROL_EXIT" -ne 0 ]; then
    adb -s emulator-5554 logcat -d -t 20000 > "$CI_LOGS/logcat.txt" 2>&1 || true
fi
exit "$PATROL_EXIT"
