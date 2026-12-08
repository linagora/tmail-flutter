# Mobile integration tests in CI

## Where they run
- GitHub Actions, workflow `.github/workflows/patrol-android-integration-test.yaml`.
- Trigger: pull requests, pushes to `master`, manual dispatch.
- One job per shard on `ubuntu-24.04`, x86_64 emulator, API 34, KVM.
- `SHARD_COUNT` (workflow `env`) sets the number of jobs. The matrix is built from it.

## Gradle cache
- Job `warm` builds the test APKs once per cache key and saves `~/.gradle` under `gradle-android-it-v1-<hash of Gradle files + pubspec.lock>`. It does nothing on a cache hit.
- Shards restore that cache (restore only, falling back to the newest `gradle-android-it-v1-` entry) instead of downloading dependencies each. Cold shard builds hit Maven rate limits (HTTP 429) and peak at 15 GB RAM.
- `warm` and the shards install `scripts/ci-gradle-maven-mirror.init.gradle` into `~/.gradle/init.d`: Maven Central rate-limits runner IPs (HTTP 429), Google's mirror does not. Jenkins and local builds are unchanged.
- `warm` and the shards set `org.gradle.jvmargs=-Xmx6g` in `~/.gradle/gradle.properties`. The project's 4 GiB cap runs out of heap in Jetifier. Jenkins and local builds are unchanged.

## How a shard works
- `scripts/patrol-android-ci.sh <shard-index> <shard-count>` runs inside the booted emulator.
- The backend pool and the reset server run on the runner. The emulator reaches them at `10.0.2.2`.
- No tunnel and no cloud device.
- Runs alongside the Jenkins Firebase Test Lab stage (`JenkinsfileMobile`, `docs/dev/ci-mobile-tunnels.md`); that path is unchanged.
- Sharding is AndroidJUnitRunner `numShards` / `shardIndex`.
- The unit is one Dart test, split by test-name hash.
- Tests tagged `android`, minus `memory`.

## Run one shard locally
- Boot an x86_64 emulator, then:
  `PREBUILD_SKIP_WEB=1 bash scripts/prebuild.sh`
  `bash scripts/patrol-android-ci.sh 0 4`
- `POOL_SIZE` (default 2) sets the number of backend slots.
- The script ends with `scripts/ci-backend-teardown.sh`, which stops the `tmail-backend` stack of the same checkout. Stop your own local backend first, its data is lost.

## Logs
- Artifact `android-it-logs-shard-<n>`, kept 5 days.
- `patrol-android.log`: full Patrol output. The console view drops repetitive lines (`scripts/ci-console-filter.pl`).
- `backend-reset-server.log`: lease and release requests.
- A Patrol run that fails on a Maven 429 before 10 min is retried, up to 3 attempts; `timing.txt` shows each retry.
- `timing.txt`: pool start, pool ready, Patrol start and end.
- `androidTest-results/`: Gradle per-test JUnit XML.
- `logcat.txt`: last 20000 emulator lines, on failure only.
- The job summary shows exit code and seconds per shard.

## Tuning
- Shards slower than expected: raise `SHARD_COUNT`.
- Emulator or runner out of memory: set `POOL_SIZE=1`.
