#!/usr/bin/env bash
# Runs ONE stress-diary experiment on your own machine and saves the evidence:
# the exact commands, start/end times, and the matching history lines.
# You still take the screenshot yourself (pet page with user@host visible) while it runs.
#
# usage:  ./experiment.sh cpu  <your-name>
#         ./experiment.sh disk <your-name>
#         ./experiment.sh mem  <your-name>    (you open tabs/programs yourself during the 2 minutes)
# needs:  ./start.sh running. Run it from the syspet/ folder.

set -eu
KIND=${1:?cpu, disk or mem}
WHO=${2:?your name}
cd "$(dirname "$0")/../.." || exit 1          # always work from the syspet/ folder
DIR="evidence/stress-diary/$WHO"
mkdir -p "$DIR"
OUT="$DIR/$KIND-$(date +%Y%m%d-%H%M%S).md"
DURATION=120

start=$(date +%s)
echo "# $KIND experiment - $WHO" > "$OUT"
echo "- machine: $(whoami)@$(hostname), $(uname -sr)" >> "$OUT"
echo "- start: $(date -Iseconds)" >> "$OUT"

case $KIND in
  cpu)
    echo "- command: \`yes > /dev/null &\` x $(nproc) (one per core), killed after ${DURATION}s" >> "$OUT"
    pids=()
    for _ in $(seq "$(nproc)"); do yes > /dev/null & pids+=($!); done
    echo "CPU stress running for ${DURATION}s - take your screenshot of the pet now!"
    sleep "$DURATION"; kill "${pids[@]}" ;;
  disk)
    echo "- command: \`fallocate -l 1G big.tmp\`, deleted after ${DURATION}s" >> "$OUT"
    fallocate -l 1G big.tmp
    echo "1 GB file created - take your screenshot now!"
    sleep "$DURATION"; rm -f big.tmp ;;
  mem)
    echo "- command: (manual) opened many tabs/programs for ${DURATION}s" >> "$OUT"
    echo "Open many tabs or programs NOW. Recording for ${DURATION}s..."
    sleep "$DURATION" ;;
  *) echo "unknown experiment: $KIND"; exit 1 ;;
esac

sleep 30                       # also record 30 s of recovery
end=$(date +%s)
echo "- end: $(date -Iseconds)" >> "$OUT"
{
  echo
  echo "## History lines (from 30 s before to the end)"
  echo '```'
  awk -F, -v a=$((start - 30)) -v b="$end" 'NR == 1 || ($2 >= a && $2 <= b)' data/history.csv
  echo '```'
  echo
  echo "## Alerts during the experiment"
  echo '```'
  awk -F'|' -v a="$(date -d @$start -Iseconds)" '$1 >= a' data/alerts.log
  echo '```'
  echo
  echo "## Screenshot"
  echo "TODO: add your screenshot here (user@host visible at the top of the page), e.g. ![$KIND]($KIND.png)"
  echo
  echo "## What we saw (in your own words)"
  echo "TODO: idle value, peak value, how fast the pet reacted -> which threshold this suggests"
} >> "$OUT"
echo "saved $OUT"
