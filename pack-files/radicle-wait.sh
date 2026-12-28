# Used by the other scripts. After starting, Radicle can spend minutes catching up with its network, and
# anything asked of it meanwhile times out. Wait until it answers quickly three times running.
radicle_settle(){
    local end=$((SECONDS + ${1:-360})) good=0 told=
    while ((good < 3)); do
        # Plain "rad node status" asks the busy part. "--only nid" is answered even when it's swamped.
        if timeout -k 2 6 rad node status >/dev/null 2>&1 </dev/null; then good=$((good + 1)); ((good == 3)) || sleep 1
        else
            good=0; [[ -n "$told" ]] || echo "Radicle is catching up with its network. This can take a few minutes."; told=1
            ((SECONDS < end)) || { echo "Radicle is still busy. Carrying on anyway."; return 1; }
            sleep "${PACK_TEST_WAIT:-4}"
        fi
    done
    [[ -z "$told" ]] || echo "Radicle is ready."
}
# Now and then Radicle gets stuck instead of catching up, and a fresh start gets the download moving.
radicle_stop(){
    echo "The download is stuck. Restarting Radicle."
    timeout -k 2 15 rad node stop >/dev/null 2>&1 </dev/null || true
    for _ in {1..5}; do pgrep -u "$(id -u)" -x radicle-node >/dev/null || return 0; sleep 1; done
    pkill -KILL -u "$(id -u)" -x radicle-node || true; sleep 1
}
