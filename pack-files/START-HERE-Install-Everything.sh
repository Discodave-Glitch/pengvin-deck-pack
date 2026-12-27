#!/usr/bin/bash
# One go: PengVIn's newest nightly, graphics driver, presets, audio fix, shaders,
# Steam shortcuts, then starts the game. Safe to run again: finished steps are skipped or repeated harmlessly.
set -Euo pipefail
cd -- "$(dirname -- "$0")"
pack="$PWD"
export PATH="$HOME/.radicle/bin:$HOME/.local/bin:$PATH"   # where 1-Install puts Radicle
FALLBACK=65fb330fe35c8262f0f697140990d9654611d27b   # last nightly the presets were checked on, used only if the newest won't install
PRESET=rt-clear                                  # low, medium, rt-clear or rt-fast
project="$HOME/Projects/PengVIn"
data="$HOME/.local/share/PengVIn"
pengvin="$data/current/pengvin"
cfg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/PengVIn"
cfg="$cfg_dir/config.toml"
say(){ printf '\n========== %s\n' "$*"; }
fail(){ printf '\nSTOPPED: %s\nFix that, then double-click this again. It carries on from where it got to.\n' "$*"; exit 1; }
gui(){ command -v kdialog >/dev/null && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; }
# The installed nightly's build ID, or nothing if there isn't one.
build_id(){ [[ ! -x "$pengvin" ]] || sed -nE 's/^unstable ([a-f0-9]{40})$/\1/p' "$data/current/channel" 2>/dev/null; }
box(){ distrobox enter -n pengvin -- "$@"; }
# Radicle downloads PengVIn, and it is off after every restart. PengVIn's updater can start it by itself
# only when no passphrase is needed, so start it here, where the passphrase can be typed.
start_radicle(){
    rad node status --only nid >/dev/null 2>&1 && return 0
    echo "Starting Radicle, which downloads PengVIn. If it asks for a passphrase, it's the one you"
    echo "made up when you first installed PengVIn. Forgotten it? Press Esc to skip the update."
    rad node start || return 1
    for _ in {1..20}; do rad node status --only nid >/dev/null 2>&1 && return 0; sleep 1; done
    return 0   # started, but still catching up with its network: PengVIn's updater waits for that
}
# Game files still on a PC: install and open LocalSend, then wait while they are sent over Wi-Fi.
get_files(){
    kdialog --title "PengVIn" --yes-label "Yes, they're here" --no-label "No, they're on my PC" \
      --yesno "Are your own copy's game files already on this Deck?" && return 0
    local id=org.localsend.localsend_app
    if ! flatpak info "$id" >/dev/null 2>&1; then
        echo "Installing LocalSend, which sends files from a PC over Wi-Fi."
        flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo \
          && flatpak install --user -y --noninteractive flathub "$id" || fail "LocalSend couldn't be installed. Check the Wi-Fi."
    fi
    setsid -f flatpak run "$id" >/dev/null 2>&1 </dev/null
    kdialog --title "Get the files from your PC" --ok-label "The files have arrived" --msgbox "LocalSend is opening on this Deck. Leave this box open.

1. On the PC, go to localsend.org and install the Windows program, then open it.
   Don't use the web version: it may not send whole folders.
2. Put the PC on the same Wi-Fi as this Deck.
3. On the PC, press Send, pick Folder, and choose the game folder.
4. Click this Deck's name when it shows up.
5. On this Deck, press Accept. The files go into Downloads.

Deck not showing up? If Windows asks about the firewall, allow Private networks.

Only press the button below when the transfer has finished."
}

# Keep the Deck awake while this runs.
if [[ -z "${PACK_AWAKE:-}" ]] && command -v systemd-inhibit >/dev/null; then
    export PACK_AWAKE=1
    systemd-inhibit --what=idle:sleep --who="PengVIn Deck Pack" --why="Installing" true 2>/dev/null \
      && exec systemd-inhibit --what=idle:sleep --who="PengVIn Deck Pack" --why="Installing" bash "$pack/${0##*/}" "$@"
fi

echo "PengVIn  |  Steam Deck one-click setup"
echo "Keep the Deck plugged in and this window open. The first install builds PengVIn and its"
echo "graphics driver on the Deck, so it takes a while. Questions come first, near the start."

