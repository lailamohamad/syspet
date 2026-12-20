#!/usr/bin/env bash
# SysPet - start everything in the background (no Docker needed).
#   ./start.sh      then open web/index.html in a browser
#   ./stop.sh       stops it again
# Each part runs as its own background loop. Their screen output goes to logs/<part>.log,
# and their process ids are saved in logs/pids so stop.sh can kill exactly them.

cd "$(dirname "$0")" || exit 1
mkdir -p data logs

if [ -s logs/pids ] && kill -0 $(cat logs/pids) 2>/dev/null; then
    echo "SysPet is already running (./stop.sh first)"; exit 1
fi

# check the commands we need, so a missing one fails loudly here and not silently later
for cmd in awk df ps ss sha256sum hostname; do
    command -v "$cmd" > /dev/null || { echo "missing command: $cmd"; exit 1; }
done

: > logs/pids
start_part() {   # start_part NAME SCRIPT
    if [ -f "$2" ]; then
        nohup bash "$2" > "logs/$1.log" 2>&1 &
        echo $! >> logs/pids
        echo "started $1 (pid $!)   log: logs/$1.log"
    else
        echo "skipped $1: $2 not found (not merged yet?)"
    fi
}

start_part collector collector/collect.sh
start_part brain     brain/predict.sh
start_part guard     guard/guard.sh
source config/syspet.env
[ -n "$PEERS" ] && start_part share share.sh

echo
echo "open in a browser:  file://$PWD/web/index.html"
