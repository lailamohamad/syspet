#!/usr/bin/env bash
# SysPet - connected laptops.
# Every SHARE_EVERY seconds, copy each friend's pet files (status, recent, prediction, guard, alerts)
# from their laptop to data/peers/<their address>/ with scp over ssh.
# The web page then shows their pet next to ours under "Friends".
#
# Needs, once:  the friend runs an ssh server (sudo apt install openssh-server)
#               and we can log in without a password (ssh-keygen, then ssh-copy-id user@address)

set -u
ROOT=$(cd "$(dirname "$0")" && pwd)
DATA_DIR="$ROOT/data"
# shellcheck source=/dev/null
source "$ROOT/config/syspet.env"

[ -n "$PEERS" ] || { echo "PEERS is empty in config/syspet.env"; exit 1; }
echo "sharing with: $PEERS (every ${SHARE_EVERY}s)"

while true; do
    for peer in $PEERS; do                    # peer = user@address
        address=${peer#*@}                    # remove everything up to the @
        mkdir -p "$DATA_DIR/peers/$address"
        # BatchMode = never ask for a password (we use keys); ConnectTimeout = give up after 3 s
        if ! scp -q -o BatchMode=yes -o ConnectTimeout=3 \
                "$peer:$PEER_DIR/*.js" "$DATA_DIR/peers/$address/" 2>/dev/null; then
            echo "$(date -Iseconds) cannot reach $peer"
        fi
    done
    sleep "$SHARE_EVERY"
done
