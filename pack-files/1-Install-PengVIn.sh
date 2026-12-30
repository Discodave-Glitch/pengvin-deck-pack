#!/usr/bin/bash
set -Eeuo pipefail
umask 077
cd -- "$(dirname -- "$0")"
root="$PWD"
mkdir -p logs
exec 9>setup.lock
flock -n 9 || { echo "PengVIn setup is already open.";exit 1; }
log="$root/logs/$(date +%Y%m%d-%H%M%S).log"
touch "$log"
exec > >(tee -a "$log") 2>&1
stage=preflight
scratch=
finish(){
    local result=$?
    if [[ -n "$scratch" && "$scratch" == "$root"/.download.* ]]; then rm -rf -- "$scratch";fi
    if ((result)); then
        printf '\nSetup stopped during %s (exit %s).\nLog saved in %s\n' "$stage" "$result" "$log"
    else
        printf '\nSetup command completed. Log saved in %s\n' "$log"
    fi
}
trap finish EXIT
. "$root/radicle-wait.sh"
step(){ stage="$1";printf '\n[%s] %s\n' "$(date +%T)" "$stage"; }
rid=rad:z2K8fticzSEZb5PF9YDFk2GHY3V3b
delegate=z6MkkqggdCL9gzKmDcrEYVjT4NW5TbB8E6jmkrnW34sj9oih
project="$HOME/Projects/PengVIn"
export RAD_HOME="$HOME/.radicle"
export PATH="$RAD_HOME/bin:$HOME/.local/bin:/usr/bin:/bin"
export CARGO_BUILD_JOBS=3
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_NAMESPACE
export GIT_NO_REPLACE_OBJECTS=1
echo "PengVIn  |  Steam Deck setup"
echo "This runs the third-party PengVIn installer, which can build in Distrobox."
echo "Radicle uses a peer-to-peer node. It may share the public project with peers."
step "Checking SteamOS tools"
for cmd in curl git tar xz ssh-keygen distrobox podman; do command -v "$cmd" >/dev/null || { echo "Missing $cmd";exit 1; };done
[[ $(uname -m) == x86_64 ]] && grep -qw avx2 /proc/cpuinfo || { echo "Unsupported CPU";exit 1; }
df -h "$HOME" |tail -1
# Downloaded by an earlier copy of this pack: reuse it. Its identity is checked below.
if [[ -e "$project" && ! -f "$root/managed-clone" ]];then
    head=$(git -C "$project" rev-parse HEAD) || { echo "$project exists but is not a PengVIn download. Leaving it untouched.";exit 1; }
    echo "$head" > "$root/managed-clone"
fi
if [[ ${1:-} == --check ]];then echo "Local checks passed. No downloads or installation.";exit 0;fi
if ! { command -v rad && command -v radicle-node && command -v git-remote-rad; } >/dev/null; then
    step "Downloading Radicle for Linux"
    scratch=$(mktemp -d "$root/.download.XXXXXXXX")
    url=https://files.radicle.dev/releases/latest/radicle-x86_64-unknown-linux-musl.tar.xz
    for suffix in '' .sig;do
        curl --proto '=https' --proto-redir '=https' --tlsv1.2 --fail --show-error --location --retry 2 --connect-timeout 20 --max-time 360 -o "$scratch/archive$suffix" "$url$suffix"
    done
    step "Verifying Radicle release signature"
    ssh-keygen -Y verify -f "$root/signers" -I radicle -n file -s "$scratch/archive.sig" <"$scratch/archive"
    mkdir "$scratch/verified"
    tar -xJf "$scratch/archive" --strip-components=1 -C "$scratch/verified"
    mkdir -p "$RAD_HOME/bin"
    for exe in radicle-node git-remote-rad rad;do
        [[ -f "$scratch/verified/bin/$exe" && ! -L "$scratch/verified/bin/$exe" ]] || exit 1
        if [[ -e "$RAD_HOME/bin/$exe" ]]; then
            cmp -s "$scratch/verified/bin/$exe" "$RAD_HOME/bin/$exe" || { echo "Existing $exe differs. Left unchanged.";exit 1; }
        else
            install -m 755 "$scratch/verified/bin/$exe" "$RAD_HOME/bin/$exe"
        fi
    done
fi
rad --version
step "Checking Radicle identity"
if [[ ! -f "$RAD_HOME/keys/radicle.pub" ]];then
    echo "Follow Radicle's passphrase prompts here. Never send your passphrase in chat."
    rad auth --alias pengvin-deck 9>&- >"${RAD_TTY:-/dev/tty}" 2>&1
