"""Keeps this setup itself up to date. It asks GitHub for the newest release and, if you say yes, swaps it into this same folder.
Nothing about you or your device is sent. PengVIn, the game, saves and settings are never touched here."""
import hashlib, json, os, re, shutil, signal, subprocess, tempfile, time, urllib.request, zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent; ROOT = HERE.parent
REPO = "Discodave-Glitch/pengvin-deck-pack"; PAGE = f"https://github.com/{REPO}"; ZIP = "PengVIn-Setup.zip"
API = f"https://api.github.com/repos/{REPO}/releases/latest"; FILES = f"{PAGE}/releases/download/"
NEEDED = ("START-HERE.sh", "START-HERE.desktop", "pack-files/setup.py", "pack-files/engine.sh", "pack-files/updater.py", "pack-files/VERSION")
KEEP = ("logs", "managed-clone", "setup.lock", "clone.*", ".download.*")   # made while it runs, so they move over to the new version
BIGGEST = 200 << 20

def number(text):
    m = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)", text.strip()); return tuple(map(int, m.groups())) if m else None
def mine():
    try: return number((HERE / "VERSION").read_text())
    except OSError: return None
def fetch(url, wait): return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "PengVIn-Setup"}), timeout=wait)

def news(text):
    """The first three bullet points of the release notes, as plain words. Anything odd in them just means no list."""
    out = []
    for l in text.splitlines() if isinstance(text, str) else ():
        m = re.match(r"[-*+] +(.+)", l)
        if not m: continue
        s = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", m[1]); s = " ".join("".join(c for c in re.sub(r"\*\*|__|`", "", s) if c.isprintable()).split())
        if s: out.append(s if len(s) <= 90 else s[:88].rsplit(" ", 1)[0] + "…")
    return out[:3]

def check(wait=3):
    """The newer release, or None. No internet, GitHub busy or anything odd all mean None, so setup just carries on."""
    try:
        if not mine() or (ROOT / ".git").exists() or not (os.access(ROOT, os.W_OK) and os.access(HERE, os.W_OK)): return None
        with fetch(API, wait) as r: d = json.loads(r.read(2 << 20))
        new = number(d["tag_name"])
        if not new or new <= mine(): return None
        a = next(x for x in d["assets"] if x["name"] == ZIP); kind, _, sha = (a.get("digest") or "").partition(":")
        if kind != "sha256" or not re.fullmatch("[0-9a-f]{64}", sha) or not a["browser_download_url"].startswith(FILES) or not 0 < a["size"] < BIGGEST: return None
        return {"version": ".".join(map(str, new)), "url": a["browser_download_url"], "size": a["size"], "sha": sha, "page": f"{PAGE}/releases/tag/{d['tag_name']}", "news": news(d.get("body"))}
    except Exception: return None

def download(new, say=lambda part: None):
    """Gets the zip, checks it's the one GitHub has, and unpacks it next to the setup. Returns the work folder."""
    work = Path(tempfile.mkdtemp(prefix=".update-", dir=ROOT))
    try:
        z = work / ZIP; h = hashlib.sha256(); got = 0
        with fetch(new["url"], 30) as r, open(z, "wb") as f:
            while part := r.read(65536):
                got += len(part); h.update(part); f.write(part); say(min(got / new["size"], 1))
                if got > new["size"]: break
        if got != new["size"] or h.hexdigest() != new["sha"]: raise OSError("The download didn't arrive in one piece.")
        with zipfile.ZipFile(z) as f:
            if sum(i.file_size for i in f.infolist()) > BIGGEST: raise OSError("The download is too big.")
            for i in f.infolist():
                out = Path(f.extract(i, work / "zip")); mode = i.external_attr >> 16 & 0o777
                if mode and not i.is_dir(): out.chmod(mode | 0o600)
        z.unlink(); fresh = work / "new"; (work / "zip/PengVIn-Setup").rename(fresh)
        if any(not (fresh / n).is_file() for n in NEEDED): raise OSError("The download has files missing.")
        if number((fresh / "pack-files/VERSION").read_text()) != number(new["version"]): raise OSError("The download is a different version.")
        for p in (fresh / "pack-files").glob("*.py"): compile(p.read_bytes(), p.name, "exec")
        return work
    except BaseException: shutil.rmtree(work, ignore_errors=True); raise

def swap(work):
    """Puts the new files in and the old ones to one side. If any part fails, everything goes back."""
    moved = []; old = work / "old"; old.mkdir()
    def move(a, b): os.rename(a, b); moved.append((a, b))
    try:
        for p in sorted((work / "new").iterdir()):
            here = ROOT / p.name
            if os.path.lexists(here): move(here, old / p.name)
            move(p, here)
        for pat in KEEP:
            for p in (old / "pack-files").glob(pat):
                if not os.path.lexists(HERE / p.name): move(p, HERE / p.name)
        return moved
    except BaseException: undo(moved); raise
def undo(moved):
    while moved: a, b = moved.pop(); os.rename(b, a)

def reopen(work, moved, wait=40):
    """Opens the new version. The old one is only deleted once the new window is up. Otherwise the old one goes back."""
    sign = work / "opened"
    try:
        p = subprocess.Popen(["bash", str(ROOT / "START-HERE.sh")], env={**os.environ, "PACK_OPENED": str(sign)}, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        end = time.monotonic() + wait
        while not sign.exists() and p.poll() is None and time.monotonic() < end: time.sleep(.1)
        if sign.exists(): shutil.rmtree(work, ignore_errors=True); return
        try: os.killpg(p.pid, signal.SIGKILL)
        except OSError: pass
        p.wait(); raise OSError("The new version didn't open.")
    except BaseException: undo(moved); shutil.rmtree(work, ignore_errors=True); raise

def opened():
    """The new version says its window is up. True if this window was opened by an update."""
    sign = os.environ.pop("PACK_OPENED", "")
    if sign and Path(sign).parent.name.startswith(".update-") and Path(sign).parent.is_dir(): Path(sign).touch()
    return bool(sign)
def tidy():   # left behind if it was switched off part way
    for p in ROOT.glob(".update-*"):
        try:
            if time.time() - p.stat().st_mtime > 86400: shutil.rmtree(p, ignore_errors=True)
        except OSError: pass
