# "No sound at all" in Fix a problem. engine.sh loads this, so it uses its functions and settings.
# PengVIn plays silently, without an error, if the sound files in its box are damaged. Its updates only check that they're listed as installed.
fix_sound(){
    local libs="libpulse-simple.so.0 libpulse.so.0 libpipewire-0.3.so.0 libasound.so.2" want=() empty=() owner f why out line='PULSE_SERVER = "/nonexistent"' deck=
    local dirs="/usr/lib /usr/lib64 /usr/lib/x86_64-linux-gnu"
    broken(){ in_box python3 -I -c '
import ctypes, sys
bad = 0
for n in sys.argv[1:]:
    try: ctypes.CDLL(n)
    except OSError as e: bad = 1; print(e)
sys.exit(bad)' $libs 2>&1 </dev/null; }
    # Zero bytes is never right for one of these.
    empties(){ in_box find $dirs -maxdepth 1 -type f -name 'lib*.so*' -size 0 2>/dev/null </dev/null; }

    [[ -z "$box" ]] || in_box true </dev/null || problem podman "The box PengVIn runs in didn't start."
    # Keep the pack's crackle fix only where the pack uses it. Older versions put it on every device.
    [[ -z "$tuned" || -z "$box" ]] || ! grep -Fxq "$line" "$cfg" 2>/dev/null || deck=1

    echo "Checking the sound files."
    mapfile -t empty < <(empties); why=$(broken) || echo "$why"
    (( ! ${#empty[@]} )) || printf 'Empty file: %s\n' "${empty[@]}"
    if [[ -n "$box" ]]; then
        want=(libpulse libpipewire alsa-lib); [[ -z "$deck" ]] || want+=(pipewire pipewire-audio pipewire-alsa)
        for f in "${empty[@]}"; do owner=$(in_box pacman -Qoq "$f" 2>/dev/null </dev/null) && want+=("$owner"); done
        mapfile -t want < <(printf '%s\n' "${want[@]}" | sort -u)
        echo "Putting fresh copies in PengVIn's box: ${want[*]}"
        # The quick way first. Its package list may be too old, and then the box has to be updated too.
        if ! out=$(in_box sudo -n pacman -S --noconfirm --overwrite '/usr/*' "${want[@]}" 2>&1 </dev/null); then
            echo "Updating the box first. This can take a few minutes."
            out=$(in_box sudo -n pacman -Syu --noconfirm --overwrite '/usr/*' "${want[@]}" 2>&1 </dev/null) || { tail -n 12 <<<"$out"; problem sound "The sound files couldn't be downloaded."; }
        fi
    elif (( ${#empty[@]} )) || [[ -n "$why" ]]; then
        # Your own system, so only touch it when something is really damaged.
        case $kind in
            arch) set -- pacman -S --noconfirm libpulse libpipewire alsa-lib ;;
            fedora) set -- dnf reinstall -y pulseaudio-libs pipewire-libs alsa-lib ;;
            debian) set -- apt-get install -y --reinstall --no-remove libpulse0 libpipewire-0.3-0 "$(dpkg-query -W -f='${Package}\n' libasound2t64 libasound2 2>/dev/null | head -1)" ;;
        esac
        echo "Putting fresh copies of the sound files on this PC."
        admin "$@" || problem sound "The sound files couldn't be installed again."
    fi
    if ! why=$(broken); then echo "$why"; problem sound "Some sound files are still damaged."; fi
    in_box "$pengvin" --version </dev/null || problem build "PengVIn doesn't start."

    if [[ -z "$deck" ]] && grep -Fxq "$line" "$cfg" 2>/dev/null; then
        backup="$cfg.bak-pack-$(date +%Y%m%d-%H%M%S)"
        cp -p -- "$cfg" "$backup" && sed -i "\|^$line\$|d" "$cfg" || problem settings "The settings couldn't be changed."
        echo "Took out an old sound setting meant for the Deck. Your old settings were saved as $backup"
        note sound_setting removed
    fi
    echo "What this device plays sound through:"
    out=$(in_box timeout 10 pactl info 2>&1 </dev/null) && out=$(sed -n 's/^Default Sink: //p' <<<"$out") || out=
    echo "${out:-unknown}"
    [[ "$out" != auto_null ]] || note sound_output none
    echo "The sound files are fine."
}
