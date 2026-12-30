"""Takes settings out of an old config.toml that this PengVIn doesn't know, because it won't start at all with one in there.
Usage: mend-settings.py CONFIG BACKUP COMMAND...   Ends with 0 when PengVIn can read the file, 1 when it still can't."""
import os, re, shutil, subprocess, sys, tempfile

cfg, backup, cmd = sys.argv[1], sys.argv[2], sys.argv[3:]
HEAD = re.compile(r"\s*\[\[?([^\[\]]+)\]\]?\s*(?:#.*)?$")
plain = lambda s: ".".join(p.strip().strip("\"'") for p in s.split("."))

def asks(path):   # what PengVIn says about this file: None when it's fine, or its complaint
    r = subprocess.run([*cmd, "setup", "--dry-run", "mesa", "--config", path], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    return re.sub(r"\x1b\[[0-9;]*m", "", r.stdout) if r.returncode == 2 else None
def section(text, line, key):   # which section that line is in, for when PengVIn only gives a line number
    here = ""
    for l in text.splitlines()[:line]:
        if m := HEAD.match(l): here = plain(m[1])
    path = here.split("."); at = text.splitlines()[line - 1] if line <= len(text.splitlines()) else ""
    return ".".join(path[:path.index(key)]) if HEAD.match(at) and key in path else here
def without(text, table, key):   # the same text minus that one setting, or that whole section
    out, here, gone, full = [], "", False, f"{table}.{key}".lstrip(".")
    for l in text.splitlines(True):
        if m := HEAD.match(l):
            here = plain(m[1]); gone = here == full or here.startswith(full + ".")
        elif not gone and "=" in l and f"{here}.{plain(l.split('=', 1)[0])}".lstrip(".") == full: continue
        if not gone: out.append(l)
    return "".join(out)

text = open(cfg, encoding="utf-8").read(); taken = []
fd, new = tempfile.mkstemp(prefix="config.toml.", dir=os.path.dirname(cfg)); os.close(fd)
try:
    for _ in range(40):
        open(new, "w", encoding="utf-8").write(text); said = asks(new)
        if said is None: break
        field = re.search(r"unknown field `([^`]+)`", said); where = re.search(r"^\s*in `([^`]+)`\s*$", said, re.M)
        line = re.search(r"error at line (\d+)", said); inside = plain(where[1]) if where else section(text, int(line[1]), field[1]) if field and line else ""
        less = without(text, inside, field[1]) if field else text
        if less == text: print("PengVIn can't read the old settings:\n" + said[-600:]); sys.exit(1)
        text = less; taken.append(f"{inside}.{field[1]}".lstrip("."))
    else: sys.exit(1)
    if taken:
        shutil.copy2(cfg, backup); os.chmod(new, 0o600); os.replace(new, cfg)
        print("The newest PengVIn doesn't know these old settings, so they were taken out:", ", ".join(taken)); print("Your old settings were saved as", backup)
finally:
    if os.path.exists(new): os.unlink(new)
