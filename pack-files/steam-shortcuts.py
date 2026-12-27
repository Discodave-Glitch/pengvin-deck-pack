#!/usr/bin/env python3
"""Add (or update) the two PengVIn shortcuts in every Steam account here. Steam must be closed.
Usage: steam-shortcuts.py USERDATA GAME_FOLDER CONFIG   Prints the game's rungameid."""
import hashlib, os, shutil, struct, sys, time, urllib.request, zlib
from pathlib import Path

# The game's pictures aren't in this pack. They are downloaded from SteamGridDB and checked, and if that
# doesn't work the ones in the player's own game folder are used. suffix: (address, sha256, game-folder files)
GAME_ART = {
    "p": ("grid/a55e72542860596de2ef8c0d847b6f03.png", "1ac8f0630ed935a1be6eada2864ed60b11fc964d0c95997812c0894f01316f46", ("xbs_logo_store.png", "xbs_logo_480.png")),
    "": ("grid/0d69b105184c74ce0fdf62f42c5ea275.png", "8902b9415f1f6461ad42e6807f5f6f4087dc8ee91f056c95b5a0092b8a58e61c", ("xbs_splash.png", "xbs_logo_480.png")),
    "_hero": ("hero/c947af88a298f0f0bcb953b10b83f587.png", "096ca00780ea6b270a563c86e3d6a5095210979f04cf076d48bf95f60c4824d8", ("xbs_splash.png", "xbs_logo_480.png")),
    "_logo": ("logo/87dda7c05df2a2973a727719a46b246a.png", "6b1f6822c8d2997a983806f79a2cd2e93a432668ea84b34bd323ffeb1f28914a", ("xbs_logo_480.png",)),
    "_icon": ("icon/aead86c5449b254bc7a7e2730b66d757.png", "074d35f2ae14a324884aca8e135c755c36cdb7d369c5d001724a9e96cc5e5497", ("xbs_logo_150.png", "xbs_logo_480.png")),
}
# PengVIn's own artwork, included with this pack.
LAUNCHER_ART = {"p": "cover.png", "": "wide.png", "_hero": "hero.png", "_logo": "logo.png", "_icon": "icon.png"}
ART_SITE = "https://cdn2.steamgriddb.com/"

def download(path, sha):
    try:
        req = urllib.request.Request(ART_SITE + path, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=15) as reply: data = reply.read(20_000_000)
        return data if hashlib.sha256(data).hexdigest() == sha else None
    except Exception: return None

def add_art(grids, game):
    """grids: [(folder, game's id, launcher's id)]. Pictures the player chose are never replaced."""
    ours = {f.read_bytes() for f in game.glob("xbs_*.png")}   # earlier versions of this pack copied these
    want = lambda dst: not dst.exists() or dst.read_bytes() in ours
    def save(dst, data):
        tmp = dst.with_name(dst.name + ".pengvin-new"); tmp.write_bytes(data); os.replace(tmp, dst)
    here = Path(__file__).resolve().parent / "launcher-art"; missed = 0
    for suffix, name in LAUNCHER_ART.items():
        for folder, _, launcher in grids:
            dst = folder / f"{launcher}{suffix}.png"
            if want(dst): save(dst, (here / name).read_bytes())
    for suffix, (path, sha, names) in GAME_ART.items():
        todo = [d for d in (folder / f"{gid}{suffix}.png" for folder, gid, _ in grids) if want(d)]
        if not todo: continue
        data = download(path, sha) if missed < 2 else None   # two misses: offline, so stop trying
        if data is None:
            missed += 1
            src = next((game / n for n in names if (game / n).is_file()), None)
            if src is None: continue
            data = src.read_bytes()
        for dst in todo: save(dst, data)
    if missed: print("Some of the game's pictures couldn't be downloaded. Run START-HERE again later to get them.", file=sys.stderr)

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
        if new == old: continue
        if old: shutil.copy2(f, f"{f}.bak-pengvin-{time.strftime('%Y%m%d-%H%M%S')}")
        tmp = c / "shortcuts.vdf.pengvin-new"; tmp.write_bytes(new); os.replace(tmp, f)
    try:   # pictures are a nicety: never let them stop the setup
        for c, *_ in plans: (c / "grid").mkdir(exist_ok=True)
        add_art([(c / "grid", ids[0], ids[1]) for c, _, _, _, ids in plans], game)
    except Exception as e: print(f"The pictures couldn't all be added: {e}", file=sys.stderr)
    print((game_id << 32) | 0x02000000)
if __name__ == "__main__": main()
