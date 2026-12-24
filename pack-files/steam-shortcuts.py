#!/usr/bin/env python3
"""Add (or update) the two PengVIn shortcuts in every Steam account here. Steam must be closed.
Usage: steam-shortcuts.py USERDATA GAME_FOLDER CONFIG   Prints the game's rungameid."""
import os, shutil, struct, sys, time, zlib
from pathlib import Path

def parse(b, i=0):
    out = []
    while True:
        t = b[i]; i += 1
        if t == 8: return out, i
        j = b.index(0, i); key = b[i:j]; i = j + 1
        if t == 0: val, i = parse(b, i)
        elif t == 1: j = b.index(0, i); val = b[i:j]; i = j + 1
        elif t in (2, 7): n = 4 if t == 2 else 8; val = b[i:i+n]; assert len(val) == n; i += n
        else: raise ValueError(f"unknown field type {t}")
        out.append([t, key, val])

def encode(m):
    out = b""
    for t, key, val in m:
        out += bytes([t]) + key + b"\0" + (encode(val) if t == 0 else val + b"\0" if t == 1 else val)
    return out + b"\x08"

def get(m, key): return next((e for e in m if e[1].lower() == key.lower().encode()), None)
def put(m, key, val, only_new=False):
    t, v = (2, struct.pack("<I", val)) if isinstance(val, int) else (0, val) if isinstance(val, list) else (1, val.encode())
    e = get(m, key)
    if e is None: m.append([t, key.encode(), v])
    elif not only_new: e[0], e[2] = t, v

def main():
    userdata, game, cfg = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    home = os.path.expanduser("~"); exe = f'"{home}/.local/bin/pengvin-steam.sh"'
    accounts = [d / "config" for d in userdata.iterdir() if d.name.isdigit() and d.name != "0" and (d / "config").is_dir()] if userdata.is_dir() else []
    if not accounts: sys.exit("No Steam account found. Open Steam and sign in once.")
    art = {"_icon": ("xbs_logo_150.png", "xbs_logo_480.png"), "p": ("xbs_logo_store.png", "xbs_logo_480.png"),
           "": ("xbs_splash.png", "xbs_logo_480.png"), "_hero": ("xbs_splash.png", "xbs_logo_480.png"), "_logo": ("xbs_logo_480.png",)}
    plans, game_id = [], None
    for c in sorted(accounts, key=lambda p: p.stat().st_mtime):   # the last one used gives the id
        f = c / "shortcuts.vdf"; old = f.read_bytes() if f.exists() else b""
        root = parse(old + b"" if old else b"\0shortcuts\0\x08\x08")[0]
        if old and encode(root) != old: sys.exit(f"{f} has an unexpected layout. Nothing was changed.")
        entries = get(root, "shortcuts")[2]; ids = []
        for name, cmd in (("Grand Theft Auto VI", "run"), ("PengVIn Launcher", "gui")):
            e = next((x[2] for x in entries if get(x[2], "AppName") and get(x[2], "AppName")[2] == name.encode()
                      and get(x[2], "Exe") and get(x[2], "Exe")[2].strip(b'"') == exe.strip('"').encode()), None)
            if e is None:
                e = []; n = 0
                while any(x[1] == str(n).encode() for x in entries): n += 1
                entries.append([0, str(n).encode(), e])
            have = get(e, "appid"); appid = struct.unpack("<I", have[2])[0] if have else zlib.crc32((exe + name).encode()) | 0x80000000
            if sum(1 for x in entries if get(x[2], "appid") and get(x[2], "appid")[2] == struct.pack("<I", appid)) > (1 if have else 0):
                sys.exit("Another shortcut has the same id. Nothing was changed.")
            put(e, "appid", appid); put(e, "AppName", name); put(e, "Exe", exe); put(e, "StartDir", f'"{home}"')
            put(e, "icon", str(c / f"grid/{appid}_icon.png"), True); put(e, "ShortcutPath", "", True)
            put(e, "LaunchOptions", f'{cmd} --config "{cfg}"')
            for k, v in (("IsHidden", 0), ("AllowDesktopConfig", 1), ("AllowOverlay", 1), ("OpenVR", 0), ("Devkit", 0),
                         ("DevkitGameID", ""), ("DevkitOverrideAppID", 0), ("LastPlayTime", 0), ("FlatpakAppID", ""), ("tags", [])):
                put(e, k, v, True)
            ids.append(appid)
        plans.append((c, f, old, encode(root), ids)); game_id = ids[0]
    for c, f, old, new, ids in plans:
        (c / "grid").mkdir(exist_ok=True)
        for appid in ids:
            for suffix, names in art.items():
                src = next((game / n for n in names if (game / n).is_file()), None); dst = c / "grid" / f"{appid}{suffix}.png"
                if src and not dst.exists(): shutil.copyfile(src, dst)
        if new == old: continue
        if old: shutil.copy2(f, f"{f}.bak-pengvin-{time.strftime('%Y%m%d-%H%M%S')}")
        tmp = c / "shortcuts.vdf.pengvin-new"; tmp.write_bytes(new); os.replace(tmp, f)
    print((game_id << 32) | 0x02000000)
main()
