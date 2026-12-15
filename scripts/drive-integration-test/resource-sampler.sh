#!/usr/bin/env bash
# Usage: resource-sampler.sh RUN_PID. Linux CI only.
# Every IT_SAMPLE_SECONDS (30): one line of memory/disk/load/OOM, top processes, top containers.
# Below IT_MEM_FLOOR_MIB (1536) available, or on a new OOM kill: dump state and TERM RUN_PID,
# so run.sh cleans up and the step log survives (a starved runner loses the whole log).
set -u
run_pid="$1" interval="${IT_SAMPLE_SECONDS:-30}" floor="${IT_MEM_FLOOR_MIB:-1536}"
oom_count() { awk '/^oom_kill /{print $2}' /proc/vmstat; }
top_procs() { ps -eo rss=,comm= --sort=-rss | head -n "$1" | awk '{printf "%s:%dM ", $2, $1/1024}'; }
top_containers() {
  timeout 5 docker stats --no-stream --format '{{.MemUsage}} {{.Name}}' 2>/dev/null |
    sort -rh | head -n "$1" | awk '{printf "%s:%s ", $NF, $1}'
}
oom_start="$(oom_count)"
# The guard looks every 5 s: available memory has fallen from 1.2 GiB to a dead runner in under 30 s.
elapsed=0
while kill -0 "$run_pid" 2>/dev/null; do
  sleep 5
  elapsed=$(( elapsed + 5 ))
  avail=$(( $(awk '/^MemAvailable:/{print $2}' /proc/meminfo) / 1024 ))
  oom="$(oom_count)"
  if (( elapsed >= interval )); then
  elapsed=0
  printf '[res %s] avail=%sM %s disk=%s psi_mem_%s load=%s oom=%s patrol=%s\n' "$(date -u +%H:%M:%S)" "$avail" \
    "$(free -m | awk '/^Mem:/{printf "used=%sM", $3} /^Swap:/{printf " swap=%sM", $3}')" \
    "$(df --output=pcent / | tail -n 1 | tr -d ' ')" "$(awk '/^some/{print $2}' /proc/pressure/memory 2>/dev/null)" \
    "$(cut -d' ' -f1 /proc/loadavg)" "$oom" "$(tail -n 1 "${IT_WORK:-/nonexistent}/patrol.log" 2>/dev/null | cut -c1-80)"
  printf '[res top] %s\n[res docker] %s\n' "$(top_procs 4)" "$(top_containers 4)"
  fi
  if (( avail < floor )) || [[ "$oom" != "$oom_start" ]]; then
    printf '[res guard] stopping the run: avail=%sM floor=%sM oom_kills=%s\n' "$avail" "$floor" "$(( oom - oom_start ))"
    printf '[res guard] processes: %s\n[res guard] containers: %s\n' "$(top_procs 12)" "$(top_containers 20)"
    sudo -n dmesg 2>/dev/null | grep -Ei 'killed process|out of memory' | tail -n 5
    if [[ -f "${IT_WORK:-/nonexistent}/patrol.log" ]]; then
      tail -n 40 "$IT_WORK/patrol.log"
    else
      tail -n 40 "${RUNNER_TEMP:-/tmp}/drive-it-patrol-build.log" 2>/dev/null
    fi
    kill -TERM "$run_pid"
    exit 0
  fi
done
