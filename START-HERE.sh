#!/usr/bin/bash
# PengVIn Setup. Opens the window, or carries on in a terminal if this PC can't show it.
self=$(readlink -f -- "$0"); cd -- "$(dirname -- "$self")/pack-files" || exit 1
# A shortcut can only show a picture by its full address, which isn't known until the folder is unpacked.
if [[ -w ../START-HERE.desktop && -f icon.png && "$PWD" != *[\\\&\|]* ]]; then sed -i "s|^Icon=.*|Icon=$PWD/icon.png|" ../START-HERE.desktop; fi
if [[ -z "${PACK_TERM:-}" && -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
    /usr/bin/python3 -c 'import gi, cairo; gi.require_foreign("cairo"); gi.require_version("Gtk", "3.0"); from gi.repository import Gtk; raise SystemExit(not Gtk.init_check()[0])' 2>/dev/null \
      && exec /usr/bin/python3 setup.py
    if [[ ! -t 1 ]]; then
        export PACK_TERM=1
        for t in konsole gnome-terminal ptyxis kgx xfce4-terminal x-terminal-emulator; do
            command -v "$t" >/dev/null || continue
            case $t in
                gnome-terminal|ptyxis|kgx) exec "$t" -- bash "$self" ;;
                xfce4-terminal) exec "$t" -x bash "$self" ;;
                *) exec "$t" -e bash "$self" ;;
            esac
        done
    fi
fi
bash engine.sh "$@"; code=$?
if [[ -t 0 ]]; then read -r -p "Press Enter to close this window. " _ || true; fi
exit $code
