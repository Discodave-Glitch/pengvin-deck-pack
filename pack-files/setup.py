#!/usr/bin/python3
"""PengVIn Setup: the window. engine.sh does the work and this shows how it's going."""
import json, math, os, re, shutil, signal, subprocess, sys, threading, time, urllib.parse
from pathlib import Path
import gi
gi.require_version("Gtk", "3.0"); gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango
sys.path.insert(0, str(Path(__file__).resolve().parent)); sys.dont_write_bytecode = True
import updater

HERE = Path(__file__).resolve().parent; HOME = Path.home()
CFG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "PengVIn"
ISSUES = updater.PAGE + "/issues/new"
PENGVIN = HOME / ".local/share/PengVIn/current/pengvin"; SAVED = CFG / "pack.json"; UNFINISHED = HERE / "logs/unfinished"
NAMES = {"deck": "Steam Deck", "machine": "Steam Machine", "legion": "Legion Go", "ally": "ROG Ally", "pc": "Linux PC"}
STEPS = ["Check", "Get PengVIn", "Build", "Graphics", "Settings", "Shaders", "Shortcuts"]
SAY = [("Checking everything", "Making sure it's all ready."), ("Getting PengVIn", "Downloading the tools and the newest version."),
       ("Building PengVIn", "This is the long part. Keep it plugged in, and close games and web browsers."), ("Setting up graphics", "Building the graphics driver."),
       ("Adding the settings", "Checking them against your game folder."), ("Preparing shaders", "This can take a while the first time. PengVIn may open its own small window. Leave it open."),
       ("Adding shortcuts", "The game and PengVIn Launcher, with their pictures.")]
VRAM = ["Press <b>Power off</b> below", "Hold <b>Volume Up</b> and press <b>Power</b>", "Choose <b>Setup Utility</b>, then <b>Advanced</b>",
        "Set <b>UMA Frame Buffer Size</b> to <b>4G</b>", "Choose <b>Save &amp; Exit</b>, then open START-HERE again"]
VRAM_GO = [*VRAM[:2], "Choose <b>BIOS Setup</b>, <b>More Settings</b>, then <b>Configuration</b>", "Set <b>UMA Frame Buffer Size</b> to <b>4G</b>, or <b>6G</b> if yours has 32 GB. It may be under Display Settings", "Save and exit, then open START-HERE again"]
VRAM_ALLY = [VRAM[0], "Hold <b>Volume Down</b> and press <b>Power</b> to open the BIOS", "Find <b>UMA Frame Buffer Size</b> in the advanced settings and set it to <b>4G</b> or more", "Save and exit, then open START-HERE again"]
IN_BIOS = {"deck": ["A menu with four pictures opens. Choose <b>Setup Utility</b> and press <b>A</b>", "Go to <b>Advanced</b>", VRAM[3], "Choose <b>Save &amp; Exit</b>. Then go to Desktop Mode and open START-HERE again"],
           "legion": ["If a menu opens, choose <b>BIOS Setup</b>", "Go to <b>More Settings</b>, then <b>Configuration</b>", *VRAM_GO[3:]], "ally": ["Wait for the BIOS to open", *VRAM_ALLY[2:]]}
WIFI = ["Check the internet connection", "Press <b>Try again</b>. It carries on from here"]
RETRY = ["Press <b>Try again</b>. It carries on from here", "Still stuck? Press <b>Report a problem</b>"]
# code: (title, what to do)
PROBLEMS = {
    "vram": ("Graphics memory needs changing", VRAM), "space": ("Not enough space", ["Delete or move something on the main drive", "Press <b>Try again</b>"]),
    "running": ("PengVIn is open", ["Close the game and PengVIn Launcher", "Press <b>Try again</b>"]),
    "gaming": ("Switch to Desktop Mode", ["Hold the power button and choose <b>Switch to Desktop</b>", "Open START-HERE again"]),
    "cpu": ("This processor won't work", ["PengVIn needs a processor with AVX2, which most from the last 10 years have"]),
    "folder": ("That's not the game folder", ["Pick the folder that has <b>game_scarlett_master.exe</b> directly inside it"]),
    "missing": ("A game file is missing", ["Copy the whole folder again from your own copy of the game", "Make sure the copy finishes", "Press <b>Try again</b>. It carries on from here"]),
    "internet": ("Couldn't download PengVIn", ["Its download servers may be busy. Wait a few minutes, then press <b>Try again</b>. It carries on from here", "If that keeps happening, check the internet connection"]), "packages": ("The build tools weren't installed", ["Type your computer's password when it asks", "Press <b>Try again</b>"]),
    "distro": ("This Linux isn't supported yet", ["Nothing was installed or changed"]),
    "podman": ("Restart your device", ["Restart it, then go to Desktop Mode", "Open START-HERE again. It carries on from here"]),
    "updating": ("PengVIn is already updating", ["Restart your device, then go to Desktop Mode", "Don't open PengVIn. Open START-HERE again"]),
    "sound": ("The sound files couldn't be repaired", ["Check the internet connection", "Restart your device, go to Desktop Mode and open START-HERE again", "Still stuck? Press <b>Report a problem</b>"]),
    "driver-net": ("A download dropped", ["Check the Wi-Fi is on and working", "Press <b>Try again</b>. It carries on from here", "Still stuck? Press <b>Report a problem</b>"]),
    "driver-memory": ("It ran out of memory", ["Restart your device, then go to Desktop Mode", "Keep games and web browsers closed", "Open START-HERE again. It carries on from here"]),
    "driver-build": ("The graphics driver didn't build", ["Restart your device, then go to Desktop Mode", "Open START-HERE again. It carries on from here", "Still stuck? Press <b>Report a problem</b>, so it can be fixed"]),
    "settings-old": ("Your old settings don't work any more", ["Close this and open START-HERE again", "Choose <b>Set up again</b>. It puts in new settings and keeps a copy of yours", "Your saves aren't touched"]),
    "preset-new": ("These presets need a newer PengVIn", ["Close this and open START-HERE again", "Choose <b>Update PengVIn</b>, then <b>Update presets</b>", "Your settings weren't changed"]),
    "preset-old": ("Your settings are too different", ["Close this and open START-HERE again", "Choose <b>Set up again</b>. It puts in the new presets and keeps a copy of your settings", "Your saves aren't touched"]),
    "preset-device": ("These are only for the Steam Deck", ["Your settings weren't changed"]),
    "starter": ("The shortcuts couldn't be finished", RETRY),
    "steam-open": ("Steam is still open", ["Close Steam", "Press <b>Try again</b> to add the shortcuts"]),
    "steam-add": ("Steam shortcuts weren't added", ["Open Steam and sign in once", "Press <b>Try again</b>"]),
}
CSS = b"""
window, viewport { background: #14364a; } label { color: #fff7e6; font-size: 17px; } .h1 { font-size: 33px; font-weight: 800; } .sub { color: #d3e6ea; font-size: 18px; }
.card { background: #0e2a3a; border-radius: 16px; padding: 18px 24px; } .small { color: #c3dade; font-size: 15px; } .big { font-size: 21px; font-weight: 700; }
button { border-radius: 13px; padding: 13px 28px; background: #0e2a3a; border: 2px solid #7fa3ad; box-shadow: none; text-shadow: none; }
button label { font-size: 19px; font-weight: 700; } button:hover { background: #16405a; } button:focus { border-color: #fff7e6; }
button.go { background: #e2b65a; border-color: #e2b65a; } button.go label { color: #14232f; } button.go:hover { background: #f0c86f; }
button.go:focus { border-color: #fff7e6; } button:disabled { opacity: .45; }
button.pick { padding: 20px; border: 3px solid #0e2a3a; } button.pick:checked { border-color: #e2b65a; } button .small { font-weight: 400; font-size: 15px; } button .big { font-size: 21px; }
button.pick:focus { border-color: #7fa3ad; } button.pick:checked:focus { border-color: #f0c86f; }
.num { background: #e2b65a; color: #14232f; border-radius: 16px; min-width: 32px; min-height: 32px; font-weight: 800; }
.ok { background: #2c9a6c; color: #fff; border-radius: 16px; min-width: 32px; min-height: 32px; font-weight: 800; }
.todo { background: #1d4152; color: #9dbcc4; border-radius: 16px; min-width: 32px; min-height: 32px; font-weight: 800; }
progressbar trough, progressbar progress { min-height: 8px; border-radius: 4px; border: none; } progressbar trough { background: #1d4152; } progressbar progress { background: #e2b65a; }
button.mini { padding: 6px 16px; border-radius: 10px; } button.mini label { font-size: 15px; }
entry { background: #0e2a3a; color: #fff7e6; border: 2px solid #7fa3ad; border-radius: 13px; padding: 12px 18px; font-size: 21px; caret-color: #fff7e6; } entry:focus { border-color: #e2b65a; }
checkbutton check { min-width: 26px; min-height: 26px; border-radius: 7px; background: #0e2a3a; border: 2px solid #7fa3ad; } checkbutton check:checked { background: #2c9a6c; color: #fff; }
textview, textview text { background: #07080c; color: #c9d2df; font-family: monospace; font-size: 13px; }
"""

