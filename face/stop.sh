#!/usr/bin/env bash
# SysPet - stop the background loops that start.sh started (only those, by their pid).
cd "$(dirname "$0")" || exit 1
[ -s logs/pids ] || { echo "SysPet is not running"; exit 0; }
kill $(cat logs/pids) 2>/dev/null
: > logs/pids
echo "SysPet stopped"