fi
step "Starting Radicle node"
start_node(){ rad node status --only nid >/dev/null 2>&1 || rad node start 9>&- >"${RAD_TTY:-/dev/tty}" 2>&1 || rad node status --only nid >/dev/null; }
start_node || exit 21   # the passphrase, not the internet
if [[ ! -e "$project" ]];then
    step "Finding PengVIn peers and waiting for the connection"
    peers=(
        z6MkrLMMsiPWUcNPHcRajuMi9mDfYckSoJyPwwnknocNYPm7@iris.radicle.network:8776
        z6Mkmqogy2qEM2ummccUthFEaaHvyYmYBYh3dbe9W4ebScxo@rosa.radicle.network:8776
        z6MkjDYUKMUeY58Vtr8dGJrHRvnTfjKWVGCBYJDVTHXsXzm5@seed.radicle.at:8776
        z6MkmMcXpKKc9GvEsoJnxJVrUJXmQ6mjfFk4MvTZoNuvGyqB@seed1.oak.radicle.garden:8776
        z6MkrH73xTTzF5MMKrYWyu6rbSs7U6fF5TZKQWmvSab5PHkZ@seed2.oak.radicle.garden:8776
    )
    fetch_project(){
        local clone_dir
        clone_dir=$(mktemp -d "$root/clone.XXXXXXXX")
        if rad clone --scope followed --timeout 90s --signed-refs-feature-level parent "$@" "$rid" "$clone_dir/PengVIn" 9>&-;then
            ready_dir="$clone_dir"
            return 0
        fi
        rmdir "$clone_dir" 2>/dev/null || true
        return 1
    }
    ready_dir=
    # Already downloaded before: use that copy. The next step brings it up to date.
    if [[ -d "$RAD_HOME/storage/${rid#rad:}" ]];then
        echo "Radicle already has PengVIn. Using that copy."
        local_dir=$(mktemp -d "$root/clone.XXXXXXXX")
        if (cd "$local_dir" && timeout 120 rad checkout --no-confirm "$rid" 9>&-) && git -C "$local_dir/PengVIn" rev-parse -q --verify HEAD >/dev/null && [[ -f "$local_dir/PengVIn/install.sh" ]];then ready_dir="$local_dir"
        else echo "That copy isn't complete. Downloading it instead.";rm -rf -- "$local_dir";fi
    fi
    # Ask the big public servers first, then the project's own, which is sometimes down.
    dedicated=z6MkoD4tKh4U8QKLQi5c91QMrAPJNVKsXEmfXEWHnZN5YenP@seed.pengvin.dev:8776
    for round in 1 2 3;do
        [[ -z "$ready_dir" ]] || break
        ((round == 1)) || { radicle_stop; start_node || exit 21; }
        radicle_settle 180 || { radicle_stop; start_node || exit 21; radicle_settle 180 || true; }
        for peer in "${peers[0]}" "${peers[1]}" "$dedicated";do
            echo "Trying direct project fetch from ${peer#*@}"
            if timeout 40s rad node connect --timeout 30s "$peer";then
                sleep 6
                if fetch_project --seed "${peer%@*}";then break 2;fi
            fi
        done
        echo "None of those worked. Trying a normal web download."
        web_dir=$(mktemp -d "$root/clone.XXXXXXXX")
        if web_source "$web_dir/PengVIn" 9>&-;then ready_dir="$web_dir";break;fi
        rm -rf -- "$web_dir"
        for peer in "${peers[@]:2}"; do
            timeout 30s rad node connect --timeout 20s "$peer" || true
        done
        echo "Allowing peer discovery to settle."
        sleep 20
        fetch_project || true
    done
    if [[ -z "$ready_dir" ]];then
        echo "No source obtained. Checking reachability of the project host."
        curl --proto '=https' -sS --max-time 12 -o /dev/null -w 'Iris HTTPS returned %{http_code}\n' "https://iris.radicle.network/api/v1/projects/$rid" || true
        echo "No installer was run. Keep the log for diagnosis."
        exit 1
    fi
    clone_dir="$ready_dir"
    use_installer "$clone_dir/PengVIn" || { echo "PengVIn's installer couldn't be downloaded.";rm -rf -- "$clone_dir";exit 1; }
    mkdir -p "$(dirname "$project")"
    mv -T -n "$clone_dir/PengVIn" "$project"
    [[ ! -e "$clone_dir/PengVIn" ]] || exit 1
    git -C "$project" rev-parse HEAD > "$root/managed-clone"
fi
step "Checking project identity and checkout"
cd "$project"
# A copy from the web had its signature checked when it was downloaded.
[[ "$(git config pengvin-setup.signed)" == "$(git rev-parse HEAD)" ]] || rad inspect --delegates |grep -F "$delegate" || { echo "Expected project delegate not found.";exit 1; }
commit=$(git rev-parse HEAD)
[[ "$commit" == "$(cat "$root/managed-clone")" ]] || { echo "Checkout has changed. Stopping for review.";exit 1; }
git diff --quiet HEAD -- || { echo "Tracked files changed. Leaving them untouched.";exit 1; }
[[ -f install.sh && ! -L install.sh ]] && git ls-files --error-unmatch install.sh >/dev/null || exit 1
grep -Fx "rid=${rid#rad:}" install.sh >/dev/null && grep -Fx "delegate=$delegate" install.sh >/dev/null || { echo "Installer identity changed. Stopping for review.";exit 1; }
echo "PengVIn revision $commit"
if [[ ${1:-} == --source-only ]];then echo "Source ready.";exit 0;fi
step "Running PengVIn installer and launcher"
echo "Keep this window open while the project builds. SteamOS may prompt for container setup."
/usr/bin/bash ./install.sh 9>&-