def can_open_bios():   # only when it works without asking for a password
    try: return Gio.bus_get_sync(Gio.BusType.SYSTEM).call_sync("org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "CanRebootToFirmwareSetup", None, None, 0, 2000, None).unpack()[0] == "yes"
    except GLib.Error: return False
def label(text, cls="", wrap=True, x=0.0):
    l = Gtk.Label(xalign=x); l.set_markup(text); l.set_line_wrap(wrap); [l.get_style_context().add_class(c) for c in cls.split()]; return l
def box(v=True, gap=0, *kids):
    b = Gtk.Box(orientation=Gtk.Orientation.VERTICAL if v else Gtk.Orientation.HORIZONTAL, spacing=gap)
    for k in kids: b.pack_start(k, False, False, 0)
    return b
def dot(text, cls):
    d = label(text, cls, False, 0.5); d.set_valign(Gtk.Align.CENTER); return d
def card(*rows):
    c = box(True, 12, *rows); c.get_style_context().add_class("card"); return c
def row(mark, text, cls="num", end=""):
    r = box(False, 16, dot(mark, cls)); r.pack_start(label(text), True, True, 0)
    if end: r.pack_end(label(end, "small", False), False, False, 0)
    return r
esc = GLib.markup_escape_text

# The real counts: cargo's "Building [==> ] 312/640: ...", the driver's "mesa: building 218/874" and "shaders: 90/400 (22%)".
COUNT = re.compile(r"^\s*(?:Building \[.*?\] |[\w. -]+: building |shaders: )(\d+)/(\d+)\b")
DRIVER_LOG = Path.home() / ".local/share/PengVIn/deps/mesa.log"
def driver_part(age):   # the driver's own log counts "[218/874]"; only read one written since this install began
    try:
        if time.time() - DRIVER_LOG.stat().st_mtime > age: return None
        with open(DRIVER_LOG, "rb") as f: f.seek(max(0, DRIVER_LOG.stat().st_size - 65536)); m = re.findall(rb"^\[(\d+)/(\d+)\]", f.read(), re.M)
        return (int(m[-1][0]), int(m[-1][1])) if m and int(m[-1][1]) else None
    except OSError: return None
def cpu_time():   # how long all the processor cores have been busy, in core-seconds
    try: v = [int(x) for x in open("/proc/stat").readline().split()[1:9]]
    except (OSError, ValueError): return 0
    return (sum(v) - v[3] - v[4]) / os.sysconf("SC_CLK_TCK")

def rgb(c, h): c.set_source_rgb(*(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)))
def poly(c, col, *pts):
    rgb(c, col); c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]; c.close_path(); c.fill()
def oval(c, col, x, y, rx, ry):
    c.save(); c.translate(x, y); c.scale(rx, ry); rgb(c, col); c.arc(0, 0, 1, 0, 7); c.fill(); c.restore()
def sun(c, x, y, s): oval(c, GOLD, x + 82 * s, y - 128 * s, 38 * s, 38 * s)   # where it sits behind a boat at x, y
def boat(c, x, y, s, t):   # x, y: the waterline under the hull's left end
    c.save(); c.translate(x, y + math.sin(t * 2.2) * 2); c.rotate(math.sin(t * 1.7) * .02); c.scale(s, s); c.translate(0, -174)
    poly(c, "#fff7e6", (74, 28), (74, 148), (6, 148)); poly(c, "#e9dcb8", (88, 42), (88, 114), (112, 114))
    poly(c, "#f3ead2", (77, 22), (83, 22), (83, 162), (77, 162)); oval(c, "#14232f", 123, 134, 19, 31); oval(c, "#14232f", 123, 106, 15, 15)
    oval(c, "#fff7e6", 123, 143, 12, 21); [oval(c, "#ffffff", e, 104, 5, 5) for e in (118, 128)]; [oval(c, "#111111", e, 105, 2.3, 2.3) for e in (119, 127)]
    poly(c, "#e58a2c", (119, 110), (127, 110), (123, 116)); poly(c, "#7c3a27", (8, 169), (148, 169), (118, 180), (40, 180)); poly(c, "#e2b65a", (0, 162), (156, 162), (148, 170), (6, 170))
    c.restore()
