#!/usr/bin/bash
# Start PengVIn from Steam or the desktop, with the profile picked in the PengVIn launcher.
# To force one, put its name in ~/.config/PengVIn/steam-profile.
unset LD_PRELOAD LD_LIBRARY_PATH
args=("$@")
# Allow PengVIn to run the game above normal priority, so frame drops do not starve the audio. Harmless if refused.
ulimit -Se "$(ulimit -He)" 2>/dev/null || true
dir="${XDG_CONFIG_HOME:-$HOME/.config}/PengVIn"
if [[ "${args[0]:-}" == run && " ${args[*]} " != *" --profile "* && " ${args[*]} " != *" -p "* ]]; then
    name=""
    [[ -s "$dir/steam-profile" ]] && name=$(tr -cd 'A-Za-z0-9_-' < "$dir/steam-profile")
    if [[ -z "$name" && -f "$dir/gui.json" ]]; then
        name=$(python3 -I -c 'import json,sys; p=json.load(open(sys.argv[1])).get("profile"); print(p if isinstance(p,str) else "")' "$dir/gui.json" 2>/dev/null | tr -cd 'A-Za-z0-9_-')
    fi
    [[ -n "$name" ]] && args=(run --profile "$name" "${args[@]:1}")
fi
data="$HOME/.local/share/PengVIn"; cmd=("$data/current/pengvin")
# SteamOS and Bazzite types build it in a Distrobox, so it has to run there too.
if [[ $(. "${PACK_TEST_SYS:-}/etc/os-release"; echo "${ID:-}") == steamos || -e ${PACK_TEST_SYS:-}/run/ostree-booted ]]; then cmd=("$(command -v distrobox || echo /usr/bin/distrobox)" enter -n pengvin -- "${cmd[@]}"); fi
exec "${cmd[@]}" "${args[@]}" >>"$data/steam-launch.log" 2>&1
