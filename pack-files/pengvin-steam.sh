#!/bin/bash
# Start PengVIn from Steam through its distrobox (the binary needs the container's newer glibc).
# Profile for Steam launches: the one picked in the PengVIn launcher. Steam's "--config" launch would
# otherwise ignore that pick, so this script passes it on as --profile. An override, if wanted:
# put a profile name in ~/.config/PengVIn/steam-profile. A --profile in Steam's launch options wins over both.
unset LD_PRELOAD LD_LIBRARY_PATH
# Allow PengVIn to run the game above normal priority (the Deck permits it; the soft limit starts at 0),
# so frame drops do not starve the game's audio. Harmless if the hard limit is lower.
ulimit -Se "$(ulimit -He)" 2>/dev/null || true
args=("$@")
dir="${XDG_CONFIG_HOME:-$HOME/.config}/PengVIn"
if [[ "${args[0]:-}" == run && " ${args[*]} " != *" --profile "* && " ${args[*]} " != *" -p "* ]]; then
    name=""
    [[ -s "$dir/steam-profile" ]] && name=$(tr -cd 'A-Za-z0-9_-' < "$dir/steam-profile")
    if [[ -z "$name" && -f "$dir/gui.json" ]]; then
        name=$(python3 -I -c 'import json,sys; p=json.load(open(sys.argv[1])).get("profile"); print(p if isinstance(p,str) else "")' "$dir/gui.json" 2>/dev/null | tr -cd 'A-Za-z0-9_-')
    fi
    [[ -n "$name" ]] && args=(run --profile "$name" "${args[@]:1}")
fi
exec /usr/bin/distrobox enter -n pengvin -- "$HOME/.local/share/PengVIn/current/pengvin" "${args[@]}" \
  >>"$HOME/.local/share/PengVIn/steam-launch.log" 2>&1