say "1 of 7  Checks"
[[ $(id -u) != 0 ]] || fail "Run this as your normal user, not root."
[[ "${XDG_CURRENT_DESKTOP:-}" != gamescope ]] || fail "Switch to Desktop Mode first."
for c in distrobox podman git curl python3; do command -v "$c" >/dev/null || fail "$c is missing. Update SteamOS first."; done
pgrep -f '^[^ ]*/PengVIn/[^ ]*/pengvin( |$)' >/dev/null && fail "PengVIn is running. Quit the game and its launcher first."
if [[ ! -x "$pengvin" ]]; then
    free=$(df -Pk "$HOME" | awk 'NR==2{print int($4/1048576)}')
    (( free >= 40 )) || fail "Only ${free} GB free on the internal drive. Free up at least 40 GB."
fi
vram=0
for f in /sys/class/drm/card*/device/mem_info_vram_total; do [[ -r $f ]] && vram=$(( $(cat "$f") / 1048576 )) && break; done
if (( vram > 0 && vram < 3500 )); then
    fail "Graphics memory is ${vram} MB and the $PRESET preset needs 4 GB. Power off, hold Volume Up + Power, then Setup Utility -> Advanced -> UMA Frame Buffer Size -> 4G -> Save & Exit."
fi
game="${1:-}"
[[ -n "$game" || ! -f "$cfg" ]] || game=$(sed -n 's/^game = "\(.*\)"$/\1/p' "$cfg" | head -1)
if [[ ! -f "$game/game_scarlett_master.exe" ]]; then
    if gui; then get_files; fi
    if gui; then game=$(kdialog --title "Choose your game folder (it holds game_scarlett_master.exe)" --getexistingdirectory "$HOME") || fail "No game folder chosen."
    else read -r -p "Full path of your game folder (holds game_scarlett_master.exe): " game || true; fi
fi
game="${game%/}"
[[ -f "$game/game_scarlett_master.exe" && -f "$game/shaders.rpf" ]] || fail "That folder doesn't hold game_scarlett_master.exe and shaders.rpf."
echo "OK. Game folder found, ${vram} MB of graphics memory."

say "2 of 7  PengVIn's source"
if [[ -f "$project/install.sh" ]]; then
    grep -Fxq 'rid=z2K8fticzSEZb5PF9YDFk2GHY3V3b' "$project/install.sh" \
      && grep -Fxq 'delegate=z6MkkqggdCL9gzKmDcrEYVjT4NW5TbB8E6jmkrnW34sj9oih' "$project/install.sh" \
      || fail "$project isn't the PengVIn project this pack expects."
    echo "Already downloaded."
    for exe in rad radicle-node git-remote-rad; do
        command -v "$exe" >/dev/null && continue
        echo "Part of Radicle is missing ($exe). Installing it again."
        bash "$pack/1-Install-PengVIn.sh" --source-only || echo "Radicle couldn't be installed again. The reason is in the messages above."
        break
    done
else
    echo "If Radicle asks for a passphrase, choose one yourself and keep it private."
    bash "$pack/1-Install-PengVIn.sh" --source-only || fail "PengVIn's source wasn't downloaded. The reason is in the messages above. If it mentions the network, check the Wi-Fi."
fi

say "3 of 7  Newest PengVIn nightly"
nightly(){ (cd "$project" && bash ./install.sh "$@"); }
# Radicle can report success without reaching anyone. The updater then answers with the build already here.
sync_failed(){ grep -qE '✗.*(Error|Target not met)' "$synclog" && ! grep -q 'Target met' "$synclog"; }
synclog=$(mktemp) || fail "Couldn't write a temporary file. Is the drive full?"
trap 'rm -f -- "$synclog"' EXIT
code=0; tip=; not_updated=
if start_radicle; then tries="1 2 3"; else tries=; code=1; echo "Radicle didn't start, so PengVIn can't be updated."; fi
for try in $tries; do
    code=0; tip=$( { nightly --check --refresh --unstable 2>&1 1>&3 | tee "$synclog" >&2; } 3>&1 | tail -1) || code=$?
    if (( code == 0 )); then
        if [[ "$(build_id)" != "$tip" ]]; then
            echo "Installing build ${tip:0:8}."
            nightly --update --unstable || code=$?
        elif sync_failed; then
            code=20
            echo "Radicle couldn't reach anyone who has PengVIn, so there's no telling if there's a newer build."
        fi
    fi
    (( code == 20 )) || break
    echo "Network trouble, attempt $try of 3."; sleep 10
