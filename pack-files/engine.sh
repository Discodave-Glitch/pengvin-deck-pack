#!/usr/bin/bash
# Does the whole install. setup.py (the window) runs it, and it also works alone in a terminal.
# Every choice ends the same way: the game and PengVIn Launcher in Steam and on the desktop, with pictures.
# DEVICE=deck|machine|legion|ally|pc  GAME=folder  NVIDIA_OK=1  KEEP_SETTINGS=1  DUALSENSE=1  UI=1 (set by the window)
set -Euo pipefail
cd -- "$(dirname -- "$(readlink -f -- "$0")")" || exit 1
pack="$PWD"
export PATH="$HOME/.radicle/bin:$HOME/.cargo/bin:$HOME/.local/bin:$PATH"
FALLBACK=65fb330fe35c8262f0f697140990d9654611d27b   # used only if the newest nightly won't install
UI=${UI:-}; GAME=${GAME:-${1:-}}; KEEP_SETTINGS=${KEEP_SETTINGS:-}; NVIDIA_OK=${NVIDIA_OK:-}
SYS=${PACK_TEST_SYS:-}   # a pretend / for tests
project="$HOME/Projects/PengVIn"; data="$HOME/.local/share/PengVIn"; pengvin="$data/current/pengvin"
cfg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/PengVIn"; cfg="$cfg_dir/config.toml"
pw=; if [[ -n "$UI" ]]; then exec 4<&0 </dev/null; IFS= read -r pw <&4; else exec 4<&0; fi   # the Radicle passphrase, sent by the window. Never exported to the build.

. "$pack/radicle-wait.sh"
step(){ [[ -z "$UI" ]] || printf '@@STEP %s\n' "$1"; printf '\n========== %s of 7  %s\n' "$1" "$2"; }
note(){ [[ -z "$UI" ]] || printf '@@RESULT %s\n' "$*"; }
problem(){ [[ -z "$UI" ]] || printf '@@PROBLEM %s|%s\n' "$1" "$2"; printf '\nSTOPPED: %s\nFix that, then open START-HERE again. It carries on from where it got to.\n' "$2"; exit 1; }
ask(){ local a; if [[ -n "$UI" ]]; then printf '@@ASK %s|%s\n' "$1" "$2"; else printf '%s [y/n] ' "$2"; fi; read -r a <&4 && [[ $a == y* ]]; }
build_id(){ [[ ! -x "$pengvin" ]] || sed -nE 's/^unstable ([a-f0-9]{40})$/\1/p' "$data/current/channel" 2>/dev/null; }
admin(){ if [[ -n "${PACK_TEST_ROOT:-}" ]]; then command $PACK_TEST_ROOT "$@"; elif [[ -n "$UI" ]] && command -v pkexec >/dev/null; then pkexec "$@"; else sudo "$@"; fi; }
rad_pw(){ if [[ -n "$pw" ]]; then RAD_PASSPHRASE="$pw" "$@"; else "$@"; fi; }

# What is this machine?
ID=; ID_LIKE=; PRETTY_NAME=; [[ ! -r $SYS/etc/os-release ]] || . "$SYS/etc/os-release"
product=$(cat "$SYS/sys/class/dmi/id/product_name" 2>/dev/null) || product=
family=$(cat "$SYS/sys/class/dmi/id/product_family" 2>/dev/null) || family=
version=$(cat "$SYS/sys/class/dmi/id/product_version" 2>/dev/null) || version=
go=
case "$product|$family|$version" in
    Jupiter*|Galileo*) real=deck ;;
    Fremont*) real=machine ;;
    *"Legion Go"*|83E1*|83L3*|83N0*|83N1*|83N6*|83Q2*|83Q3*) real=legion go=1 ;;
    *ROG*Ally*|*RC71L*|*RC72LA*|*RC73YA*|*RC73XA*) real=ally go=1 ;;
    *) real=pc ;;
