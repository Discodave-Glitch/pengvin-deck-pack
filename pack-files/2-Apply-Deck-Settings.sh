#!/usr/bin/bash
# PengVIn Steam Deck settings: applies the tuned Deck config from deck-settings.toml.
# Safe to run again: it backs up any existing config first and restores it if validation fails.
set -Euo pipefail
cd -- "$(dirname -- "$0")"
pack="$PWD"
cfg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/PengVIn"
cfg="$cfg_dir/config.toml"
pengvin="$HOME/.local/share/PengVIn/current/pengvin"
stamp=$(date +%Y%m%d-%H%M%S)
say(){ printf '\n== %s\n' "$*"; }
fail(){ printf '\nSTOPPED: %s\n' "$*"; exit 1; }
box(){ distrobox enter -n pengvin -- "$@"; }

echo "PengVIn  |  Steam Deck settings"

say "Checking PengVIn is installed"
command -v distrobox >/dev/null || fail "distrobox is missing. Run 1-Install-PengVIn first."
podman container exists pengvin 2>/dev/null || fail "The 'pengvin' container doesn't exist. Run 1-Install-PengVIn first."
[[ -x "$pengvin" ]] || fail "PengVIn isn't built yet ($pengvin). Run 1-Install-PengVIn first."
[[ -f "$pack/deck-settings.toml" ]] || fail "deck-settings.toml is missing from the pack folder."
pgrep -f '^[^ ]*/PengVIn/[^ ]*/pengvin( |$)' >/dev/null && fail "PengVIn is running. Quit it (and its launcher) first, then run this again."
echo "OK"

# A Legion Go and a ROG Ally (PACK_HANDHELD) keep the older presets until the new ones are tested there.
presets=(recommended quick steady original); [[ -z "${PACK_HANDHELD:-}" ]] || presets=(recommended alternative basic)

say "Choosing the game folder"
game=""
if [[ -f "$cfg" ]]; then game=$(sed -n 's/^game = "\(.*\)"$/\1/p' "$cfg" | head -1); fi
if [[ -n "${1:-}" ]]; then game="$1"; fi
if [[ -z "$game" || ! -f "$game/game_scarlett_master.exe" ]]; then
    if command -v kdialog >/dev/null && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
        game=$(kdialog --title "Choose the game folder (it holds game_scarlett_master.exe)" --getexistingdirectory "$HOME") || fail "No folder chosen."
    else
        read -r -p "Full path of the game folder (holds game_scarlett_master.exe): " game
    fi