done
if (( code )) && [[ -n "$(build_id)" ]]; then
    not_updated="PengVIn was NOT updated. You still have build $(build_id | cut -c1-8)."
    printf '\n!!!!!!!!!! %s\nThe reason is in the messages above.\n' "$not_updated"
    if gui; then
        kdialog --title "PengVIn" --yes-label "Carry on without updating" --no-label "Stop" --warningyesno "$not_updated

The reason is in the other window. Carry on with the build you have?" || fail "$not_updated"
    fi
elif (( code && code != 20 )) && [[ "${tip:-}" != "$FALLBACK" ]]; then
    echo "The newest build didn't install (code $code). Trying the last one this pack was checked on, ${FALLBACK:0:8}."
    code=0; nightly --update --unstable "--restore=$FALLBACK" || code=$?
fi
[[ -n "$(build_id)" ]] || fail "The nightly didn't install (code $code). See the messages above."
[[ -n "$not_updated" ]] || echo "Installed: nightly $(build_id | cut -c1-8)."
box "$pengvin" --version || fail "The installed build doesn't start."

say "4 of 7  Graphics driver, FSR and frame generation"
# These come before the presets: PengVIn checks the presets against what is installed.
box "$pengvin" setup mesa fsr4 xefg || fail "The graphics driver step didn't finish."

say "5 of 7  Presets and audio fix"
PACK_AUTO=1 PACK_PRESET="$PRESET" bash "$pack/2-Apply-Deck-Settings.sh" "$game" || fail "The settings weren't applied."

# Anything else the chosen preset needs. Nothing to do if step 4 covered it.
box "$pengvin" setup --config "$cfg" --profile "$PRESET" || fail "The graphics driver step didn't finish."

say "6 of 7  Shaders (so the first launch doesn't have to wait)"
box "$pengvin" shaders --config "$cfg" --profile "$PRESET" compile || fail "The shaders didn't finish compiling."

say "7 of 7  Steam shortcuts"
if [[ -n "${PACK_TEST_USERDATA:-}" ]]; then   # used to test this script without touching Steam
    python3 -I "$pack/steam-shortcuts.py" "$PACK_TEST_USERDATA" "$game" "$cfg"; exit
fi
command -v steam >/dev/null || fail "Steam wasn't found."
userdata="$HOME/.local/share/Steam/userdata"
if pgrep -x steam >/dev/null; then
    if gui; then kdialog --title "PengVIn" --yesno "Steam has to restart to add the shortcuts. Close any other Steam game first.\n\nRestart Steam now?" || fail "The shortcuts weren't added. Everything else is done."
    else echo "Restarting Steam."; fi
    steam -shutdown >/dev/null 2>&1 || true
    for _ in {1..60}; do pgrep -x steam >/dev/null || break; sleep 1; done
    pgrep -x steam >/dev/null && fail "Steam didn't close. Close it yourself (Steam menu -> Exit)."
fi
id=$(python3 -I "$pack/steam-shortcuts.py" "$userdata" "$game" "$cfg") \
  || { setsid -f steam >/dev/null 2>&1 </dev/null; fail "The Steam shortcuts couldn't be added. Open Steam, sign in once, and try again."; }
echo "Added 'Grand Theft Auto VI' and 'PengVIn Launcher' to Steam. They show up in Gaming Mode under Non-Steam."

say "All done. Starting the game with $PRESET"
setsid -f steam "steam://rungameid/$id" >/dev/null 2>&1 </dev/null
echo "Steam is opening and will start the game. From now on, start it from Gaming Mode."
[[ -z "$not_updated" ]] || echo "Remember: $not_updated Double-click START-HERE to try again."
echo "To change preset, open PengVIn Launcher and pick another one."