esac
DEVICE=${DEVICE:-$real}
amd=0 nvidia=0 vram=0
for d in "$SYS"/sys/class/drm/card[0-9]*/device; do
    [[ -r $d/vendor ]] || continue
    case $(<"$d/vendor") in
        0x1002) amd=1; v=0; [[ ! -r $d/mem_info_vram_total ]] || v=$(( $(<"$d/mem_info_vram_total") / 1048576 )); (( v <= vram )) || vram=$v ;;
        0x10de) nvidia=1 ;;
    esac
done
# A PC with an NVIDIA card often has small AMD graphics in its processor too.
gpu=none; if (( nvidia && (!amd || vram < 3500) )) && [[ $real == pc ]]; then gpu=nvidia; elif (( amd )); then gpu=amd; fi
box=; [[ $ID != steamos && ! -e $SYS/run/ostree-booted ]] || box=1
[[ -n "$box" ]] || go=   # those settings are applied in the build box
tuned=; if [[ $DEVICE == deck || ( ( $DEVICE == legion || $DEVICE == ally ) && -n "$go" ) ]]; then tuned=1; fi   # the Deck settings suit a Legion Go and an Ally too
in_box(){ if [[ -n "$box" ]]; then distrobox enter -n pengvin -- "$@"; else "$@"; fi; }
if [[ ${1:-} == --detect ]]; then printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$real" "$gpu" "$vram" "${box:-0}" "$PRETTY_NAME" "${go:-0}"; exit; fi

if [[ -z "${PACK_AWAKE:-}${CHECK:-}" ]] && command -v systemd-inhibit >/dev/null; then
    ( exec systemd-inhibit --what=idle:sleep --who="PengVIn Setup" --why="Installing" tail --pid=$$ -f /dev/null ) >/dev/null 2>&1 &
fi

# Radicle is only needed for the download. Left alone it can keep the processor busy, so it's closed after that,
# but only when this pack opened it. The file remembers that for the next try, if this one stops early.
ours="$pack/logs/radicle-ours"
node_pid(){ pgrep -u "$(id -u)" -x radicle-node | head -1; }
theirs=$(node_pid) || theirs=; [[ -z "$theirs" || "$theirs" != "$(cat "$ours" 2>/dev/null)" ]] || theirs=
remember_radicle(){ local n; [[ -z "$theirs" ]] && n=$(node_pid) && [[ -n "$n" ]] && mkdir -p "$pack/logs" && printf '%s\n' "$n" >"$ours"; }
close_radicle(){
    [[ -z "$theirs" && -n "$(node_pid)" ]] || return 0
    echo "The download is done. Closing Radicle."
    timeout -k 2 15 rad node stop >/dev/null 2>&1 </dev/null || true; rm -f -- "$ours"
}
trap 'remember_radicle || true' EXIT

step 1 "Checks"
[[ $(id -u) != 0 ]] || problem root "Run this as your normal user, without sudo."
[[ $(uname -m) == x86_64 ]] && grep -qw avx2 /proc/cpuinfo || problem cpu "This processor isn't supported. PengVIn needs AVX2."
[[ "${XDG_CURRENT_DESKTOP:-}" != gamescope ]] || problem gaming "Switch to Desktop Mode first."
echo "Chosen: $DEVICE. This is: $real, $gpu graphics, ${PRETTY_NAME:-Linux}."
pgrep -u "$(id -u)" -f '^[^ ]*/PengVIn/[^ ]*/pengvin( |$)' >/dev/null && problem running "PengVIn or the game is open. Quit it first."
kind=   # checked first, so nobody copies a whole game for nothing
if [[ -z "$box" ]]; then
    kind=; for f in $ID $ID_LIKE; do case $f in
        arch|cachyos|manjaro|endeavouros) kind=arch; break ;; fedora|nobara|rhel|centos) kind=fedora; break ;; debian|ubuntu|linuxmint|pop) kind=debian; break ;; esac; done
    [[ -n "$kind" ]] || problem distro "${PRETTY_NAME:-This system} isn't one this can set up. Ubuntu, Fedora, Arch, Bazzite and SteamOS types work."
