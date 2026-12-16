#!/bin/bash
# Waits while a job without the agent lock still holds the backend; exits 1 after 45 min.

# Ports the backend (80, 8000), reset server (9999) and backend pool (8100-8115 JMAP, 8200-8215 WebAdmin) bind on the host.
BACKEND_PORTS_FILTER='( sport = :80 or sport = :8000 or sport = :9999 or ( sport >= :8100 and sport <= :8115 ) or ( sport >= :8200 and sport <= :8215 ) )'
BACKEND_PORTS_REGEX='^(80|8000|9999|810[0-9]|811[0-5]|820[0-9]|821[0-5])$'
command -v ss >/dev/null || [ -r /proc/net/tcp ] || { echo "ERROR: neither ss nor /proc/net/tcp available; cannot check agent ports."; exit 1; }
command -v ss >/dev/null || echo "ss not found; reading listening ports from /proc/net/tcp."

# Prints the listening backend ports; fails if the listener table cannot be read.
# /proc fallback for agents without iproute2 (state 0A = LISTEN, port in hex).
listening_backend_ports() {
    if command -v ss >/dev/null; then
        ss -Hltn "$BACKEND_PORTS_FILTER"
        return
    fi
    local files=(/proc/net/tcp) raw port
    [ -r /proc/net/tcp6 ] && files+=(/proc/net/tcp6)
    raw=$(awk 'FNR > 1 && $4 == "0A" { split($2, a, ":"); print a[2] }' "${files[@]}") || return 1
    for port in $(printf '%s\n' "$raw" | sort -u); do
        port=$((16#$port))
        [[ $port =~ $BACKEND_PORTS_REGEX ]] && echo "$port"
    done
    return 0
}

# Busy if a port is bound, the port scan or docker cannot answer, or the container is running.
# A stopped leftover shares nothing; compose recreates it.
agent_busy() {
    local ports ids
    ports=$(listening_backend_ports) || return 0
    [ -n "$ports" ] && return 0
    ids=$(docker ps -q --filter 'name=^tmail-backend$') || return 0
    [ -z "$ids" ] || return 0
    ids=$(docker ps -q --filter label=tmail.ci.pool=1) || return 0
    [ -n "$ids" ]
}

# An aborted job whose workspace is gone leaves no one to remove its backend.
# Only containers labelled with this Jenkins node are ours; owner is <workspace-root>/<job>/backend-docker.
remove_orphaned_backend() {
    local id owner node job_dir
    [ -n "${NODE_NAME:-}" ] || return 0
    for id in tmail-backend $(docker ps -aq --filter label=tmail.ci.pool=1 2>/dev/null); do
        node=$(docker inspect "$id" --format '{{ index .Config.Labels "tmail.ci.node" }}' 2>/dev/null) || continue
        [ "$node" = "$NODE_NAME" ] || continue
        owner=$(docker inspect "$id" --format '{{ index .Config.Labels "com.docker.compose.project.working_dir" }}' 2>/dev/null) || continue
        [ -n "$owner" ] || continue
        job_dir=$(dirname "$owner")
        if [ -d "$(dirname "$job_dir")" ] && [ ! -e "$job_dir" ]; then
            echo "Removing backend container $id orphaned by deleted workspace $job_dir"
            docker rm -f "$id" >/dev/null || true
        fi
    done
}

# Wait while a job without the agent lock still holds the backend.
deadline=$(( SECONDS + 2700 ))
remove_orphaned_backend
while agent_busy; do
    if (( SECONDS >= deadline )); then
        echo "ERROR: agent backend still busy after 45 min:"
        if command -v ss >/dev/null; then ss -Hltnp "$BACKEND_PORTS_FILTER" || true; else listening_backend_ports || true; fi
        docker ps -a --filter 'name=^tmail-backend$' --format '{{.Names}} {{.Status}} {{.Label "com.docker.compose.project.working_dir"}}' || true
        exit 1
    fi
    echo "Agent backend busy (ports 80/8000/9999/810x/820x or backend containers); waiting..."
    sleep 15
    remove_orphaned_backend
done
