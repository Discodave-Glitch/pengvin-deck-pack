# "Update presets". engine.sh loads this, so it uses its functions and settings. Nothing is downloaded or built here.
update_presets(){
    local new="$cfg.new" said code=0 prof out bad why say=
    [[ $DEVICE == deck && ( $real == deck || $real == pc ) ]] || problem preset-device "The new presets are only for the Steam Deck so far."
    (( vram == 0 || vram >= 3500 )) || problem vram "Graphics memory is set to $(( (vram+512)/1024 )) GB. These presets need 4 GB."
    [[ -f "$cfg" ]] || problem preset-old "There are no settings here yet."
    [[ -z "$box" ]] || in_box true </dev/null || problem podman "The box PengVIn runs in didn't start."
    trap 'rm -f -- "$cfg.new"' EXIT
    add_full_speed
    echo "Putting in the newest presets."
    said=$(python3 -I "$pack/update-presets.py" "$cfg" "$new" 2>&1) || code=$?
    if (( code == 5 )); then
        if ask presets "You've changed these yourself: $said. Replace them with the new ones? A copy of your settings is saved first."; then say=replace; else say=keep; note kept "$said"; fi
        code=0; said=$(python3 -I "$pack/update-presets.py" "$cfg" "$new" "$say" 2>&1) || code=$?
    fi
    [[ -z "$said" ]] || echo "$said"
    case $code in
        0) ;;
        3) echo "The newest presets are already in."; note presets same; return ;;
        4) problem preset-old "Your settings didn't come from this pack's newer versions." ;;
        *) problem preset-old "The presets couldn't be put in." ;;
    esac
    # PengVIn checks them first, so a bad one never gets in.
    for prof in $(sed -nE 's/^\[profile\.(recommended|quick|steady|original)\.display\]$/\1/p' "$new"); do
        out=$(in_box "$pengvin" run --config "$new" --profile "$prof" --dry-run 2>&1 </dev/null | sed 's/\x1b\[[0-9;]*m//g')
        bad=$(grep -E ' ERROR |^error|^ *problem|^pengvin: ' <<<"$out" | head -5)
        if [[ -n "$bad" ]] || ! grep -q 'display.upscaler = ' <<<"$out"; then
            echo "Preset $prof:"; echo "${bad:-$(tail -15 <<<"$out")}"
            why=$(sed -nE 's/^ *problem +//p' <<<"$bad" | head -1)
            [[ -z "$why" ]] || problem missing "$why"
            problem preset-new "This PengVIn can't read the new presets."
        fi
        echo "Preset $prof is fine."
    done
    backup="$cfg.bak-pack-$(date +%Y%m%d-%H%M%S)"
    cp -p -- "$cfg" "$backup" && chmod 600 "$new" && mv -f -- "$new" "$cfg" || problem settings "The settings couldn't be saved."
    echo "Your old settings were saved as $backup"
    note presets "${say:-new}"
}
