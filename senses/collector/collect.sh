#!/usr/bin/env bash
# SysPet - the senses.
# Every INTERVAL seconds: read the machine's metrics, append one line to history.csv,
# raise an alert when a threshold is crossed, and write data/*.js files for the web page.
#
# Why .js files and not .json: the page is opened straight from disk (file://, no web server),
# and a browser only lets such a page load data with <script> tags. So each file is one line
# of JavaScript like:  SYSPET.status = { ... };

set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)      # the syspet/ folder, wherever it is
CONFIG=${CONFIG:-$ROOT/config/syspet.env}
DATA_DIR=${DATA_DIR:-$ROOT/data}
PROC=/proc
SYS=/sys
# shellcheck source=/dev/null
source "$CONFIG"

HISTORY="$DATA_DIR/history.csv"
RECENT="$DATA_DIR/recent.csv"      # only the last hour, so the web page loads fast
ALERTS="$DATA_DIR/alerts.log"
STATUS="$DATA_DIR/status.js"
HEADER="iso_time,epoch,cpu_pct,load1,mem_used_pct,disk_free_pct,temp_c,net_kbps,zombies"

mkdir -p "$DATA_DIR"
[ -s "$HISTORY" ] || echo "$HEADER" > "$HISTORY"
touch "$ALERTS"

CORES=$(grep -c '^processor' "$PROC/cpuinfo")
HOSTNAME_NOW=$(hostname)
HOST_USER=$(whoami)

# PEERS="mona@192.168.1.20 ali@192.168.1.21"  ->  ["192.168.1.20","192.168.1.21"]
# (share.sh copies each friend's files into data/peers/<address>/, the page reads them from there)
PEERS_JSON=$(echo "${PEERS:-}" | awk '{for (i = 1; i <= NF; i++) {sub(/.*@/, "", $i); printf "%s\"%s\"", (i > 1 ? "," : ""), $i}}')

# ---------- readers: each one prints a single number ----------

# /proc/stat first line: cpu user nice system idle iowait irq softirq steal ...
# These are counters since boot, so CPU% needs two readings: the change between them.
read_cpu_counters() {
    local _ u n s i w q sq st
    read -r _ u n s i w q sq st _ < "$PROC/stat"
    CPU_TOTAL=$((u + n + s + i + w + q + sq + st))
    CPU_IDLE=$((i + w))
}

read_load() { cut -d' ' -f1 "$PROC/loadavg"; }

# used% = (MemTotal - MemAvailable) / MemTotal
read_mem() {
    awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2}
         END {printf "%.1f", 100 * (t - a) / t}' "$PROC/meminfo"
}

# df -P prints "Use%" in column 5; free% = 100 - used%
read_disk_free() {
    df -P "$DISK_PATH" | awk 'NR==2 {gsub("%", "", $5); print 100 - $5}'
}

# REAL temperature in degrees C (never random). Two sources, the hottest value wins:
#   1. /sys/class/thermal and /sys/class/hwmon  (the kernel gives millidegrees: 45000 = 45.0 C)
#   2. the "sensors" command (package lm-sensors), lines like "Package id 0:  +45.0°C  (high = ...)"
# If neither exists (most virtual machines) we write NA, and Feverish uses the extra metric instead.
read_temp() {
    local max=-1 f t
    for f in "$SYS"/class/thermal/thermal_zone*/temp "$SYS"/class/hwmon/hwmon*/temp*_input; do
        [ -r "$f" ] || continue
        t=$(cat "$f" 2>/dev/null) || continue
        [ -n "$t" ] && [ "$t" -gt "$max" ] && max=$t
    done
    if command -v sensors > /dev/null; then
        # first "+number" on each °C line is the current value (high/crit come after it)
        t=$(sensors 2>/dev/null | awk '/°C/ && match($0, /\+[0-9]+(\.[0-9]+)?/) {
                v = substr($0, RSTART + 1, RLENGTH - 1) * 1000; if (v > m) m = v } END {printf "%d", m}')
        [ -n "$t" ] && [ "$t" -gt "$max" ] && max=$t
    fi
    if [ "$max" -le 0 ]; then echo NA; else awk -v m="$max" 'BEGIN {printf "%.1f", m / 1000}'; fi
}

# Total bytes received + sent on all interfaces except loopback
read_net_bytes() {
    awk -F'[: ]+' 'NR > 2 && $2 != "lo" {sum += $3 + $11} END {printf "%d", sum}' "$PROC/net/dev"
}

# Extra metric: processes in state Z (zombie). Needs the host's /proc (pid: host in compose).
read_zombies() {
    grep -s '^State:[[:space:]]*Z' "$PROC"/[0-9]*/status | wc -l
}

# ---------- alerts ----------
# STATE[metric] remembers whether the metric is already over its threshold,
# so we alert once when it crosses, and once when it comes back.
declare -A STATE

