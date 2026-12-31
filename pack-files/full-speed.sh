# The Full Speed add-on for PengVIn, on handhelds. engine.sh loads this. PengVIn itself isn't changed.
# If it's switched off in PengVIn Launcher it stays off: PengVIn keeps that, and the slider's number, outside this folder.
add_full_speed(){
    local from="$pack/full-speed" mods="$data/mods" to="$data/mods/full-speed" new="$data/full-speed.new" old="$data/full-speed.old" f same=1
    case $DEVICE/$real in
        deck/deck|deck/pc|legion/legion|ally/ally) ;;
        */pc) [[ -n "$box" ]] && compgen -G "$SYS/sys/class/power_supply/BAT*" >/dev/null || return 0 ;;   # another handheld: SteamOS or Bazzite, with a battery
        *) return 0 ;;
    esac
    for f in mod.toml libfull_speed.so; do cmp -s -- "$from/$f" "$to/$f" || same=; done
    [[ -z "$same" ]] || { echo "Full Speed is already in."; note speed same; return 0; }
    if rm -rf -- "$new" "$old" && mkdir -p -- "$mods" "$new" && cp -- "$from/mod.toml" "$from/libfull_speed.so" "$from/full-speed.c" "$new/" \
        && { [[ ! -e "$to" && ! -L "$to" ]] || mv -- "$to" "$old"; } && mv -- "$new" "$to"; then
        rm -rf -- "$old"; echo "Full Speed is in. It keeps the game at normal speed."; note speed new
    else   # never stop an install for this
        [[ ! -e "$old" || -e "$to" ]] || mv -- "$old" "$to" || true
        rm -rf -- "$new" || true; echo "Full Speed couldn't be put in. The game still works without it."; note speed failed
    fi
}