fi
game="${game%/}"
[[ -f "$game/game_scarlett_master.exe" && -f "$game/shaders.rpf" ]] || fail "$game doesn't hold game_scarlett_master.exe and shaders.rpf."
[[ "$game" != *'"'* && "$game" != *'\'* ]] || fail "The folder path can't contain quotes or backslashes."
echo "Game: $game"

say "Checking graphics memory (BIOS UMA frame buffer)"
vram=0
for f in /sys/class/drm/card*/device/mem_info_vram_total; do
    [[ -r $f ]] && vram=$(( $(cat "$f") / 1048576 )) && break
done
echo "Graphics memory: ${vram} MiB"
low_vram=0
if (( vram > 0 && vram < 3500 )); then
    low_vram=1
    cat <<'EOT'
WARNING: these settings were tuned with 4 GB of graphics memory. With 1 GB the game runs
out of memory, stutters and slows down. Strongly recommended: power off, hold Volume Up +
Power, choose Setup Utility -> Advanced -> UMA Frame Buffer Size -> 4G -> Save & Exit.
For now, a lighter low-memory version of the settings will be applied.
EOT
fi

say "Writing the settings"
mkdir -p "$cfg_dir"
backup=""
if [[ -f "$cfg" ]]; then backup="$cfg.bak-pack-$stamp"; cp -p "$cfg" "$backup"; echo "Old config backed up to $backup"; fi
tmp="$cfg.new-$stamp"
{ printf 'game = "%s"\n\n' "$game"; if [[ -n "${PACK_HANDHELD:-}" ]]; then cat "$pack/deck-settings.toml"; else sed '/^# RECOMMENDED: /,$d' "$pack/deck-settings.toml"; sed '1,/^$/d' "$pack/deck-presets.toml"; fi; } > "$tmp"
# The PULSE_SERVER line silences a DualSense controller's own speaker.
[[ -z "${PACK_DUALSENSE:-}" ]] || sed -i '/^PULSE_SERVER = /d' "$tmp"
# The ROG Ally's screen is 16:9, a little wider than the Deck's.
[[ -z "${PACK_ALLY:-}" ]] || sed -i 's/^output = .*/output = "1280x720"/' "$tmp"
if (( low_vram )); then
    sed -i -e 's/^texture_detail = .*/texture_detail = "quarter"/' \
           -e 's/^texture_quality = .*/texture_quality = "low"/' \
           -e 's/^vehicle_max_texture_quality = .*/vehicle_max_texture_quality = "low"/' \
           -e 's/^upscaler_quality = .*/upscaler_quality = "ultra_performance"/' "$tmp"
    echo "Low-memory changes: quarter textures, low texture quality, FSR Ultra Performance."
fi

# Stable 0.3.1 doesn't know fast_simulation and refuses a config that has it.
if ! grep -aq fast_simulation "$pengvin"; then
    sed -i -e '/^fast_simulation = /d' -e '/^\[profile\.[a-z-]*\.title\]$/d' "$tmp"
    echo "This PengVIn build has no fast_simulation setting (the nightly does), so it was left out."
fi

say "Audio crackle fix (pipewire-alsa in the container)"
# An old package list asks for files the servers no longer have, so refresh it and update the box if the quick way fails.
if ! box pacman -Q pipewire-alsa >/dev/null 2>&1 && ! box sudo -n pacman -S --noconfirm --needed pipewire-alsa >/dev/null 2>&1 </dev/null; then
    echo "Updating the build box first. This can take a few minutes."
    alsa_out=$(box sudo -n pacman -Syu --noconfirm --needed pipewire-alsa 2>&1 </dev/null) || { echo "What it said:"; tail -n 12 <<<"$alsa_out"; }
fi
if box pacman -Q pipewire-alsa >/dev/null 2>&1; then
    echo "pipewire-alsa is installed. The 50 ms audio buffer fix stays on."
else
    echo "Couldn't install pipewire-alsa, so the audio fix is left out (sound would otherwise go silent)."
    python3 -I - "$tmp" <<'PY'
import sys, re
p = sys.argv[1]; s = open(p).read()
s = re.sub(r'\n# Audio crackle fix[^\n]*\n\[driver\.env\]\n(?:[A-Z_]+ = [^\n]*\n?)*', '\n', s)
open(p, 'w').write(s)
PY
fi
mv -f "$tmp" "$cfg"; chmod 600 "$cfg"

say "Validating every profile with PengVIn (a launch from Steam refuses any conflict)"
audio_on=0; grep -q '^PULSE_SERVER = ' "$cfg" && audio_on=1
for prof in default "${presets[@]}"; do
    # </dev/null: under timeout, distrobox would freeze waiting for the terminal.
    out=$(timeout 180 distrobox enter -n pengvin -- "$pengvin" run --config "$cfg" --profile "$prof" --dry-run 2>&1 </dev/null | sed 's/\x1b\[[0-9;]*m//g') && rc=0 || rc=$?
    # A setting that newer builds have dropped or renamed is only a note: PengVIn carries on without it.
    bad=$(grep -E ' (WARN|ERROR) |^error|Choose FSR' <<<"$out" | grep -v ' WARN pengvin::settings::retired: ' | head -10)
    if (( audio_on )) && ! grep -q '^ *PULSE_SERVER=/nonexistent' <<<"$out"; then bad+=$'\n'"audio fix not applied"; fi
    if [[ -n "$bad" ]] || ! grep -q 'display.upscaler = ' <<<"$out"; then
        echo "Profile $prof:"; echo "$bad"
        echo "What PengVIn said (exit code $rc; 124 means it never answered):"; { grep -iE '^ *(problem|error)' <<<"$out" || tail -15 <<<"$out"; } | head -20
        if [[ -n "$backup" ]]; then cp -p "$backup" "$cfg"; echo "Your old config was put back."; else rm -f "$cfg"; fi
        fail "PengVIn didn't accept the settings (see above)."
    fi
    printf '  %-12s OK  %s\n' "$prof" "$(grep -E 'display\.output ' <<<"$out" | sed 's/  */ /g; s/^ //')"
done
(( audio_on )) && echo "Audio fix active in all profiles."
echo "Settings accepted."

say "Steam launcher script"
mkdir -p "$HOME/.local/bin"
if [[ -f "$HOME/.local/bin/pengvin-steam.sh" ]] && ! cmp -s "$pack/pengvin-steam.sh" "$HOME/.local/bin/pengvin-steam.sh"; then
    echo "An existing ~/.local/bin/pengvin-steam.sh was left as it is."
else
    install -m 755 "$pack/pengvin-steam.sh" "$HOME/.local/bin/pengvin-steam.sh"
    echo "Installed ~/.local/bin/pengvin-steam.sh"
fi
# PengVIn keeps play time and achievements under each preset's name, so the old pack's names have to move to the new ones.
python3 -I - "$cfg_dir/gui.json" "${XDG_STATE_HOME:-$HOME/.local/state}/PengVIn" "$stamp" "${PACK_PRESET:-recommended}" "${PACK_HANDHELD:-}" <<'PY4' || echo "NOTE: play time and achievements stay under the old preset names."
import json, os, shutil, sys
gui, state, stamp, pick, handheld = sys.argv[1:]
old = {"rt-clear": "recommended", "rt-clear-lite": "alternative", "low": "basic"}
gone = ("medium", "rt-fast") if handheld else ("medium", "rt-fast", "alternative", "basic")
try: was = json.load(open(gui)).get("profile")
except (OSError, ValueError, AttributeError): was = None
moves = [(was, pick)] if was in (*old, *gone) else []   # the one in use goes to the one picked now
moves += [(a, b) for a, b in old.items() if a != was]
for name, inside in (("playtime.json", None), ("achievements.json", "profiles")):
    p = os.path.join(state, name)
    if not os.path.isfile(p): continue
    d = json.load(open(p)); t = d if inside is None else d.get(inside, {}); done = []
    for a, b in moves:
        if a in t and b not in t: t[b] = t.pop(a); done.append(f"{a} -> {b}")
    if not done: continue
    shutil.copy2(p, f"{p}.bak-pack-{stamp}")
    with open(p + ".new", "w") as f: json.dump(d, f, indent=2)
    os.replace(p + ".new", p); print("Carried over", "play time:" if inside is None else "achievements:", ", ".join(done))
PY4
if [[ -n "${PACK_PRESET:-}" ]]; then   # set by START-HERE-Install-Everything
    python3 -I - "$cfg_dir/gui.json" "$PACK_PRESET" <<'PY3' || fail "Couldn't pick the preset."
import json, os, sys
p, name = sys.argv[1:]; d = json.load(open(p)) if os.path.exists(p) else {"update_channel": "unstable"}
d["profile"] = name; json.dump(d, open(p, "w"), indent=2); print("Preset picked:", name)
PY3
elif [[ -f "$cfg_dir/gui.json" ]]; then
    python3 -I - "$cfg_dir/gui.json" "${presets[@]}" <<'PY2'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
if d.get("profile") not in sys.argv[2:]:
    if d.get("profile"): print("The old pick isn't in this pack:", d["profile"])
    d["profile"] = "recommended"; json.dump(d, open(p, "w"), indent=2)
print("Profile picked in the PengVIn launcher:", d["profile"])
PY2
else
    echo "No profile picked yet: the base settings apply until you pick one in the PengVIn launcher."
fi
if [[ -s "$cfg_dir/steam-profile" ]]; then
    echo "NOTE: $cfg_dir/steam-profile forces '$(head -c 40 "$cfg_dir/steam-profile")' for Steam. Delete that file if it isn't one of ${presets[*]}."
else
    echo "Steam launches use the profile picked in the PengVIn launcher."
fi

if [[ -n "${PACK_AUTO:-}" ]]; then exit 0; fi

cat <<EOT

Done. The profiles are: ${presets[*]}. Start with recommended.
Pick one in the PengVIn launcher (it also applies to Steam launches). README.md says what each is for.
All of them output at $(sed -nE 's/^output = "(.*)"/\1/p' "$cfg" | head -1), so menu and phone text stays readable.
The audio crackle fix applies to all of them.

What every profile shares:
  - up to 15 real frames per second, with XeFG frame generation
  - fullscreen, FSR 4 and the audio crackle fix
  - performance recordings saved in ~/.local/state/PengVIn/captures

To play from Gaming Mode (first time only):
  1. Steam (Desktop Mode) -> Add a Game -> Add a Non-Steam Game -> Browse -> $HOME/.local/bin/pengvin-steam.sh
     Then in that shortcut's Properties, set Launch Options to:
       run --config "$cfg"
  2. Leave Steam's Performance menu at defaults: no frame limit, 60 Hz, no Steam FSR, no TDP cap.
  3. The first launch is slow while shaders compile.
EOT

say "Optional: LocalSend, for sending files between this Deck and a PC over Wi-Fi"
ls_id=org.localsend.localsend_app
if flatpak info "$ls_id" >/dev/null 2>&1; then
    echo "LocalSend is already installed."
else
    want=n
    if command -v kdialog >/dev/null && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
        kdialog --title "LocalSend" --yesno "Install LocalSend (free, from Flathub) to send files between this Deck and a PC over Wi-Fi?" && want=y
    else
        read -r -p "Install LocalSend (free, from Flathub) for Wi-Fi file transfer? [y/N] " want
    fi
    if [[ "$want" == [yY]* ]]; then
        flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo \
          && flatpak install --user -y --noninteractive flathub "$ls_id" \
          && echo "LocalSend installed. It's in the app menu under Internet." \
          || echo "LocalSend couldn't be installed (no internet?). You can install it later from Discover."
    else
        echo "Skipped. You can install it any time from Discover (search LocalSend)."
    fi
fi
cat <<'EOT'

How to connect a PC with LocalSend:
  1. On the PC, download LocalSend from https://localsend.org (Windows, Mac or Linux) and open it.
  2. On the Deck, in Desktop Mode, open LocalSend (app menu -> Internet).
  3. Put both on the same Wi-Fi network. Each shows the other under "Send" -> "Nearby devices".
  4. To send: pick Send -> choose files -> tap the other device. To receive: just keep
     LocalSend open on the Deck (Receive tab) and accept the request.
     Files received on the Deck go to ~/Downloads.
  If the PC doesn't appear: allow LocalSend through the Windows firewall when it asks
  (tick "Private networks"), and check both are on the same network, not a guest network.
EOT