alert() {   # alert LEVEL METRIC MESSAGE
    local line
    line="$(date -Iseconds)|$1|$2|$3"
    echo "$line" >> "$ALERTS"
    echo "ALERT $line" >&2          # on screen (and in logs/collector.log when started by start.sh)
}

check() {   # check METRIC IS_BAD(1/0) MESSAGE
    local was=${STATE[$1]:-0}
    if [ "$2" = 1 ] && [ "$was" = 0 ]; then
        alert WARN "$1" "$3"
    elif [ "$2" = 0 ] && [ "$was" = 1 ]; then
        alert OK "$1" "$1 is back to normal"
    fi
    STATE[$1]=$2
}

# awk does the decimal comparisons, because bash only knows integers
gte() { awk -v a="$1" -v b="$2" 'BEGIN {exit !(a >= b)}' && echo 1 || echo 0; }
lte() { awk -v a="$1" -v b="$2" 'BEGIN {exit !(a <= b)}' && echo 1 || echo 0; }

json_num() { if [ "$1" = NA ]; then echo null; else echo "$1"; fi; }

# ---------- main loop ----------
read_cpu_counters; prev_total=$CPU_TOTAL; prev_idle=$CPU_IDLE
prev_net=$(read_net_bytes)
sleep "$INTERVAL"

echo "SysPet collector started on $HOSTNAME_NOW ($CORES cores), every ${INTERVAL}s" >&2

while true; do
    read_cpu_counters
    dt=$((CPU_TOTAL - prev_total)); di=$((CPU_IDLE - prev_idle))
    prev_total=$CPU_TOTAL; prev_idle=$CPU_IDLE
    cpu=$(awk -v t="$dt" -v i="$di" 'BEGIN {printf "%.1f", (t > 0 ? 100 * (t - i) / t : 0)}')

    net_now=$(read_net_bytes)
    net=$(awk -v a="$prev_net" -v b="$net_now" -v s="$INTERVAL" 'BEGIN {printf "%.1f", (b - a) / s / 1024}')
    prev_net=$net_now

    load=$(read_load)
    mem=$(read_mem)
    disk=$(read_disk_free)
    temp=$(read_temp)
    zombies=$(read_zombies)
    epoch=$(date +%s)
    iso=$(date -Iseconds)

    echo "$iso,$epoch,$cpu,$load,$mem,$disk,$temp,$net,$zombies" >> "$HISTORY"

    # thresholds
    load_per_core=$(awk -v l="$load" -v c="$CORES" 'BEGIN {printf "%.2f", l / c}')
    check cpu  "$(gte "$cpu" "$CPU_TIRED")"             "CPU ${cpu}% >= ${CPU_TIRED}%"
    check load "$(gte "$load_per_core" "$LOAD_TIRED")"  "load ${load_per_core}/core >= ${LOAD_TIRED}"
    check disk "$(lte "$disk" "$DISK_FREE_HUNGRY")"     "free disk ${disk}% <= ${DISK_FREE_HUNGRY}%"
    if [ "$temp" != NA ]; then
        check temp "$(gte "$temp" "$TEMP_FEVER")"       "temperature ${temp}C >= ${TEMP_FEVER}C"
    fi
    check zombies "$(gte "$zombies" "$ZOMBIE_FEVER")"   "${zombies} zombie processes >= ${ZOMBIE_FEVER}"

    # last hour only, for the web page (write to a temp file, then mv = the page never reads half a file)
    { echo "$HEADER"; tail -n 5000 "$HISTORY" | awk -F, -v t=$((epoch - 3600)) '$2 ~ /^[0-9]+$/ && $2 >= t'; } > "$RECENT.tmp"
    mv "$RECENT.tmp" "$RECENT"
    # the same last hour, and the last 100 alerts, as JavaScript for the page (` = JS text string)
    { printf 'SYSPET.recent = `'; cat "$RECENT"; printf '`;\n'; } > "$DATA_DIR/recent.js"
    { printf 'SYSPET.alerts = `'; tail -n 100 "$ALERTS"; printf '`;\n'; } > "$DATA_DIR/alerts.js"

    cat > "$STATUS.tmp" <<EOF
SYSPET.status = {
  "time": "$iso", "epoch": $epoch, "host": "$HOSTNAME_NOW", "user": "$HOST_USER", "cores": $CORES,
  "interval": $INTERVAL, "peers": [$PEERS_JSON],
  "cpu": $cpu, "load1": $load, "mem": $mem, "disk_free": $disk,
  "temp": $(json_num "$temp"), "net_kbps": $net, "zombies": $zombies,
  "thresholds": {
    "cpu_tired": $CPU_TIRED, "load_tired": $LOAD_TIRED, "disk_free_hungry": $DISK_FREE_HUNGRY,
    "temp_fever": $TEMP_FEVER, "zombie_fever": $ZOMBIE_FEVER,
    "sleep_cpu": $SLEEP_CPU, "sleep_minutes": $SLEEP_MINUTES
  }
};
EOF
    mv "$STATUS.tmp" "$STATUS"

    sleep "$INTERVAL"
done