fi
if [[ ! -x "$pengvin" ]]; then
    free=$(df -Pk "$HOME" | awk 'NR==2{print int($4/1048576)}')
    (( free >= ${PACK_TEST_NEED:-40} )) || problem space "Only ${free} GB free on the drive with your home folder. The install needs 40 GB."
fi
if [[ "${CHECK:-}" == sound ]]; then [[ -x "$pengvin" ]] || problem build "PengVIn isn't installed yet."; . "$pack/fix-sound.sh"; fix_sound; exit 0; fi
if [[ $DEVICE == deck || ( -n "$tuned" && -z "$KEEP_SETTINGS" ) ]] && (( vram > 0 && vram < 3500 )); then problem vram "Graphics memory is set to $(( (vram+512)/1024 )) GB. These settings need 4 GB."; fi
if [[ $gpu == nvidia && -z "$NVIDIA_OK" ]]; then
    ask nvidia "NVIDIA is early testing: it can freeze or restart the whole PC, and this pack hasn't been tested on it. Try it anyway?" || problem nvidia-no "Stopped, because NVIDIA support is only early testing."
fi
if [[ $gpu == none ]]; then
    ask nogpu "No supported graphics card was found. PengVIn needs an AMD RX 6000 or newer. Carry on anyway?" || problem nogpu "No supported graphics card was found."
