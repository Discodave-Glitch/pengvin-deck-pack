"""Puts this pack's newest Steam Deck presets into the settings that are already there. Everything else in them stays as it is.
Usage: update-presets.py CONFIG NEW [replace|keep]   Writes NEW and never touches CONFIG.
Ends with 0 when NEW is ready, 3 when they're already in, 4 when these settings aren't from this pack, 5 when it has to ask first
(it prints which presets were changed by hand), and 1 when it can't be done safely."""
import re, sys, tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
HEAD = re.compile(r"\s*\[\[?([^\[\]]+)\]\]?\s*(?:#.*)?$")
plain = lambda s: ".".join(p.strip().strip("\"'") for p in s.split("."))

def without(text, name):   # the same text minus that preset, and the comment lines right above it
    out, gone = [], False
    for l in text.splitlines(True):
        if m := HEAD.match(l):
            here = plain(m[1]); mine = here == f"profile.{name}" or here.startswith(f"profile.{name}.")
            if mine and not gone:
                while out and out[-1].startswith("#"): out.pop()
            gone = mine
        elif gone and l.startswith("#"): gone = False   # a comment under it belongs to what comes next
        if not gone: out.append(l)
    return "".join(out)
def blocks(text):   # our own file, one piece of text for each preset
    parts = re.split(r"(?m)^(?=# [A-Z]+: )", text)[1:]
    return {re.search(r"^\[profile\.(\w+)", p, re.M)[1]: p.strip() + "\n" for p in parts}

cfg, new, say = sys.argv[1], sys.argv[2], (sys.argv[3:] or [""])[0]
text = Path(cfg).read_text(encoding="utf-8"); had = tomllib.loads(text); theirs = had.get("profile", {})
if "recommended" not in theirs or "output" not in had.get("display", {}): sys.exit(4)
ours_text = (HERE / "deck-presets.toml").read_text(encoding="utf-8"); piece = blocks(ours_text); ours = tomllib.loads(ours_text)["profile"]
# Recommended as this pack gave it before 3.2.0, before and after builds that don't know fast_simulation.
old = ours["original"]; known = [old, {k: v for k, v in old.items() if k != "title"}]
def core(p):   # PengVIn's launcher drops these retired settings when it saves, so they don't count as a change
    if not isinstance(p, dict) or not isinstance(p.get("display"), dict): return p
    return {**p, "display": {k: v for k, v in p["display"].items() if v is not True or k not in ("load_ray_tracing", "advanced_graphics")}}
known = [core(k) for k in known]
todo = [n for n in ours if core(theirs.get(n)) != core(ours[n])]
changed = [n for n in todo if n in theirs and not (n == "recommended" and core(theirs[n]) in known)]
if not todo: sys.exit(3)
if changed and say not in ("replace", "keep"): print(", ".join(changed)); sys.exit(5)
if say == "keep": todo = [n for n in todo if n not in changed]
if not todo: sys.exit(3)
for n in todo: text = without(text, n)
text = text.rstrip() + "\n\n" + "\n".join(piece[n] for n in todo)
# Only the presets may be different. If anything else is, don't use it.
want = {**had, "profile": {**theirs, **{n: ours[n] for n in todo}}}
if tomllib.loads(text) != want: print("The settings file is laid out in a way this can't change safely."); sys.exit(1)
Path(new).write_text(text, encoding="utf-8"); print("Presets put in:", ", ".join(todo))
