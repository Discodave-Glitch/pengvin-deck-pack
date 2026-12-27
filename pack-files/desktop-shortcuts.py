"""Puts the game and PengVIn Launcher on the desktop and in the app menu, with their icons.
Usage: desktop-shortcuts.py GAME_FOLDER CONFIG [STEAM_GAME_ID]"""
import importlib.util, os, shutil, subprocess, sys
from pathlib import Path

here = Path(__file__).resolve().parent; home = Path.home()
game, cfg = Path(sys.argv[1]), sys.argv[2]; sid = sys.argv[3] if len(sys.argv) > 3 else ""
run = f"{home}/.local/bin/pengvin-steam.sh"
data = Path(os.environ.get("XDG_DATA_HOME") or home / ".local/share")
q = lambda s: '"' + "".join("\\" + c if c in '"`$\\' else c for c in s).replace("%", "%%") + '"'   # desktop-entry quoting

def desktop_folder():
    try:
        p = subprocess.run(["xdg-user-dir", "DESKTOP"], capture_output=True, text=True).stdout.strip()
        if p and Path(p) != home: return Path(p)
    except OSError: pass
    return home / "Desktop"

icons = data / "pengvin-pack"; icons.mkdir(parents=True, exist_ok=True)
shutil.copyfile(here / "launcher-art/icon.png", icons / "launcher.png")
spec = importlib.util.spec_from_file_location("art", here / "steam-shortcuts.py"); art = importlib.util.module_from_spec(spec); spec.loader.exec_module(art)
path, sha, names = art.GAME_ART["_icon"]; icon = icons / "game.png"
if not icon.exists() or art.hashlib.sha256(icon.read_bytes()).hexdigest() != sha:
    png = art.download(path, sha) or next(((game / n).read_bytes() for n in names if (game / n).is_file()), None)
    if png: icon.write_bytes(png)
if not icon.exists(): shutil.copyfile(here / "launcher-art/icon.png", icon)

menu = data / "applications"; menu.mkdir(parents=True, exist_ok=True)
desk = desktop_folder(); desk.mkdir(parents=True, exist_ok=True)
start = f"steam steam://rungameid/{sid}" if sid and shutil.which("steam") else f"{q(run)} run --config {q(cfg)}"
for file, name, cmd, pic in (("pengvin-pack-game", "Grand Theft Auto VI", start, icon),
                             ("pengvin", "PengVIn Launcher", f"{q(run)} gui --config {q(cfg)}", icons / "launcher.png")):
    text = f"[Desktop Entry]\nType=Application\nName={name}\nExec={cmd}\nIcon={pic}\nTerminal=false\nCategories=Game;\n"
    if file == "pengvin": text += "StartupWMClass=pengvin\n"   # takes the place of the menu entry PengVIn makes
    for folder in (menu, desk):
        f = folder / f"{file}.desktop"; tmp = f.with_name(f.name + ".new"); tmp.write_text(text); tmp.chmod(0o755); os.replace(tmp, f)
    if shutil.which("gio"):   # GNOME asks about desktop icons it doesn't know
        subprocess.run(["gio", "set", str(desk / f"{file}.desktop"), "metadata::trusted", "true"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
print("On the desktop: Grand Theft Auto VI, PengVIn Launcher")