SAIL = (0, .05, .12, .6, .74, .8, .86, .9)   # where the boat is at the start of each step
GOLD, DARK = "#e2b65a", "#14232f"
DEVICES = {   # rounded boxes (colour, x, y, w, h, radius), then dots (x, y, radius)
    "deck": ([(GOLD, 2, 5, 166, 62, 20), (GOLD, 2, 24, 38, 53, 17), (GOLD, 130, 24, 38, 53, 17), (DARK, 46, 12, 78, 48, 3), (DARK, 8, 21, 13, 4, 1), (DARK, 12.5, 16.5, 4, 13, 1),
              (DARK, 24, 38, 15, 15, 3), (DARK, 131, 38, 15, 15, 3), (DARK, 28, 58, 8, 3, 1), (DARK, 134, 58, 8, 3, 1)],
             [(32, 23, 6.5), (138, 23, 6.5), (155, 17, 2.2), (155, 27, 2.2), (150, 22, 2.2), (160, 22, 2.2)]),
    "machine": ([(GOLD, 4, 2, 78, 76, 9), (DARK, 14, 60, 58, 5, 2)], [(43, 32, 5)]),
    "legion": ([(GOLD, 26, 6, 118, 60, 3), (DARK, 31, 11, 108, 50, 2), (DARK, 9, 39, 12, 4, 1), (DARK, 13, 35, 4, 12, 1), (DARK, 149, 54, 11, 11, 2)],
               [(15, 21, 6.5), (155, 40, 6), (155, 15, 2.2), (155, 25, 2.2), (150, 20, 2.2), (160, 20, 2.2)]),
    "ally": ([(DARK, 40, 13, 90, 50, 2), (DARK, 12, 21, 13, 4, 1), (DARK, 16.5, 16.5, 4, 13, 1)],
             [(26, 38, 6.5), (144, 38, 6.5), (152, 16, 2.2), (152, 26, 2.2), (147, 21, 2.2), (157, 21, 2.2)]),
    "pc": ([(GOLD, 4, 4, 100, 60, 6), (DARK, 11, 11, 86, 46, 1), (GOLD, 116, 4, 44, 74, 6)], [(138, 20, 5)]),
}
def picture(key):
    def draw(w, c):
        if key == "legion":   # angled grips, tight against the screen
            for f in (lambda x: x, lambda x: 170 - x): poly(c, GOLD, *((f(x), y) for x, y in ((25, 4), (9, 4), (3, 11), (1, 60), (5, 77), (15, 77), (25, 66))))
        if key == "ally":   # one body, with sloping shoulders and grips
            half = ((85, 5), (30, 5), (12, 9), (4, 18), (1, 46), (4, 70), (12, 75), (24, 71), (36, 69), (85, 69)); poly(c, GOLD, *half, *((170 - x, y) for x, y in reversed(half)))
        for col, x, y, wd, h, r in DEVICES[key][0]:
            rgb(c, col); c.new_sub_path(); [c.arc(cx, cy, r, a * math.pi / 2, (a + 1) * math.pi / 2) for cx, cy, a in ((x + wd - r, y + r, -1), (x + wd - r, y + h - r, 0), (x + r, y + h - r, 1), (x + r, y + r, 2))]; c.close_path(); c.fill()
        [oval(c, DARK, x, y, r, r) for x, y, r in DEVICES[key][1]]
        if key == "pc": poly(c, GOLD, (34, 78), (74, 78), (68, 64), (40, 64))
    a = Gtk.DrawingArea(); a.set_size_request(170, 80); a.set_halign(Gtk.Align.START); a.connect("draw", draw); a.set_margin_bottom(12); return a
def wave(c, col, w, h, y, ph):
    rgb(c, col); c.move_to(-10, h); c.line_to(-10, y)
    for x in range(-10, w + 20, 10): c.line_to(x, y + math.sin((x + ph) / 38) * 7)
    c.line_to(w + 10, h); c.close_path(); c.fill()