fi
[[ "${CHECK:-}" != device ]] || exit 0
[[ -n "$GAME" || ! -f "$cfg" ]] || GAME=$(sed -n 's/^game = "\(.*\)"$/\1/p' "$cfg" | head -1)
if [[ -z "$GAME" && -z "$UI" ]]; then read -r -p "Full path of your game folder: " GAME || true; fi
GAME="${GAME%/}"
[[ -f "$GAME/game_scarlett_master.exe" ]] || problem folder "That folder doesn't hold game_scarlett_master.exe."
[[ -f "$GAME/shaders.rpf" ]] || problem missing "shaders.rpf is missing from the game folder."
[[ "$GAME" != *'"'* && "$GAME" != *'\'* ]] || problem folder "The game folder's path can't contain quotes or backslashes."

[[ "${CHECK:-}" != game ]] || exit 0

step 2 "Tools and PengVIn's source"
missing=()
if [[ -n "$box" ]]; then
    for c in distrobox podman git curl python3; do command -v "$c" >/dev/null || problem tools "$c is missing. Update the system, then try again."; done
    # Podman makes the build box. If its processes were killed it refuses everything until it's reset or the device restarts.
    stuck(){ [[ "$("$1" ps 2>&1 </dev/null)" == *"invalid internal status"* ]]; }
    for p in "$(command -v podman)" "$HOME/.local/share/podman-static/bin/podman"; do
        [[ -x "$p" ]] && stuck "$p" || continue
        echo "Podman is stuck. Resetting it."; "$p" system migrate </dev/null || true
        # A box that was already there only starts again after a restart.
        if stuck "$p" || "$p" container exists pengvin; then problem podman "Podman, which builds PengVIn, got stuck."; fi
    done
else
    case $kind in
    debian)
        list=(git curl openssl openssh-client xz-utils unzip build-essential python3 python3-venv pkg-config cmake ninja-build flex bison
          glslang-tools libvulkan-dev libasound2-dev libxkbcommon-x11-0 libx11-6 libxcursor1 libxi6 libxrandr2 libxss1 libxshmfence1 libxcb1
          libwayland-client0 libfontconfig1 libpulse0 libpipewire-0.3-0
          libxcb1-dev libxcb-randr0-dev libx11-xcb-dev libxcb-dri3-dev libxcb-present-dev libxcb-shm0-dev libxcb-sync-dev libxshmfence-dev
          libxcb-xfixes0-dev libxrandr-dev libwayland-dev zlib1g-dev libzstd-dev libexpat1-dev libelf-dev libdrm-dev)
        have=$(dpkg-query -W -f='${db:Status-Status} ${Package}, ${Provides}\n' | sed -n 's/^installed //p' | tr ',' '\n' | awk '{print $1}')
        for p in "${list[@]}"; do grep -qxF -- "$p" <<<"$have" || missing+=("$p"); done
        get=(sh -c 'apt-get update && DEBIAN_FRONTEND=noninteractive exec apt-get install -y --no-remove "$@"' sh) ;;
    fedora)
        list=(git curl openssl openssh-clients tar xz unzip make gcc gcc-c++ python3 cmake ninja-build pkgconf-pkg-config flex bison glslang vulkan-headers
          vulkan-loader-devel alsa-lib-devel libxkbcommon-x11 libX11 libXcursor libXi libXrandr libXScrnSaver libxshmfence libxcb libwayland-client
          fontconfig pulseaudio-libs pipewire-libs libxcb-devel libX11-devel libxshmfence-devel libXrandr-devel wayland-devel zlib-devel libzstd-devel
          expat-devel elfutils-libelf-devel libdrm-devel)
        for p in "${list[@]}"; do rpm -q --quiet --whatprovides "$p" || missing+=("$p"); done; get=(dnf install -y) ;;
    arch)
        list=(git curl openssl openssh tar xz gcc make binutils pkgconf python glslang ninja cmake unzip 7zip vulkan-headers vulkan-icd-loader
          libxcb libx11 libxshmfence libxrandr wayland libpipewire libxcursor libxi libxss libxkbcommon-x11 fontconfig alsa-lib libpulse
          flex bison zlib zstd expat libelf libdrm)
        mapfile -t missing < <(pacman -T "${list[@]}"); get=(pacman -S --needed --noconfirm) ;;
    esac
    if (( ${#missing[@]} )); then
        echo "Installing ${#missing[@]} system packages: ${missing[*]}"
        note password
        admin "${get[@]}" "${missing[@]}" || problem packages "The build tools weren't installed. Your password may have been wrong, or the internet dropped."
    fi
    if ! command -v rustup >/dev/null || ! command -v cargo >/dev/null; then
        ! command -v cargo >/dev/null || problem rust "Rust is installed without rustup. Remove the system's rust and cargo packages first."
        echo "Installing Rust in your home folder."
        tmp=$(mktemp -d)
        curl --proto '=https' --tlsv1.2 -fsSL --retry 2 -o "$tmp/rustup-init" https://static.rust-lang.org/rustup/archive/1.29.4/x86_64-unknown-linux-gnu/rustup-init \
          && echo "dd881cd289f588cae10e098b675fe77e2dc66cba7246a2ef2381f33a0f363c13  $tmp/rustup-init" | sha256sum --check --status \
          && chmod 700 "$tmp/rustup-init" && "$tmp/rustup-init" -y --no-modify-path --profile minimal --default-toolchain none
        code=$?; rm -rf -- "$tmp"; (( code == 0 )) || problem internet "Rust couldn't be downloaded. Check the internet connection."
    fi
fi
if [[ -f "$project/install.sh" ]]; then
    was=$(git -C "$project" rev-parse HEAD 2>/dev/null) || was=
    if ! known_installer "$project" && use_installer "$project"; then
        [[ "$(cat "$pack/managed-clone" 2>/dev/null)" != "$was" ]] || git -C "$project" rev-parse HEAD >"$pack/managed-clone"
    fi
    known_installer "$project" || problem source "$project isn't the PengVIn project this pack expects."
fi
if [[ ! -f "$project/install.sh" ]] || ! command -v rad >/dev/null || ! command -v radicle-node >/dev/null || ! command -v git-remote-rad >/dev/null; then
    src=get-source.sh; [[ -z "$box" ]] || src=1-Install-PengVIn.sh
    [[ -z "$UI" ]] || export RAD_TTY=/dev/stdout   # no terminal behind the window
    code=0; rad_pw bash "$pack/$src" --source-only || code=$?
    if (( code == 0 )); then :
    elif [[ -f "$project/install.sh" ]]; then echo "Radicle couldn't be repaired."
    elif (( code == 21 )); then problem passphrase "Radicle didn't start. The passphrase may be wrong."
    else problem internet "PengVIn couldn't be downloaded. Its servers may be busy, or the internet dropped."; fi
else echo "Source already here."; fi

step 3 "Newest PengVIn"
# Each compile job can take 4 GB or more, so match them to the memory: 2 on a Deck, more on a bigger PC.
jobs=$(( $(awk '/^MemTotal:/{print $2}' "${PACK_TEST_MEMINFO:-/proc/meminfo}") / 4500000 )); cores=$(nproc)
(( jobs >= 2 )) || jobs=2; (( jobs <= cores )) || jobs=$cores
installer="$project/install.sh"
nightly(){ (cd "$project" && CARGO_BUILD_JOBS=${CARGO_BUILD_JOBS:-$jobs} CARGO_TERM_PROGRESS_WHEN=always CARGO_TERM_PROGRESS_WIDTH=120 bash "$installer" "$@" ${PACK_TEST_HOST:+"--host=$PACK_TEST_HOST"}); }
start_radicle(){
    [[ -z "${PACK_TEST_HOST:-}" ]] || return 0
    rad node status --only nid >/dev/null 2>&1 && return 0
    echo "Starting Radicle, which downloads PengVIn."
    if [[ -n "$UI" ]]; then rad_pw rad node start </dev/null || return 1; else rad node start || return 1; fi
    for _ in {1..20}; do rad node status --only nid >/dev/null 2>&1 && return 0; sleep 1; done; return 0
}
restart_radicle(){ [[ -z "${PACK_TEST_HOST:-}" ]] || return 0; radicle_stop; start_radicle && radicle_settle 180; }
# Radicle can report success without reaching anyone. The updater then answers with the build already here.
# Newer ones check that for themselves, and can use the web instead.
has_web(){ grep -q '^https_seed=' "$installer"; }
sync_failed(){ ! has_web && grep -qE '✗.*(Error|Target not met)' "$synclog" && ! grep -q 'Target met' "$synclog"; }
synclog=$(mktemp) || problem space "Couldn't write a temporary file. The drive may be full."
web=$(mktemp -d) || problem space "Couldn't write a temporary file. The drive may be full."
new=; trap 'remember_radicle || true; rm -rf -- "$synclog" "$web" ${new:+"$new"}' EXIT
code=0 tip= not_updated=
if start_radicle; then tries="1 2 3"; [[ -n "${PACK_TEST_HOST:-}" ]] || radicle_settle 180 || restart_radicle || true; elif [[ -z "$(build_id)" || -z "${SKIP_UPDATE:-}" ]]; then problem passphrase "Radicle didn't start. The passphrase may be wrong."; else tries=; code=1; fi
for try in $tries; do
    code=0; tip=$( { nightly --check --refresh --unstable 2>&1 1>&3 | tee "$synclog" >&2; } 3>&1 | tail -1) || code=$?
    if (( code == 0 )); then
        if [[ "$(build_id)" != "$tip" ]]; then [[ -z "$UI" ]] || echo "@@LINKED"; echo "Installing build ${tip:0:8}."; nightly --update --unstable || code=$?
        elif sync_failed; then code=20; fi
    fi
    (( code == 20 )) || break
    echo "Network trouble, attempt $try of 3."; (( try < 3 )) || break
    # An older copy of PengVIn's installer only knows the peers. The newest one can use a normal web connection too.
    if [[ -z "${PACK_TEST_HOST:-}" ]] && ! has_web; then
        echo "Getting PengVIn's newest installer over the web."
        if web_source "$web/PengVIn"; then installer="$web/PengVIn/install.sh"; continue; fi
    fi
    sleep "${PACK_TEST_WAIT:-10}"; restart_radicle || true
done
(( code != 14 )) || problem updating "Another PengVIn update is already running, so this one couldn't start."
if (( code )) && [[ -n "$(build_id)" ]]; then
    not_updated="PengVIn wasn't updated. The version you have still works."
    printf '\n!!!!!!!!!! %s\n' "$not_updated"
    [[ -n "${SKIP_UPDATE:-}" ]] || ask not-updated "$not_updated Carry on with it?" || problem not-updated "$not_updated"
elif (( code == 20 )); then problem internet "PengVIn's servers couldn't be reached. Check the internet connection and try again."
elif (( code )) && [[ "${tip:-}" != "$FALLBACK" ]]; then
    echo "The newest build didn't install (code $code). Trying ${FALLBACK:0:8}, an earlier one that worked."
    code=0; nightly --update --unstable "--restore=$FALLBACK" || code=$?
fi
[[ -n "$(build_id)" ]] || problem build "PengVIn didn't build (code $code)."
in_box "$pengvin" --version || problem build "The installed build doesn't start."
[[ -f "$HOME/.local/share/applications/pengvin.desktop" ]] || in_box "$pengvin" install || true

close_radicle

# PengVIn won't do anything with a settings file that has something in it this version doesn't know.
if [[ -f "$cfg" ]]; then
    old="$cfg.bak-pack-$(date +%Y%m%d-%H%M%S)-old"; run=("$pengvin"); [[ -z "$box" ]] || run=(distrobox enter -n pengvin -- "$pengvin")
    if ! python3 -I "$pack/mend-settings.py" "$cfg" "$old" "${run[@]}"; then
        [[ -z "$KEEP_SETTINGS" ]] || problem settings-old "The newest PengVIn can't read your old settings."
        mv -- "$cfg" "$old" || problem settings "The old settings couldn't be moved."; echo "The old settings were moved to $old"
    fi
fi

# PengVIn's own exit codes say what kind of trouble it was: 20 is a download, 40 is the build.
driver(){
    local code said="$web/driver.log"
    in_box "$pengvin" setup "$@" 2>&1 | tee "$said"; code=${PIPESTATUS[0]}
    (( code )) || return 0
    if grep -q 'No space left on device' "$said"; then problem space "The drive filled up while the graphics driver was being made."
    elif (( code == 20 )); then problem driver-net "Part of the graphics driver didn't download."
    elif (( code == 40 )) && grep -qE 'Killed signal|signal: 9|std::bad_alloc|[Oo]ut of memory|Cannot allocate memory' "$said"; then problem driver-memory "There wasn't enough free memory to build the graphics driver."
    elif (( code == 40 )); then problem driver-build "The graphics driver didn't build."; fi
    problem driver "The graphics driver step didn't finish (code $code)."
}
step 4 "Graphics driver"
if [[ $gpu != nvidia ]]; then
    want=(mesa fsr4); [[ -z "$tuned" ]] || want+=(xefg)
    driver "${want[@]}"
else echo "NVIDIA: using the driver this PC already has."; fi

step 5 "Settings"
mkdir -p "$cfg_dir" "$HOME/.local/bin"
backup=; preset=
new="$cfg.new"
if [[ -f "$cfg" && -n "$KEEP_SETTINGS" ]] && grep -q '^game = ' "$cfg"; then
    echo "Keeping your own settings."
    GAME="$GAME" python3 -I - "$cfg" "$new" <<'PY' || problem settings "The game folder couldn't be saved in the settings."
import os, re, sys
s = open(sys.argv[1]).read(); g = os.environ["GAME"]
open(sys.argv[2], "w").write(re.sub(r'(?m)^game = .*$', lambda m: f'game = "{g}"', s, count=1))
PY
    profiles=(); set_preset=
elif [[ -n "$tuned" ]]; then
    PACK_AUTO=1 PACK_PRESET=recommended PACK_DUALSENSE=${DUALSENSE:-} PACK_ALLY=$([[ $real != ally ]] || echo 1) bash "$pack/2-Apply-Deck-Settings.sh" "$GAME" 2>&1 | tee "$synclog"
    (( ! PIPESTATUS[0] )) || { why=$(sed -nE 's/^ *problem +//p' "$synclog" | head -1); problem missing "${why:-The settings were not accepted by PengVIn.}"; }
    new=; preset=recommended
elif [[ $DEVICE == pc && $gpu == amd ]]; then
    { printf 'game = "%s"\n\n' "$GAME"; cat "$pack/pc-settings.toml"; } > "$new"
    preset=balanced; (( vram >= 9500 )) || preset=performance; profiles=(performance balanced quality)
else   # PengVIn's own settings
    printf 'game = "%s"\n' "$GAME" > "$new"; profiles=(default)
fi
if [[ -n "$new" ]]; then
    for prof in "${profiles[@]:-default}"; do
        p=(--profile "$prof"); [[ -z "$KEEP_SETTINGS" || ! -f "$cfg" ]] || p=()
        out=$(in_box "$pengvin" run --config "$new" "${p[@]}" --dry-run 2>&1 </dev/null | sed 's/\x1b\[[0-9;]*m//g')
        bad=$(grep -E ' ERROR |^error|^ *problem' <<<"$out" | head -5)
        if [[ -n "$bad" ]] || ! grep -q 'display.upscaler = ' <<<"$out"; then
            echo "${bad:-$(tail -15 <<<"$out")}"
            problem missing "$(sed -nE 's/^ *problem +//p' <<<"$bad" | head -1 | grep . || echo "PengVIn didn't accept the game folder or the settings.")"
        fi
    done
    [[ ! -f "$cfg" ]] || cmp -s "$cfg" "$new" || { backup="$cfg.bak-pack-$(date +%Y%m%d-%H%M%S)"; cp -p -- "$cfg" "$backup"; echo "Your old settings were saved as $backup"; }
    mv -f -- "$new" "$cfg"; chmod 600 "$cfg"
fi
if [[ -z "$KEEP_SETTINGS" || ! -f "$cfg_dir/gui.json" ]]; then
    python3 -I - "$cfg_dir/gui.json" "$preset" <<'PY' || problem settings "The preset couldn't be picked."
import json, os, sys
p, name = sys.argv[1:]; d = json.load(open(p)) if os.path.exists(p) else {"update_channel": "unstable"}
d.pop("profile", None)
if name: d["profile"] = name
json.dump(d, open(p, "w"), indent=2)
PY
fi
profile=(); [[ -z "$preset" ]] || profile=(--profile "$preset")
[[ $gpu == none ]] || driver --config "$cfg" "${profile[@]}"

step 6 "Shaders"
echo "This can take a while the first time. That's normal."
in_box "$pengvin" shaders --config "$cfg" "${profile[@]}" compile || { [[ $gpu != amd ]] && echo "The shaders will be made when the game first starts instead."; } \
  || problem shaders "The shaders didn't finish."

step 7 "Shortcuts and pictures"
# The same finish for every device: two apps, in Steam and on the desktop.
starter="$HOME/.local/bin/pengvin-steam.sh"
bin=${starter%/*}
# Something else may have left this folder locked, or a file with its name. Move that aside, and keep a copy of what was in it.
if [[ ( -e "$bin" || -L "$bin" ) && ! ( -d "$bin" && -w "$bin" ) ]]; then
    old="$bin.old-$(date +%Y%m%d-%H%M%S)"
    if mv -- "$bin" "$old"; then echo "$bin couldn't be written to. It was moved to $old"; mkdir -p "$bin" && [[ ! -d "$old" ]] || cp -a --no-clobber -- "$old/." "$bin/" 2>/dev/null || true; fi
fi
if [[ -f "$starter" ]] && ! cmp -s "$pack/pengvin-steam.sh" "$starter"; then
    old="$starter.bak-pack-$(date +%Y%m%d-%H%M%S)"; cp -p -- "$starter" "$old"; echo "The old start script was saved as $old"
fi
# Both shortcuts open this file, so never say it's done without it.
mkdir -p "$bin"; install -m 755 "$pack/pengvin-steam.sh" "$starter"
[[ -x "$starter" ]] && cmp -s "$pack/pengvin-steam.sh" "$starter" || problem starter "The file that starts PengVIn couldn't be saved in $bin."
steam_id=; steam_why=
userdata=${PACK_TEST_USERDATA:-}
if [[ -z "$userdata" ]]; then
    for u in "$HOME/.local/share/Steam/userdata" "$HOME/.steam/steam/userdata" "$HOME/.steam/debian-installation/userdata"; do [[ ! -d $u ]] || { userdata=$u; break; }; done
fi
while [[ -z "$userdata" ]] || ! compgen -G "$userdata/[1-9]*/config" >/dev/null; do
    if [[ -d "$HOME/snap/steam" || -d "$HOME/.var/app/com.valvesoftware.Steam" ]] && [[ -z "$userdata" ]]; then steam_why="The Snap and Flatpak versions of Steam can't start PengVIn. Install Steam from steampowered.com"
    elif command -v steam >/dev/null; then steam_why="Open Steam and sign in once"; else steam_why="Steam isn't installed. Get it from steampowered.com and sign in once"; fi
    ask steam "$steam_why, then check again. Or finish with just the desktop shortcuts." || break
    for u in "$HOME/.local/share/Steam/userdata" "$HOME/.steam/steam/userdata" "$HOME/.steam/debian-installation/userdata"; do [[ ! -d $u ]] || { userdata=$u; break; }; done
done
if [[ -n "$userdata" ]] && compgen -G "$userdata/[1-9]*/config" >/dev/null; then
    was_open=
    while pgrep -u "$(id -u)" -x steam >/dev/null; do
        ask restart-steam "Steam has to restart to add the shortcuts. Close any other game first." || {
            # An update puts PengVIn's own menu entry back, so do the desktop ones anyway, still opening the game the way they did.
            steam_id=$(sed -n 's#^Exec=steam steam://rungameid/\([0-9]*\)$#\1#p' "${XDG_DATA_HOME:-$HOME/.local/share}/applications/pengvin-pack-game.desktop" 2>/dev/null) || steam_id=
            python3 -I "$pack/desktop-shortcuts.py" "$GAME" "$cfg" "$steam_id" || problem desktop "The desktop shortcuts couldn't be added."
            problem steam-open "The Steam shortcuts weren't added, because Steam is open. Everything else is done."; }
        was_open=1; steam -shutdown >/dev/null 2>&1 || true
        for _ in {1..60}; do pgrep -u "$(id -u)" -x steam >/dev/null || break; sleep 1; done
    done
    steam_id=$(python3 -I "$pack/steam-shortcuts.py" "$userdata" "$GAME" "$cfg") || problem steam-add "The Steam shortcuts couldn't be added. Open Steam, sign in once, and try again."
    [[ -z "$was_open" ]] || env -u DEVICE -u GAME -u UI -u KEEP_SETTINGS -u NVIDIA_OK -u DUALSENSE -u SKIP_UPDATE -u LOOK setsid -f steam -silent >/dev/null 2>&1 </dev/null 4<&-   # games started from Steam mustn't see this pack's own settings
    note steam yes
else note steam no; fi
python3 -I "$pack/desktop-shortcuts.py" "$GAME" "$cfg" "$steam_id" || problem desktop "The desktop shortcuts couldn't be added."
own="PengVIn's own"; note preset "${preset:-$own}"; note build "$(build_id | cut -c1-8)"; note updated "${not_updated:-yes}"; note gpu "$gpu"
[[ -z "$UI" ]] || echo "@@DONE"
printf '\n========== All done\nThe game and PengVIn Launcher are on your desktop%s.\n' "$([[ -z "$steam_id" ]] || echo ' and in Steam, under Non-Steam in Gaming Mode')"
