#!/usr/bin/env bash
# SysPet - the brain.
# Learns "normal" from the whole history, then fits a straight line (least squares trend)
# through the last PREDICT_WINDOW samples of each metric and extends it PREDICT_AHEAD_MIN
# minutes into the future. If the line crosses a threshold, the pet becomes Worried.
#
# Why a trend and not only a moving average: a moving average says where a metric IS,
# a trend says where it is GOING. A disk filling slowly (fallocate test) or a temperature
# rising has a clear slope long before it crosses the threshold.
# The moving average is still used as the starting level, so one spike does not decide alone.

set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)      # the syspet/ folder
CONFIG=${CONFIG:-$ROOT/config/syspet.env}
DATA_DIR=${DATA_DIR:-$ROOT/data}
# shellcheck source=/dev/null
source "$CONFIG"

HISTORY="$DATA_DIR/history.csv"
PREDICTION="$DATA_DIR/prediction.js"     # read by the web page
LOG="$DATA_DIR/predictions.log"

predict_once() {
    [ -s "$HISTORY" ] || { echo "no history yet"; return; }

    # 1) "normal": mean and standard deviation of CPU over the whole history
    read -r normal_cpu sd_cpu samples < <(awk -F, 'NR > 1 {n++; s += $3; q += $3 * $3}
        END {if (n == 0) {print 0, 0, 0; exit}
             m = s / n; v = q / n - m * m; if (v < 0) v = 0
             printf "%.1f %.1f %d\n", m, sqrt(v), n}' "$HISTORY")

    # 2) trend for each metric over the last window
    #    columns: 3 = cpu, 5 = mem, 6 = disk_free, 7 = temp
    #    x = seconds since the first sample of the window (small numbers keep the math precise)
    tail -n "$PREDICT_WINDOW" "$HISTORY" | awk -F, \
        -v ahead=$((PREDICT_AHEAD_MIN * 60)) \
        -v cpu_t="$CPU_TIRED" -v disk_t="$DISK_FREE_HUNGRY" -v temp_t="$TEMP_FEVER" \
        -v normal="$normal_cpu" -v sd="$sd_cpu" -v mins="$PREDICT_AHEAD_MIN" '
    $1 == "iso_time" { next }
    {
        if (n == 0) x0 = $2
        x = $2 - x0; n++
        for (c = 3; c <= 7; c++) {
            if ($c == "NA") continue
            k[c]++; sx[c] += x; sy[c] += $c; sxx[c] += x * x; sxy[c] += x * $c; last[c] = $c
        }
    }
    # level = moving average, slope = least squares; future = level + slope * (time from window middle)
    function future(c,   m, d, slope, mx) {
        if (k[c] < 5) return "NA"
        m = sy[c] / k[c]; mx = sx[c] / k[c]
        d = k[c] * sxx[c] - sx[c] * sx[c]
        slope = (d == 0) ? 0 : (k[c] * sxy[c] - sx[c] * sy[c]) / d
        SLOPE[c] = slope * 60                    # per minute, for the reason text
        AVG[c] = m
        return m + slope * (x - mx + ahead)
    }
    END {
        if (n < 5) { print "false|not enough samples yet (" n+0 ")|none|null"; exit }
        cpu = future(3); disk = future(6); temp = future(7)
        worried = "false"; metric = "none"; value = "null"
        reason = sprintf("all fine: CPU avg %.0f%% (normal %.0f+-%.0f%%), disk free trend %+.2f%%/min", AVG[3], normal, sd, SLOPE[6])

        # Only predict trouble that has NOT happened yet (if it already happened, the real mood shows it)
        if (disk != "NA" && disk <= disk_t && last[6] > disk_t) {
            worried = "true"; metric = "disk"; value = sprintf("%.1f", disk)
            reason = sprintf("free disk is falling %.2f%%/min; in %d min it will be %.1f%% (hungry at %s%%)", -SLOPE[6], mins, disk, disk_t)
        } else if (temp != "NA" && temp >= temp_t && last[7] < temp_t) {
            worried = "true"; metric = "temp"; value = sprintf("%.1f", temp)
            reason = sprintf("temperature is rising %.2fC/min; in %d min it will be %.1fC (fever at %sC)", SLOPE[7], mins, temp, temp_t)
        } else if (cpu >= cpu_t && last[3] < cpu_t && AVG[3] > normal + 2 * sd) {
            # CPU is noisy, so also require the average to be clearly above normal (2 standard deviations)
            worried = "true"; metric = "cpu"; value = sprintf("%.1f", cpu)
            reason = sprintf("CPU avg %.0f%% is far above normal %.0f%% and rising %.1f%%/min; in %d min about %.0f%% (tired at %s%%)", AVG[3], normal, SLOPE[3], mins, cpu, cpu_t)
        }
        print worried "|" reason "|" metric "|" value
    }' > "$DATA_DIR/.brain.tmp"

    IFS='|' read -r worried reason metric value < "$DATA_DIR/.brain.tmp"
    rm -f "$DATA_DIR/.brain.tmp"

    # was the pet already worried last time? (so we alert once, not every minute)
    was_worried=false
    grep -q '"worried": true' "$PREDICTION" 2>/dev/null && was_worried=true

    now=$(date +%s)
    cat > "$PREDICTION.tmp" <<EOF
SYSPET.prediction = { "epoch": $now, "worried": $worried, "metric": "$metric", "predicted": $value,
  "ahead_minutes": $PREDICT_AHEAD_MIN, "normal_cpu": $normal_cpu, "normal_cpu_sd": $sd_cpu,
  "samples": $samples, "reason": "$reason" };
EOF
    mv "$PREDICTION.tmp" "$PREDICTION"

    line="$(date -Iseconds)|worried=$worried|$reason"
    echo "$line" >> "$LOG"
    echo "$line"                                      # the brain prints its prediction with a reason
    if [ "$worried" = true ] && [ "$was_worried" = false ]; then
        echo "$(date -Iseconds)|PREDICT|$metric|$reason" >> "$DATA_DIR/alerts.log"
    fi
}

if [ "${1:-}" = "--once" ]; then predict_once; exit; fi
while true; do predict_once; sleep "$PREDICT_EVERY"; done
