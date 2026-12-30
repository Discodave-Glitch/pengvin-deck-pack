# Gets PengVIn's own installer, for engine.sh. Its installer then downloads the newest build by torrent, or from
# the same web server when torrents are blocked. Nothing is used unless PengVIn's maintainer signed it.
kit="$HOME/.local/share/PengVIn-Setup"   # PengVIn's source as this pack downloaded it, kept for the next update
WEB=https://oak.radicle.garden/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git
MAINTAINER=refs/namespaces/z6MkkqggdCL9gzKmDcrEYVjT4NW5TbB8E6jmkrnW34sj9oih/refs

# $1: a folder for a bare copy. The rest: git fetch options. Leaves the signed builds in refs/heads/unstable and main.
signed_copy(){ (
    set +e
    tmp=$(mktemp -d) || exit 1; trap 'rm -rf -- "$tmp"' EXIT; to=$1; shift
    [[ -d "$to" ]] || git init -q --bare --template= "$to" || exit 1
    get(){ GIT_TERMINAL_PROMPT=0 timeout -k 3 1200 git -C "$to" -c credential.helper= -c http.followRedirects=false -c fetch.fsckObjects=true \
        -c http.lowSpeedLimit=512 -c http.lowSpeedTime=30 fetch --progress --no-tags --no-write-fetch-head "$@"; }
    # The maintainer's public key.
    printf '%s\n' '-----BEGIN PUBLIC KEY-----' 'MCowBQYDK2VwAyEAXuTCGhW0llFE1Mc4o1AM+Hi7NG7XFqrWxou2vnM0Z8o=' '-----END PUBLIC KEY-----' >"$tmp/key"
    for try in 1 2 3; do   # a release can come out between the two downloads
        (( try == 1 )) || sleep "${PACK_TEST_WAIT:-5}"
        get --depth=1 "$WEB" "+$MAINTAINER/rad/sigrefs:refs/pack/signed" || continue
        git -C "$to" cat-file blob refs/pack/signed:refs >"$tmp/refs" && git -C "$to" cat-file blob refs/pack/signed:signature >"$tmp/signature" || continue
        openssl pkeyutl -verify -pubin -rawin -inkey "$tmp/key" -sigfile "$tmp/signature" -in "$tmp/refs" || { echo "The signature didn't match, so that copy wasn't used."; continue; }
        [[ $(awk '$2 == "refs/rad/root" {print $1}' "$tmp/refs") == d46a0e37432b76d7589eca41e84a4f349a6ab68d ]] || continue
        get "$@" "$WEB" "+$MAINTAINER/heads/unstable:refs/pack/unstable" "+$MAINTAINER/heads/main:refs/pack/main" || continue
        for b in unstable main; do
            want=$(awk -v r="refs/heads/$b" '$2 == r {print $1}' "$tmp/refs")
            [[ $want =~ ^[0-9a-f]{40}$ && $(git -C "$to" rev-parse "refs/pack/$b") == "$want" ]] || { echo "That copy wasn't the signed one, so it wasn't used."; continue 2; }
        done
        for b in unstable main; do git -C "$to" update-ref "refs/heads/$b" "refs/pack/$b" || exit 1; done
        exit 0
    done
    exit 1
); }

# Leaves the newest signed source in $kit/source. An older one there still works, so that's kept if the web is down.
get_kit(){
    mkdir -p "$kit" && rm -rf -- "$kit/new" "$kit/new.git" || return 1
    if signed_copy "$kit/new.git" --depth=1 && git clone -q --template= -b unstable "file://$kit/new.git" "$kit/new" \
        && [[ -f "$kit/new/install.sh" && ! -L "$kit/new/install.sh" && -f "$kit/new/crates/pengvin-dist/Cargo.toml" ]]; then
        rm -rf -- "$kit/source" && mv -T "$kit/new" "$kit/source" || return 1
    fi
    rm -rf -- "$kit/new" "$kit/new.git"
    [[ -f "$kit/source/install.sh" ]]
}
