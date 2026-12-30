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

# On 30 December 2026 PengVIn's installer changed how it downloads, and this pack can't drive the new one yet.
# The one just before it still fetches the newest signed build, so use that. A commit's name is a checksum of all its files.
INSTALLER=d0ee89f12dcafc020638efbb1da601cb74966a48
known_installer(){ grep -Fxq 'rid=z2K8fticzSEZb5PF9YDFk2GHY3V3b' "$1/install.sh" 2>/dev/null && grep -Fxq 'delegate=z6MkkqggdCL9gzKmDcrEYVjT4NW5TbB8E6jmkrnW34sj9oih' "$1/install.sh"; }
use_installer(){   # $1 is a copy of PengVIn's source
    ! known_installer "$1" || return 0
    # Only a download of PengVIn that nobody has changed.
    [[ -d "$1/.git" && -f "$1/crates/pengvin-dist/Cargo.toml" ]] && git -C "$1" diff --quiet HEAD -- 2>/dev/null || return 1
    echo "Getting the PengVIn installer this setup works with."
    local from
    for from in "${RAD_HOME:-$HOME/.radicle}/storage/z2K8fticzSEZb5PF9YDFk2GHY3V3b" https://oak.radicle.garden/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git; do
        ! git -C "$1" cat-file -e "$INSTALLER:install.sh" 2>/dev/null || break
        [[ "$from" == https:* || -d "$from" ]] || continue
        GIT_TERMINAL_PROMPT=0 timeout -k 3 300 git -C "$1" -c credential.helper= -c http.followRedirects=false -c fetch.fsckObjects=true -c http.lowSpeedLimit=512 -c http.lowSpeedTime=30 \
            fetch --depth=1 --no-tags --no-write-fetch-head "$from" "$INSTALLER" || true
    done
    git -C "$1" -c advice.detachedHead=false checkout -q --detach "$INSTALLER" && known_installer "$1" && git -C "$1" config pengvin-setup.signed "$INSTALLER"
}

# Some internet providers block Radicle's peers, and sometimes they're all busy. This gets the same signed
# source over a normal web connection instead, from the server PengVIn's own installer falls back to.
# Nothing is used unless PengVIn's maintainer signed it. $1 is a folder that doesn't exist yet.
web_source(){ (
    set +e
    url=https://oak.radicle.garden/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git
    from=refs/namespaces/z6MkkqggdCL9gzKmDcrEYVjT4NW5TbB8E6jmkrnW34sj9oih/refs
    command -v openssl >/dev/null || { echo "Missing openssl"; exit 1; }
    tmp=$(mktemp -d) || exit 1; trap 'rm -rf -- "$tmp"' EXIT
    get(){ GIT_TERMINAL_PROMPT=0 timeout -k 3 "$1" git -C "$2" -c credential.helper= -c http.followRedirects=false -c fetch.fsckObjects=true \
        -c http.lowSpeedLimit=512 -c http.lowSpeedTime=30 fetch --depth=1 --progress --no-tags --no-write-fetch-head "$url" "+$from/$3"; }
    # The maintainer's public key, the same one as in the project's name for them above.
    printf '%s\n' '-----BEGIN PUBLIC KEY-----' 'MCowBQYDK2VwAyEAXuTCGhW0llFE1Mc4o1AM+Hi7NG7XFqrWxou2vnM0Z8o=' '-----END PUBLIC KEY-----' >"$tmp/key"
    for try in 1 2; do   # a release can come out between the two downloads
        rm -rf -- "$1"; git init -q --template= "$1" || exit 1
        get 90 "$1" rad/sigrefs:refs/pack/signed || continue
        git -C "$1" cat-file blob refs/pack/signed:refs >"$tmp/refs" && git -C "$1" cat-file blob refs/pack/signed:signature >"$tmp/signature" || continue
        openssl pkeyutl -verify -pubin -rawin -inkey "$tmp/key" -sigfile "$tmp/signature" -in "$tmp/refs" || { echo "The signature didn't match, so that copy wasn't used."; continue; }
        [[ $(awk '$2 == "refs/rad/root" {print $1}' "$tmp/refs") == d46a0e37432b76d7589eca41e84a4f349a6ab68d ]] || continue
        want=$(awk '$2 == "refs/heads/unstable" {print $1}' "$tmp/refs"); [[ $want =~ ^[0-9a-f]{40}$ ]] || continue
        get 1200 "$1" heads/unstable:refs/pack/source || continue
        [[ $(git -C "$1" rev-parse refs/pack/source) == "$want" ]] || { echo "That copy wasn't the signed one, so it wasn't used."; continue; }
        git -C "$1" -c advice.detachedHead=false checkout -q --detach "$want" && [[ -f "$1/install.sh" && ! -L "$1/install.sh" ]] || continue
        git -C "$1" config pengvin-setup.signed "$want" && use_installer "$1" && { echo "Got PengVIn over the web. Its signature is right."; exit 0; }
    done
    rm -rf -- "$1"; exit 1
); }
