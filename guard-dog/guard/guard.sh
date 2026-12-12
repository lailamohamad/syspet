#!/usr/bin/env bash
# SysPet - the guard dog. Defensive checks on YOUR OWN machine only.
#   1. failed logins            (auth.log)
#   2. new listening ports      (ss, compared with a baseline)
#   3. unknown high-CPU process (ps, compared with allowlist.txt)
#   4. changed files            (sha256sum, compared with a baseline)
# Runs as a normal user (never root). auth.log is readable because Ubuntu users are in the "adm" group.
# Any finding is a security event -> data/guard.js says "scared" -> the pet shows Scared.

set -u
export LC_ALL=C   # same sort order for sort and comm

ROOT=$(cd "$(dirname "$0")/.." && pwd)      # the syspet/ folder
CONFIG=${CONFIG:-$ROOT/config/syspet.env}
DATA_DIR=${DATA_DIR:-$ROOT/data}
HOST_LOG=${HOST_LOG:-/var/log}
HOST_ETC=${HOST_ETC:-/etc}
ALLOWLIST=${ALLOWLIST:-$ROOT/guard/allowlist.txt}
# shellcheck source=/dev/null
source "$CONFIG"

EVENTS="$DATA_DIR/guard-events.log"
ALERTS="$DATA_DIR/alerts.log"
GUARD_JS="$DATA_DIR/guard.js"           # read by the web page
PORTS_BASE="$DATA_DIR/guard-ports.baseline"
FILES_BASE="$DATA_DIR/guard-files.baseline"
AUTH_COUNT="$DATA_DIR/guard-auth.count"
WATCH_FILES=("$HOST_ETC/passwd" "$HOST_ETC/group" "$HOST_ETC/hosts" "$HOST_ETC/ssh/sshd_config" "$HOST_ETC/crontab")

touch "$EVENTS" "$ALERTS"

event() {   # event CHECK MESSAGE
    local line
    line="$(date -Iseconds)|$1|$2"
    echo "$line" >> "$EVENTS"
    echo "$(date -Iseconds)|SECURITY|$1|$2" >> "$ALERTS"
    echo "GUARD $line" >&2
    LAST_EVENT=$(date +%s)
}

# 1) failed logins: count matching lines; if the count grew since last round, new failures happened
check_failed_logins() {
    local log="$HOST_LOG/auth.log" now before
    [ -r "$log" ] || return 0                # no auth.log (journald-only systems, WSL): skipped
    now=$(grep -cE 'Failed password|authentication failure|Invalid user' "$log")
    before=$(cat "$AUTH_COUNT" 2>/dev/null || echo "$now")
    [ "$now" -lt "$before" ] && before=0     # log was rotated
    [ "$now" -gt "$before" ] && event failed-login "$((now - before)) new failed login attempt(s)"
    echo "$now" > "$AUTH_COUNT"
}

# 2) listening ports: "proto address:port" lines; anything not in the baseline is new
list_ports() { ss -Htuln | awk '{print $1, $5}' | sort -u; }
check_ports() {
    local new
    [ -s "$PORTS_BASE" ] || { list_ports > "$PORTS_BASE"; return 0; }
    new=$(comm -13 "$PORTS_BASE" <(list_ports))
    if [ -n "$new" ]; then
        event new-port "new listening port: $(echo "$new" | tr '\n' ' ')"
        list_ports > "$PORTS_BASE"           # remember it, so we warn once
    fi
}

# 3) high-CPU processes whose name is not in the allowlist
#    note: ps %cpu = CPU time / process lifetime. For a process that started a second ago this
#    number jumps around, so we ignore processes younger than 30 seconds (etimes = age in seconds).
check_processes() {
    local pid name cpu age
    while read -r pid name cpu age; do
        [ "$age" -lt 30 ] && continue
        awk -v c="$cpu" -v t="$GUARD_CPU" 'BEGIN {exit !(c >= t)}' || continue
        grep -qxF "$name" "$ALLOWLIST" 2>/dev/null && continue
        grep -q "|unknown-process|$name (pid $pid)" "$EVENTS" && continue   # already reported
        event unknown-process "$name (pid $pid) uses ${cpu}% CPU"
    done < <(ps -eo pid=,comm=,%cpu=,etimes= --sort=-%cpu | head -n 5)
}

# 4) changed files: sha256sum now vs the baseline taken at the first run
check_files() {
    local f existing=()
    for f in "${WATCH_FILES[@]}"; do [ -r "$f" ] && existing+=("$f"); done
    [ ${#existing[@]} -eq 0 ] && return 0
    [ -s "$FILES_BASE" ] || { sha256sum "${existing[@]}" > "$FILES_BASE"; return 0; }
    # sha256sum -c prints "file: FAILED" for every file whose content changed
    while read -r changed; do
        event changed-file "file changed: ${changed%%:*}"
    done < <(sha256sum -c "$FILES_BASE" 2>/dev/null | grep -v ': OK$')
    sha256sum "${existing[@]}" > "$FILES_BASE"
}

write_page_data() {
    local now scared=false recent
    now=$(date +%s)
    [ $((now - LAST_EVENT)) -lt "$SCARED_SECONDS" ] && scared=true
    # last 5 events as a JSON array of strings (quotes removed to keep the JSON valid)
    recent=$(tail -n 5 "$EVENTS" | tr -d '"\\' | awk '{printf "%s\"%s\"", (NR > 1 ? "," : ""), $0}')
    cat > "$GUARD_JS.tmp" <<EOF
SYSPET.guard = { "epoch": $now, "scared": $scared, "last_event": $LAST_EVENT, "events": [$recent] };
EOF
    mv "$GUARD_JS.tmp" "$GUARD_JS"
}

LAST_EVENT=0
echo "SysPet guard dog started, checking every ${GUARD_EVERY}s" >&2
while true; do
    check_failed_logins
    check_ports
    check_processes
    check_files
    write_page_data
    [ "${1:-}" = "--once" ] && break
    sleep "$GUARD_EVERY"
done