class App:
    def __init__(self):
        css = Gtk.CssProvider(); css.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css, 900)
        self.win = Gtk.Window(title="PengVIn Setup"); self.win.set_default_size(1120, 660); self.win.connect("delete-event", self.closing)
        icon = HERE / "icon.png"
        if icon.exists(): self.win.set_icon_from_file(str(icon))
        self.body = box(); self.body.connect("draw", self.draw); view = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER); view.add(self.body); self.win.add(view)   # the sea is painted behind the page
        self.proc = None; self.last = ("", None); self.linked = self.building = False; self.log = []; self.sail = None; self.x = 0.0; self.arriving = False; self.show_boat = True; self.sea = 120; self.stopped = False
        try: self.saved = json.loads(SAVED.read_text())
        except Exception: self.saved = {}
        d = subprocess.run(["bash", str(HERE / "engine.sh"), "--detect"], capture_output=True, text=True).stdout.rstrip("\n").split("\t")
        self.real, self.gpu, self.vram, self.box, self.distro, go = d if len(d) == 6 else ("pc", "none", "0", "0", "Linux", "0"); self.go = go == "1"
        self.o = {"DEVICE": self.saved.get("device") or self.real, "GAME": self.game_in_config()}; self.result = {}
        self.hello(); self.win.show_all(); GLib.timeout_add(40, self.tick); GLib.timeout_add(3000, self.alive)

    # ---- drawing
    def tick(self):
        if self.sail is not None:
            self.x += (self.sail - self.x) * (.05 if self.arriving else .012)
            if self.arriving and self.x > .995: self.arriving = False; self.x = 1.0; GLib.timeout_add(900, lambda: self.done() and False)
        self.body.queue_draw(); return True
    def draw(self, w, c):
        import cairo
        W, H, t = w.get_allocated_width(), w.get_allocated_height(), time.monotonic(); g = cairo.LinearGradient(0, 0, 0, H)
        g.add_color_stop_rgb(0, .067, .176, .255); g.add_color_stop_rgb(.85, .122, .361, .412); c.set_source(g); c.paint()
        y = H - self.sea
        if self.sail is not None: sun(c, W - 200, y + 2, .88)   # the boat sails to it, and gets there when the install is finished
        elif self.show_boat: sun(c, W - 300, y + 4, 1.55)
        wave(c, "#1e5c6e", W, H, y - 8, 60 + t * 14)
        if self.sail is not None: boat(c, 30 + self.x * (W - 230), y + 2, .88, t)
        elif self.show_boat: boat(c, W - 300, y + 4, 1.55, t)
        wave(c, "#154152", W, H, y + 14, t * 24)

    # ---- pages
    def page(self, title, sub="", content=None, left=(), right=(), art=True, sail=None, sea=120):
        for k in self.body.get_children(): k.destroy()
        self.show_boat, self.sail, self.sea = art, sail, sea
        top = box(True, 8, label(esc(title), "h1")); [top.set_property(f"margin-{s}", 40) for s in ("start", "end")]; top.set_margin_top(28)
        if sub: top.pack_start(label(sub, "sub"), False, False, 0)
        self.body.pack_start(top, False, False, 0)
        if content:
            content.set_margin_start(40); content.set_margin_top(18); content.set_margin_end(330 if art else 40); self.body.pack_start(content, sail is not None, sail is not None, 0)
        foot = box(False, 14); [foot.set_property(f"margin-{s}", 40) for s in ("start", "end")]; foot.set_margin_bottom(26); buttons = []
        for side, items in ((foot.pack_start, left), (foot.pack_end, right)):
            for i, (text, fn) in enumerate(items):
                b = Gtk.Button(label=text); b.connect("clicked", lambda _, f=fn: f()); side(b, False, False, 0); buttons.append(b)
                if side == foot.pack_end and i == 0: b.get_style_context().add_class("go"); go = b
        self.body.pack_end(foot, False, False, 0); self.body.show_all()
        if right: GLib.idle_add(lambda: go.get_sensitive() and go.grab_focus() and False)
        return buttons
    def picks(self, items, current, change):
        first = None; line = box(False, 14); line.set_homogeneous(True)
        for key, title, text in items:
            b = Gtk.RadioButton.new_from_widget(first); first = first or b; b.set_mode(False); b.get_style_context().add_class("pick")
            b.add(box(True, 8, picture(key), label(title, "big"), label(text, "small"))); b.set_active(key == current)
            b.connect("toggled", lambda b, k=key: b.get_active() and change(k)); line.pack_start(b, True, True, 0)
        return line
    def game_in_config(self):
        try: g = re.search(r'^game = "(.*)"$', (CFG / "config.toml").read_text(), re.M)
        except OSError: return ""
        return g[1] if g and (Path(g[1]) / "game_scarlett_master.exe").is_file() else ""

    # ---- keeping this setup itself up to date
    def hello(self):
        if "PACK_OPENED" in os.environ: self.updated(); GLib.timeout_add(700, lambda: updater.opened() and False); return   # an update opened this window
        self.looked = False
        def answer(new):
            if self.looked: return False
            self.looked = True; self.offer(new) if new else self.start(); return False
        self.page("PengVIn Setup", "Checking for a newer version of this setup.", None, [("Close", self.quit)])
        def look(): updater.tidy(); new = updater.check(); GLib.idle_add(answer, new)
        threading.Thread(target=look, daemon=True).start(); GLib.timeout_add(4000, answer, None)
    def updated(self):
        self.page("This setup is up to date", f"Updated. You now have <b>{'.'.join(map(str, updater.mine()))}</b>.", card(row("✓", "The folder keeps its old name, and that's fine", "ok"), row("✓", "Your game, saves and PengVIn settings weren't touched", "ok")),
            [("Close", self.quit)], [("Continue", self.start)])
    def offer(self, new):
        have = ".".join(map(str, updater.mine()))
        safe = "Your game, saves and PengVIn settings aren't touched"; news = new.get("news")
        rows = card(label("What's new", "big"), *(row("+", esc(n)) for n in news)) if news else card(row("✓", "It downloads and replaces itself in this same folder", "ok"), row("✓", "Then it opens again by itself", "ok"), row("✓", safe, "ok"))
        self.page("A new version of this setup is out", f"You have {have}. The new one is <b>{new['version']}</b>.", box(True, 12, rows, label(f"It replaces itself in this same folder, then opens again. {safe}.", "small")) if news else rows,
            [("Not now", self.start), ("Read more" if news else "What's new", lambda: Gio.AppInfo.launch_default_for_uri(new["page"], None))], [("Update now", lambda: self.renew(new))])
    def renew(self, new):
        bar = Gtk.ProgressBar(); word = label("Downloading.", "small"); self.page("Updating this setup", "This only takes a moment. Leave the window open.", box(True, 12, bar, word))
        self.busy = True
        def work():
            try:
                w = updater.download(new, lambda part: GLib.idle_add(bar.set_fraction, part)); GLib.idle_add(word.set_text, "Opening the new version.")
                updater.reopen(w, updater.swap(w)); GLib.idle_add(finish, "")
            except Exception as e: GLib.idle_add(finish, f"{e}" if type(e) is OSError and not e.errno else "Check the internet connection, or carry on and try another day.")
        def finish(bad):
            self.busy = False
            if not bad: Gtk.main_quit()
            else: self.page("The setup couldn't update itself", esc(bad) + "\nThe version you have is back as it was, and still works.", None, [("Close", self.quit), ("Try again", lambda: self.renew(new))], [("Carry on", self.start)])
            return False
        threading.Thread(target=work, daemon=True).start()
    def start(self):
        # Installed by an older pack, or without one? Show the same choices, unless it's this pack's own first install that stopped part way.
        if PENGVIN.exists() and (self.saved.get("done") or (self.game_in_config() and not UNFINISHED.exists())): return self.menu()
        self.device()
    def menu(self):
        def go(**o): self.o = {"DEVICE": self.saved.get("device") or self.real, "GAME": self.game_in_config(), **o}; self.check_device()
        rows = []
        for text, sub, fn in (("Update PengVIn", "Gets the newest version. Your settings stay as they are.", lambda: go(KEEP_SETTINGS="1")),
                              ("Fix a problem", "No sound, crackling, a quiet controller, missing shortcuts and more.", self.fixes),
                              ("Set up again", "Puts the pack's own settings back. Yours are saved first.", self.device)):
            b = Gtk.Button(); b.add(box(True, 4, label(text, "big"), label(sub, "small"))); b.connect("clicked", lambda _, f=fn: f()); rows.append(b)
        if self.deck(self.saved.get("device") or self.real):
            b = Gtk.Button(); b.add(box(True, 4, label("Update presets", "big"), label("Puts in the newest Steam Deck presets and the speed fix. Takes seconds, and nothing is rebuilt.", "small"))); b.connect("clicked", lambda *_: self.presets()); rows.insert(1, b)
        self.page("PengVIn is installed", "What would you like to do?", box(True, 14, *rows), [("Close", self.quit)], [("Play", self.play)])
    def tuned(self, dev): return dev == "deck" or (dev in ("legion", "ally") and self.go)   # who gets the pack's own handheld settings
    def deck(self, dev): return dev == "deck" and self.real in ("deck", "pc")   # who gets the Steam Deck presets
    def presets(self):
        self.o = {"DEVICE": "deck", "GAME": self.game_in_config()}; self.result = {}
        self.page("Updating the presets", "This only takes a moment.", None, [("Stop", self.quit)]); self.run("presets", self.preset_done)
    def preset_done(self):
        r = self.result.get("presets"); kept = self.result.get("kept", "").split(", ") if self.result.get("kept") else []
        rows = [row("✓", f"<b>{n}</b>", "ok", "Yours, left as it was" if n in kept else t) for n, t in (("recommended", "Smoothest all-rounder"), ("quick", "Quickest controls, a few more hitches"), ("steady", "Fewest hitches, slower controls"), ("original", "What recommended was before"))]
        sub = "The ones you changed were left alone." if kept else "You already have the newest presets." if r == "same" else "Your old settings were saved first."
        fix = {"new": " The speed fix is in too.", "failed": " The speed fix couldn't be put in, but the game still works without it."}.get(self.result.get("speed"), "")
        self.page("The presets are up to date", f"{sub}{fix} To change preset, open <b>PengVIn Launcher</b>, pick one, then close it before you play.", card(*rows), [("Close", self.quit), ("Back", self.menu)], [("Play", self.play)])
    def fixes(self):
        dev = self.saved.get("device") or self.real
        def go(**o): self.o = {"DEVICE": dev, "GAME": self.game_in_config(), **o}; self.check_device()
        items = [("Shortcuts or pictures are missing", "Adds them again. Your settings stay as they are.", lambda: go(KEEP_SETTINGS="1"))]
        if self.tuned(dev):
            items = [("Sound crackles", "Puts the pack's settings and sound fix back, and checks they're on.", go),
                     ("My PS5 controller's speaker is silent", "Same, but without the line that switches the speaker off.", lambda: go(DUALSENSE="1"))] + items
        items.insert(0, ("No sound at all", "Checks the sound files PengVIn uses and puts back any that are damaged.", self.sound))
        items.append(("Something else", "Makes a log you can post on the GitHub page.", self.report)); rows = []
        for text, sub, fn in items:
            b = Gtk.Button(); b.add(box(True, 3, label(text, "big"), label(sub, "small"))); b.connect("clicked", lambda _, f=fn: f()); rows.append(b)
        self.page("What's wrong?", "", box(True, 10, *rows), [("Back", self.menu)])
    def sound(self):
        self.o = {"DEVICE": self.saved.get("device") or self.real, "GAME": self.game_in_config()}; self.result = {}
        self.page("Repairing the sound", "This can take a few minutes. It may ask for your password on a PC.", None, [("Stop", self.quit)]); self.run("sound", self.sounded)
    def sounded(self):
        r = self.result; todo = ["Press <b>Play</b> and see if there's sound", "Still silent? Open <b>PengVIn Launcher</b>, then <b>Settings</b> and <b>General</b>. Check <b>Mute</b> is off and set <b>Speakers</b> to <b>Stereo</b>", "If that doesn't help, press <b>Report a problem</b>"]
        if r.get("sound_output") == "none": todo.insert(0, "Your device has no sound output switched on. Pick your TV or speakers in its <b>sound settings</b> first")
        self.page("The sound files are fine now", "An old sound setting was taken out too. Your settings were saved first." if r.get("sound_setting") else "Your settings stay as they were.", card(*(row(str(i + 1), t) for i, t in enumerate(todo))), [("Close", self.quit), ("Report a problem", self.report)], [("Play", self.play)])
    def device(self):
        self.o = {"DEVICE": self.o.get("DEVICE", self.real), "GAME": self.o.get("GAME", "")}
        def pick(k): self.o["DEVICE"] = k
        own = "PengVIn's own settings"; hand = "ally" if "ally" in (self.real, self.o["DEVICE"]) else "legion"   # an Ally sees its own card in place of the Legion
        c = self.picks((("deck", "Steam Deck", "Tuned Deck settings"), ("machine", "Steam Machine", own), (hand, NAMES[hand], "Our Steam Deck settings" if self.go else own), ("pc", "Linux PC", "Settings to suit your graphics card")), self.o["DEVICE"], pick)
        self.page("What are you installing on?", f"This looks like a <b>{NAMES[self.real]}</b>{(' running ' + esc(self.distro)) if self.real == 'pc' and self.distro else ''}. Unofficial, fan-made. You need your own copy of the game.", box(True, 20, c), [("Close", self.quit)], [("Continue", self.device_done)], art=False)
    def device_done(self):
        if self.o["DEVICE"] == self.real: return self.check_device()
        def use(k): self.o["DEVICE"] = k; self.check_device()
        a, b = NAMES[self.real], NAMES[self.o["DEVICE"]]
        self.page(f"This looks like a {a}", f"You picked {b}. Which settings do you want?", None, [("Back", self.device), (f"Use {b}", lambda: use(self.o["DEVICE"]))], [(f"Use {a}", lambda: use(self.real))])
    def check_device(self):
        if self.gpu == "nvidia" and not self.o.get("NVIDIA_OK"): return self.nvidia()
        self.run("device", self.files if not self.o.get("GAME") else self.check_game)
    def nvidia(self):
        rows = card(*(row("!", t) for t in ("Save your work and close everything else first", "It can <b>freeze or restart your whole PC</b>", "Expect crashes, glitches and low frame rates", "This pack hasn't been tested on an NVIDIA card yet")))
        tick = Gtk.CheckButton(); tick.add(label("I understand it's untested and may not work")); tick.set_margin_start(6)
        def go(): self.o["NVIDIA_OK"] = "1"; self.check_device()
        b = self.page("NVIDIA is early testing", "PengVIn's NVIDIA support is new and only in its Nightly version.\nYou can try it, but expect problems.", box(True, 14, rows, tick), [("Stop here", self.quit)], [("Try it anyway", go)])[-1]
        b.set_sensitive(False); tick.connect("toggled", lambda t: b.set_sensitive(t.get_active()))
    def files(self):
        rows = []
        for text, sub, fn in (("They're on here", f"Choose the game folder. The best place for it is <b>{esc(str(HOME / 'Games'))}</b>.", self.choose),
                              ("They're on my PC", "Send the whole folder over Wi-Fi with LocalSend.", self.localsend),
                              ("SD card or external drive?", "What to know before you use one.", self.drives)):
            b = Gtk.Button(); b.add(box(True, 4, label(text, "big"), label(sub, "small"))); b.connect("clicked", lambda _, f=fn: f()); rows.append(b)
        self.page("Where are your game files?", "Use your own copy of the game.", box(True, 14, *rows), [("Back", self.device)])
    def drives(self):
        self.page("SD card or external drive", "It works, but the main drive is best.", card(*(row(str(i + 1), t) for i, t in enumerate((
            "The game loads slower from them, and an SD card is the slowest", "Leave it plugged in. <b>The game won't start without it</b>", "PengVIn itself still goes on the main drive and needs 40 GB free there",
            "Is the game on one already? Press <b>Choose folder</b> and pick it", f"To move it to the main drive, copy the whole folder to <b>{esc(str(HOME / 'Games'))}</b>, then choose it there")))), [("Back", self.files)], [("Choose folder", self.choose)])
    def choose(self):
        d = Gtk.FileChooserNative.new("Choose your game folder", self.win, Gtk.FileChooserAction.SELECT_FOLDER, "Choose", "Cancel")
        d.set_current_folder(self.o.pop("LOOK", "") or self.o.get("GAME") or str(HOME / "Games" if (HOME / "Games").is_dir() else HOME)); ok = d.run() == Gtk.ResponseType.ACCEPT; f = d.get_filename() if ok else None; d.destroy()
        if f: self.picked(f)
    def picked(self, folder):
        p = Path(folder)
        if not (p / "game_scarlett_master.exe").is_file():   # one level too high is an easy slip
            inside = [x.parent for x in p.glob("*/game_scarlett_master.exe")]; p = inside[0] if len(inside) == 1 else p
        self.o["GAME"] = str(p); self.check_game()
    def localsend(self):
        app = "org.localsend.localsend_app"; msg = label("", "small"); quiet = dict(stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        def say(t): GLib.idle_add(lambda: msg.set_markup(t) and False)
        def web():
            say("Couldn't get LocalSend by itself. Its website is opening: download it there, open it, then carry on below.")
            GLib.idle_add(lambda: Gio.AppInfo.launch_default_for_uri("https://localsend.org/download", None) and False)
        def get():
            if shutil.which("localsend_app"): subprocess.Popen(["localsend_app"], start_new_session=True, **quiet); return say("LocalSend is opening on this device.")
            if not shutil.which("flatpak"): return web()
            if subprocess.run(["flatpak", "info", app], **quiet).returncode:
                say("Installing LocalSend on this device. This can take a few minutes.")
                subprocess.run(["flatpak", "remote-add", "--user", "--if-not-exists", "flathub", "https://dl.flathub.org/repo/flathub.flatpakrepo"], **quiet)
                if subprocess.run(["flatpak", "install", "--user", "-y", "--noninteractive", "flathub", app], **quiet).returncode: return web()
            subprocess.Popen(["flatpak", "run", app], start_new_session=True, **quiet); say("LocalSend is opening on this device. Leave it open.")
        here = "this " + NAMES[self.o["DEVICE"]] if self.o["DEVICE"] != "pc" else "this one"
        steps = lambda *t: card(*(row(str(i + 1), x) for i, x in enumerate(t)))
        def first():
            show("Get LocalSend on your PC", "Do these on the PC that has the game. LocalSend is free.", steps(
                "Open a web browser and go to <b>localsend.org</b>", "Press <b>Download</b>, choose <b>Windows</b>, then the <b>EXE</b> installer", "Install it, then open <b>LocalSend</b>",
                "If Windows asks about networks, tick <b>Private networks</b> and allow it", f"Check the PC is on the same Wi-Fi as {here}"), [("Back", self.files)], [("Next", second)])
        def second():
            show("Send the game folder", "Leave LocalSend open on both, and keep both plugged in.", steps(
                "<b>On the PC:</b> press <b>Send</b>, then <b>Folder</b>", "<b>On the PC:</b> choose the whole game folder, the one with <b>game_scarlett_master.exe</b> in it",
                f"<b>On the PC:</b> under <b>Nearby devices</b>, click the name LocalSend shows on {here}, like <b>Fresh Banana</b>", "<b>Here:</b> press <b>Accept</b> in LocalSend",
                f"<b>Here:</b> wait until it says <b>Finished</b>. It can take hours. Setup then puts it in <b>{esc(str(HOME / 'Games'))}</b>"), [("Back", first)], [("It's finished", lambda: self.arrived(msg))])
        def show(title, sub, c, left, right):
            if msg.get_parent(): msg.get_parent().remove(msg)
            self.page(title, sub, box(True, 10, c, msg), left, right)
        first(); self.awake(); threading.Thread(target=get, daemon=True).start()
    def awake(self):   # so it doesn't sleep in the middle of a long copy. Ends with this window.
        if getattr(self, "inhibit", None) or os.environ.get("PACK_AWAKE") or not shutil.which("systemd-inhibit"): return
        self.inhibit = subprocess.Popen(["systemd-inhibit", "--what=idle:sleep", "--who=PengVIn Setup", "--why=Copying the game", "tail", f"--pid={os.getpid()}", "-f", "/dev/null"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    def arrived(self, msg):
        """Finds the folder in Downloads and makes sure it isn't still copying."""
        d = Path(GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_DOWNLOAD) or HOME / "Downloads")
        found = [x.parent for pat in ("", "*/", "*/*/") for x in d.glob(pat + "game_scarlett_master.exe")]
        if len(found) != 1: self.o["LOOK"] = str(d) if d.is_dir() else ""; return self.choose()
        def size():
            n = 0
            for f in found[0].rglob("*"):
                try: n += f.stat().st_size
                except OSError: pass
            return n
        msg.set_text("Checking the files have all arrived..."); first = size()
        def again():
            if not msg.get_parent(): return False
            if size() != first: msg.set_markup("<b>It's still copying.</b> Wait for LocalSend to say it's finished, then press the button again.")
            else:
                src = found[0]; to = HOME / "Games" / src.name   # out of Downloads, where it could get cleared out
                if src != d and not to.exists():
                    try: to.parent.mkdir(exist_ok=True); src.rename(to); src = to
                    except OSError: pass
                self.picked(str(src))
            return False
        GLib.timeout_add(4000, again)
    def check_game(self): self.run("game", self.ready)
    def ready(self):
        ds = Gtk.CheckButton(); ds.add(label("I use a PS5 controller (DualSense)", "small")); ds.set_active(bool(self.o.get("DUALSENSE"))); kids = []
        if self.tuned(self.o["DEVICE"]) and not self.o.get("KEEP_SETTINGS"): kids.append(ds)
        def go():
            self.o["DUALSENSE"] = "1" if ds.get_active() else ""; self.install()
        self.page("Ready to install", "Allow up to an hour on a handheld. You can leave it to run.", box(True, 18, card(row("1", "Plug it in"), row("2", "Stay on Wi-Fi or a cable"), row("3", "Close games and web browsers")), *kids), [("Back", self.files)], [("Install", go)])

    # ---- the engine
    def run(self, check, done):
        self.stopped = False; env = {**os.environ, "UI": "1", **{k: v for k, v in self.o.items() if v}}
        if check: env["CHECK"] = check
        self.log = []; self.last = (check, done); self.problem = None; self.finished = False
        self.proc = p = subprocess.Popen(["bash", str(HERE / "engine.sh")], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
        def read():
            buf = b""
            while chunk := os.read(p.stdout.fileno(), 65536):
                *lines, buf = re.split(rb"[\r\n]+", buf + chunk)
                GLib.idle_add(self.lines, p, [l.decode(errors="replace") for l in lines if l.strip()])
        def wait():   # Steam can hold the pipe open after the engine ends, so don't wait for that
            code = p.wait(); reader.join(1); GLib.idle_add(self.ended, p, code)
        reader = threading.Thread(target=read, daemon=True); reader.start(); threading.Thread(target=wait, daemon=True).start()
    def lines(self, p, new):
        if p is not self.proc: return
        self.heard = time.monotonic()
        for l in new:
            l = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", l)
            if l.startswith("@@"):
                k, _, v = l[2:].partition(" ")
                if k == "STEP" and not self.last[0]: self.at(int(v))
                elif k == "PROBLEM": self.problem = v.split("|", 1)
                elif k == "ASK": self.asked(*v.split("|", 1))
                elif k == "RESULT": a, _, b = v.partition(" "); self.result[a] = b
                elif k == "DONE": self.finished = True
            elif l.startswith("::pengvin::"):   # what PengVIn's own installer says it's doing
                if not self.last[0] and self.now == 3: self.linked = self.linked or l[11:].split()[0] != "sync"; self.building = self.building or l[11:].startswith("build"); self.counted(); self.alive()
            else:
                m = COUNT.match(l)   # it can build a small download tool first, and that one isn't counted
                if m and int(m[2]) and not self.last[0] and (self.now != 3 or self.building): self.counted(int(m[1]), int(m[2]))
                if m and self.log and COUNT.match(self.log[-1]): self.log[-1] = l
                else: self.log.append(l)
        del self.log[:-3000]
        if getattr(self, "text", None): self.text.set_text("\n".join(self.log[-300:]))
    def ended(self, p, code):
        if p is not self.proc or self.stopped: return
        self.proc = None; self.save_log()
        if self.problem: self.trouble(*self.problem)
        elif self.last[0] and code == 0: self.last[1]()
        elif self.finished:
            if self.sail is None: self.done()
            else: self.sail = 1; self.arriving = True; self.title.set_text("Nearly there"); self.bar.set_fraction(1); self.bar.set_opacity(1); self.word.set_text(""); self.sub.set_text("Everything is in place."); [(d.set_text("✓"), d.get_style_context().add_class("ok")) for d in self.dots]
        else: self.trouble("stopped", "It stopped without saying why.")
    def answer(self, yes):
        try: self.proc.stdin.write(b"yes\n" if yes else b"no\n"); self.proc.stdin.flush()
        except (AttributeError, OSError): pass
    def asked(self, code, text):
        step = getattr(self, "now", 1)
        def say(y):
            self.answer(y)
            if not self.last[0]: self.progress(step)
        title, no, yes = {"restart-steam": ("Steam needs to restart", "Stop", "Restart Steam"), "steam": ("Steam isn't ready", "Finish without Steam", "Check again"),
                          "not-updated": ("PengVIn wasn't updated", "Stop", "Carry on"), "nogpu": ("No supported graphics card", "Stop", "Carry on anyway"), "presets": ("You've changed some presets", "Keep mine", "Replace them")}.get(code, ("One question", "No", "Yes"))
        self.text = None; go = self.page(title, esc(text), None, [(no, lambda: say(False))], [(yes, lambda: say(True))])[-1]
        go.set_sensitive(False); GLib.timeout_add(1000, lambda: go.set_sensitive(True))   # it's where Show details was, so ignore a late click
    def install(self):
        if not PENGVIN.exists():
            try: UNFINISHED.parent.mkdir(exist_ok=True); UNFINISHED.touch()
            except OSError: pass
        self.part = self.x = 0.0; self.now = 0; self.linked = self.building = False; self.began = self.heard = time.monotonic(); self.beat = (self.began, cpu_time()); self.result = {}; self.progress(1); self.run("", None)
    def at(self, n):
        if n != getattr(self, "now", 0): self.part, self.parts = 0.0, ""
        self.now = n; self.counted()
        if n == 3 and not self.part: self.sail = .3   # it creeps along until there's a count
        self.alive()
    def counted(self, some=0, total=1):
        """How far through this step it is. Some steps count more than once, so it never goes backwards, and only the next step means finished."""
        part = min(some / total, .99); n = self.now; first = part and not self.part
        if part and part >= self.part: self.parts = f"Step {n} of 7, part {some:,} of {total:,}."
        self.part = max(self.part, part); a, b = SAIL[n - 1:n + 1]; self.sail = a + (b - a) * self.part
        getting = n == 3 and not self.part; lit = 2 if getting else n   # building starts with the first count, and until then it's still getting PengVIn
        for i, d in enumerate(self.dots, 1):
            c = d.get_style_context(); [c.remove_class(x) for x in ("ok", "num", "todo")]
            d.set_text("✓" if i < lit else str(i)); c.add_class("ok" if i < lit else "num" if i == lit else "todo")
        self.sub.set_text(SAY[lit - 1][1]); self.count.set_text(f"Step {lit} of 7")
        self.title.set_text(("Downloading PengVIn" if self.linked else "Connecting to PengVIn") if getting else SAY[n - 1][0] + (f"  {self.part * 100:.0f}%" if self.part else "")); self.bar.set_fraction(self.part); self.bar.set_opacity(1 if self.part else 0)
        if first and n == 3: self.alive()   # so it stops saying it is downloading
    def alive(self):
        """Says it's fine only while the machine is busy or something was heard lately."""
        if not self.proc or self.last[0] or self.sail is None or self.arriving: return True
        now, cpu = time.monotonic(), cpu_time(); then, was = self.beat; self.beat = (now, cpu)
        if (cpu - was) / max(now - then, .1) > .6: self.heard = now
        if self.now == 4 and (part := driver_part(now - self.began)): self.counted(*part)
        mins = int((now - self.began) / 60); quiet = now - self.heard; so_far = f"{mins} minute{'s' * (mins != 1)} so far." if mins else ""
        if quiet > 300: say = "It's gone quiet. Check the internet connection, or press <b>Show details</b> to see where it is."
        elif self.now in (3, 4) and self.part: say = f"Still working, everything's fine. {so_far}\n{self.parts} {'The biggest parts of this step come last.' if self.now == 3 else 'It can stay on one number for a few minutes.'}"
        elif self.now == 2: say = f"This can take 10 minutes or more. Leave it running. {so_far}"
        elif self.now == 3: say = f"{'Connected, and downloading now.' if self.linked else 'Connecting can take a few minutes.'} Leave it running. {so_far}"
        else: say = f"Still working, everything's fine. {so_far}"
        self.word.set_markup(say); return True
    def progress(self, n):
        self.dots = [dot("", "todo") for _ in STEPS]; line = box(False, 6); line.set_homogeneous(True)
        for d, s in zip(self.dots, STEPS): d.set_halign(Gtk.Align.CENTER); line.pack_start(box(True, 7, d, label(s, "small", False, .5)), True, True, 0)
        c = box(); c.get_style_context().add_class("card"); c.pack_start(line, False, False, 0); self.bar = Gtk.ProgressBar(); self.word = label("Starting.", "small", True, .5); self.word.set_justify(Gtk.Justification.CENTER); c.pack_start(self.bar, False, False, 0); c.pack_start(self.word, False, False, 0); c.set_spacing(10); view = Gtk.TextView(editable=False, cursor_visible=False, left_margin=12, top_margin=8)
        self.text = view.get_buffer(); self.text.set_text("\n".join(self.log[-300:])); scroll = Gtk.ScrolledWindow(); scroll.add(view); scroll.set_no_show_all(True); view.show()
        view.connect("size-allocate", lambda *_: scroll.get_vadjustment().set_value(scroll.get_vadjustment().get_upper()))
        content = box(True, 14); content.pack_start(c, False, False, 0); content.pack_end(scroll, False, False, 0); scroll.set_size_request(-1, 98); scroll.set_margin_bottom(14); keep = self.x
        def details(): scroll.set_visible(not scroll.get_visible()); btn.set_label("Hide details" if scroll.get_visible() else "Show details"); self.sea = 212 if scroll.get_visible() else 190   # keeps the boat above the text
        self.count = label("", "small", False); btn = self.page(" ", " ", content, [("Stop", self.quit)], [("Show details", details)], art=False, sail=0, sea=190)[-1]; btn.get_style_context().remove_class("go")
        self.x = keep; self.title, self.sub = self.body.get_children()[0].get_children(); foot = self.body.get_children()[-1]; foot.pack_start(self.count, False, False, 8); self.count.show(); self.at(n)
    def trouble(self, code, text):
        self.text = None; title, todo = PROBLEMS.get(code, ("It stopped", RETRY)); again = ("Try again", self.again); left = [("Close", self.quit), ("Report a problem", self.report)]
        if code == "vram" and self.go: todo = VRAM_ALLY if self.real == "ally" else VRAM_GO
        if code == "vram":
            again = ("Power off", lambda: subprocess.Popen(["systemctl", "poweroff"]))
            if self.real in IN_BIOS and can_open_bios(): again = ("Restart into BIOS", self.bios); todo = ["Press <b>Restart into BIOS</b> below. The next page shows what to change there"]
        elif code in ("folder", "missing"): left.insert(1, ("Choose folder", self.choose)); again = again if code == "missing" else ("Choose folder", self.choose); left = left if code == "missing" else [left[0], left[2]]
        elif code in ("podman", "updating", "nvidia-no", "settings-old", "preset-new", "preset-old", "preset-device", "cpu", "distro", "nogpu", "gaming"): again = ("Close", self.quit); left = left[1:]
        self.page(title, esc(text), card(*(row(str(i + 1), t) for i, t in enumerate(todo))), left, [again])
    def bios(self):
        """The steps are shown before it restarts, because nobody can read them after that."""
        msg = label("", "small")
        def go():
            try: ok = subprocess.run(["systemctl", "reboot", "--firmware-setup"], timeout=20).returncode == 0
            except (OSError, subprocess.TimeoutExpired): ok = False
            msg.set_markup("Restarting." if ok else "That didn't work. Press <b>By hand</b> to do it with the buttons instead.")
        self.page("Take a photo of this page first", "Your device restarts and opens its BIOS. Then do this:", box(True, 10, card(*(row(str(i + 1), t) for i, t in enumerate(IN_BIOS[self.real]))), msg),
                  [("Close", self.quit), ("By hand", self.by_hand)], [("Restart now", go)], art=False)
    def by_hand(self):
        todo = VRAM_ALLY if self.real == "ally" else VRAM_GO if self.real == "legion" else VRAM
        self.page(PROBLEMS["vram"][0], "Take a photo of these steps first.", card(*(row(str(i + 1), t) for i, t in enumerate(todo))), [("Close", self.quit), ("Back", self.bios)], [("Power off", lambda: subprocess.Popen(["systemctl", "poweroff"]))], art=False)
    def again(self):
        if self.last[0] == "sound": self.sound()
        elif self.last[0] == "presets": self.presets()
        elif self.last[0]: self.run(*self.last)
        else: self.install()
    def done(self):
        self.text = None; r = self.result; steam = r.get("steam") == "yes"; self.saved = {"device": self.o["DEVICE"], "done": True}
        try: CFG.mkdir(parents=True, exist_ok=True); SAVED.write_text(json.dumps(self.saved)); UNFINISHED.unlink(missing_ok=True)
        except OSError: pass
        old = r.get("updated", "yes") != "yes"
        rows = [row("!" if old else "✓", "PengVIn", "num" if old else "ok", "Not updated" if old else "Installed"), row("✓", "Settings", "ok", "Yours, kept" if self.o.get("KEEP_SETTINGS") else esc(r.get("preset", "").replace("balanced", "Balanced").replace("performance", "Performance").replace("quality", "Quality"))),
                row("✓", "On your desktop", "ok", "2 apps"), row("✓" if steam else "!", "In Steam, with pictures", "ok" if steam else "num", "2 apps" if steam else "Steam wasn't ready")]
        sub = "The game and PengVIn Launcher are on your desktop" + (" and in Steam.\nIn Gaming Mode they're under <b>Non-Steam</b>." if steam else ".")
        if self.o.get("GAME", "").startswith(("/run/media/", "/media/", "/mnt/")): sub += "\nThe game is on another drive. <b>Keep it plugged in to play.</b>"
        if r.get("gpu") == "nvidia": sub += "\n<b>NVIDIA is early testing.</b> Save your work before you play."
        self.page("All done", sub, box(True, 14, card(*rows), self.share()) if steam and not old and sub.count("\n") < 3 else card(*rows), [("Close", self.quit), ("Report a problem", self.report)], [("Play", self.play)])
    def share(self):
        import cairo
        qr = cairo.ImageSurface.create_from_png(str(HERE / "qr.png")); n = 124
        def draw(w, c): c.scale(n / qr.get_width(), n / qr.get_height()); c.set_source_surface(qr, 0, 0); c.paint()
        code = Gtk.DrawingArea(); code.set_size_request(n, n); code.connect("draw", draw); code.set_valign(Gtk.Align.CENTER)
        copy = Gtk.Button(label="Copy link"); site = Gtk.Button(label="Open GitHub page"); [b.get_style_context().add_class("mini") for b in (copy, site)]
        def link(_): c = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD); c.set_text(updater.PAGE, -1); c.store(); copy.set_label("Copied")
        copy.connect("clicked", link); site.connect("clicked", lambda _: Gio.AppInfo.launch_default_for_uri(updater.PAGE, None))
        words = box(True, 8, label("Did this help?", "big"), label("Scan with your phone to leave a star on GitHub or share with friends."), box(False, 10, copy, site)); words.set_valign(Gtk.Align.CENTER)
        b = box(False, 22, code, words); b.get_style_context().add_class("card"); return b
    def play(self):
        f = HOME / ".local/share/applications/pengvin-pack-game.desktop"; m = re.search(r"^Exec=(.*)$", f.read_text(), re.M) if f.exists() else None
        if m: subprocess.Popen(GLib.shell_parse_argv(m[1].replace("%%", "%"))[1], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); self.quit()

    # ---- details, with nothing personal in them
    def clean(self, s):
        g = self.o.get("GAME")
        if g: s = s.replace(g, "GAME_FOLDER")
        s = s.replace(str(HOME), "~"); u = os.environ.get("USER") or HOME.name
        if len(u) > 2 and u != "deck": s = re.sub(rf"\b{re.escape(u)}\b", "USER", s)
        s = re.sub(rf"\b{re.escape(os.uname().nodename)}\b", "PC", s) if len(os.uname().nodename) > 2 else s
        s = re.sub(r"\b\d{1,3}(?:\.\d{1,3}){3}\b", "IP", re.sub(r"\S+@\S+", "ADDRESS", s))
        return re.sub(r"\b(?:did:key:)?z6Mk\w+", "NODE", re.sub(r"SHA256:\S+", "KEY", s))
    def details(self):
        try: ch = (PENGVIN.parent / "channel").read_text().strip()[:18]
        except OSError: ch = "not installed"
        head = f"Picked: {NAMES[self.o['DEVICE']]}\nDevice: {NAMES[self.real]}\nSystem: {self.distro}, kernel {os.uname().release}\nGraphics: {self.gpu}, {self.vram} MB\nPengVIn: {ch}\n"
        if getattr(self, "problem", None): head += "Problem: " + ": ".join(self.problem) + "\n"
        log = self.log or self.old_log(); return self.clean(head + "\n" + "\n".join(log[-40:]))
    def old_log(self):
        try: return (HERE / "logs/last.log").read_text().splitlines()
        except OSError: return []
    def save_log(self):
        if self.last[0] not in ("", "sound"): return
        try: (HERE / "logs").mkdir(exist_ok=True); (HERE / "logs/last.log").write_text(self.clean("\n".join(self.log)))
        except OSError: pass
    def report(self):
        """Shows the log first. Nothing leaves this machine unless they post it themselves."""
        text = self.details()
        desk = GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_DESKTOP) or ""; f = (Path(desk) if desk and os.path.isdir(desk) else HOME) / "PengVIn-setup-log.txt"
        full = self.clean(text.split("\n\n", 1)[0] + "\n\n" + "\n".join((self.log if self.log and not self.last[0] else self.old_log())[-1500:]))
        try: f.write_text(full); where = f"The full log is {'in your home folder' if f.parent == HOME else 'on your desktop'} as <b>{f.name}</b>."
        except OSError: where = "The full log couldn't be saved."
        view = Gtk.TextView(editable=False, cursor_visible=False, left_margin=12, top_margin=8); view.get_buffer().set_text(text)
        scroll = Gtk.ScrolledWindow(); scroll.add(view); scroll.set_size_request(-1, 300); msg = label("", "small")
        def copy(): c = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD); c.set_text(text, -1); c.store(); msg.set_text("Copied.")
        def github():
            head, _, log = text.partition("\n\n"); title = (getattr(self, "problem", None) or ["", "Problem"])[1][:80]
            body = "**What happened?**\n(write it here)\n\n```\n" + head + "\n\n" + log[-3000:] + "\n```\n"
            Gio.AppInfo.launch_default_for_uri(ISSUES + "?" + urllib.parse.urlencode({"title": f"{NAMES[self.o['DEVICE']]}: {title}", "body": body}), None)
            msg.set_text("GitHub is opening. You need a free account to post. Drag the log file in too if you can.")
        self.page("Report a problem", where + " Names, addresses and folder paths are taken out, but have a read before you post it.", box(True, 8, scroll, msg),
                  [("Close", self.quit), ("Copy", copy)], [("Open GitHub", github)], art=False)
    def closing(self, *_): return not self.quit()
    def quit(self):
        if getattr(self, "busy", False): return False   # swapping its own files takes a moment
        if self.proc and not self.last[0]:
            d = Gtk.MessageDialog(transient_for=self.win, modal=True, buttons=Gtk.ButtonsType.YES_NO, text="Stop installing?"); d.format_secondary_text("Open START-HERE again later and it carries on.")
            yes = d.run() == Gtk.ResponseType.YES; d.destroy()
            if not yes: return False
            self.stopped = True
            try: os.killpg(self.proc.pid, signal.SIGTERM)
            except OSError: pass
        Gtk.main_quit(); return True

if __name__ == "__main__":
    app = App(); Gtk.main()
