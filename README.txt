PengVIn  |  Steam Deck settings pack
=====================================

Tuned settings for running the title in PengVIn on a Steam Deck, tested on an LCD Deck
with 16 GB RAM: 15 real frames per second, doubled to 30 by frame generation, plus an
audio crackle fix. You supply your own copy of the game.

BEFORE YOU START (important)
  Give the graphics chip 4 GB of memory. The settings were tuned for this. With the
  default 1 GB the game runs out of memory, stutters and slows down.
    Power off -> hold Volume Up + press Power -> Setup Utility -> Advanced ->
    UMA Frame Buffer Size -> 4G -> Save & Exit.

EASY WAY: ONE DOUBLE-CLICK
  1. In Desktop Mode, right-click the zip and extract it. Don't run it from inside the zip.
  2. Plug the Deck in and connect to Wi-Fi.
  3. Open the folder and double-click "START-HERE".
     If the Deck asks what to do with the file, choose Launch (or Execute, or Continue).
  It will:
    - ask if your game files are on this Deck. If they're on a PC, it installs LocalSend and
      shows how to send them over Wi-Fi
    - ask for your game folder (the one holding game_scarlett_master.exe)
    - install PengVIn's newest nightly (test build). If that won't install, it uses the
      last one the settings were checked on (65fb330f)
    - install the graphics driver, FSR, frame generation and the audio fix
    - add the four presets and pick rt-clear
    - compile the shaders, so the first launch doesn't have to wait
    - restart Steam and add "Grand Theft Auto VI" and "PengVIn Launcher" to it
    - start the game
  The first install builds software on the Deck, so it takes a while. Near the start,
  Radicle (which downloads PengVIn) may ask for a passphrase: make one up and keep it
  private. If it stops, read the message, fix it and double-click it again: it carries on.
  Any existing PengVIn settings are backed up first.
  To update PengVIn later, close it and double-click START-HERE again. That also puts
  the pack's own settings back, after backing up yours.
  After that, start the game from Gaming Mode, under Non-Steam.

DOING IT BY HAND INSTEAD (skip this if you used the easy way)
  Everything named below is in the "pack-files" folder.

STEP 1  Install PengVIn
  Double-click "1-Install-PengVIn" (or run 1-Install-PengVIn.sh in Konsole).
  It downloads Radicle (checking its release signature), fetches PengVIn, checks the
  project's identity and runs PengVIn's own installer. It takes a while. If it asks
  for a Radicle passphrase, choose one yourself and don't share it.
  Already have PengVIn? Go straight to the nightly step below.

  THEN SWITCH TO THE NIGHTLY (recommended: these settings were tuned on it)
  Close PengVIn, open Konsole and run:
    cd ~/Projects/PengVIn && ./install.sh --update --unstable
  It can take 15 minutes or more. If it stops with a network error, run it again.
  This gets the newest nightly, which may be newer than the last one checked (65fb330f).

STEP 2  Apply the settings
  Double-click "2-Apply-Deck-Settings" (or run 2-Apply-Deck-Settings.sh in Konsole).
  Close PengVIn first. It asks for your game folder (the one holding
  game_scarlett_master.exe), backs up any existing PengVIn config, writes the settings,
  installs the audio fix, checks every profile with PengVIn, and prints the Steam setup.

  OR import a file instead, in the PengVIn launcher:
    Settings -> Import and export -> Import settings -> pack-files/import-files/pengvin-deck-rt-clear.toml
  Note: PengVIn's import skips "driver" settings, so the audio crackle fix is NOT
  included that way. The files also leave out the crowd speed-up (fast_simulation).
  Step 2's script includes both.

FOUR PROFILES
  Pick one in the PengVIn launcher. Steam launches use the same pick (the Steam script
  passes it on, because Steam's "--config" launch would otherwise ignore it).
  Step 2 picks rt-clear if you have no pick, or an old one that isn't in this pack. To
  force one for Steam only, put its name in ~/.config/PengVIn/steam-profile, or add
  --profile low (etc.) to the launch options.
  low        Lightest graphics: low textures, short draw distance. White glow indoors.
  medium     Medium textures. White glow indoors.
  rt-clear   The default. Best picture, for missions, cutscenes and interiors. Ray-traced
             lighting and reflections remove the white glow. Expect dips in the city.
  rt-fast    rt-clear with ray-traced lighting off. It wasn't any faster in our test, and
             rooms lit only by a window can go black and white.
  Don't change Upscaler Quality in the game's own PengVIn menu: it swaps FSR 4 for the
  older FSR 3.1 until the game is restarted.
  All four output at the Deck's native 1280x800, so phone and menu text is readable.
  medium, rt-clear and rt-fast also update distant and hidden people and traffic less
  often (fast_simulation). Step 2 leaves it out on builds that lack it, like stable 0.3.1.
  Old names: smooth is now low. smooth40, balanced, quality, rt-medium and rt-high were removed.

AUDIO PRIORITY (in the settings and Steam script)
  The settings let the game's audio thread get high priority through RealtimeKit
  (the container needs the host's system bus address for that), and the Steam
  script lets PengVIn run the game above normal priority. Both cut crackle when
  the frame rate drops.

PLAYING FROM GAMING MODE
  Steam (Desktop Mode) -> Add a Game -> Add a Non-Steam Game -> Browse ->
  ~/.local/bin/pengvin-steam.sh (step 2 installs it). In the shortcut's Properties, set
  Launch Options to:  run --config "/home/deck/.config/PengVIn/config.toml"
  (or add  --profile low  etc. to the launch options to force one).
  Leave Steam's Performance menu at its defaults: no frame limit, 60 Hz refresh, Steam's
  FSR off, no TDP or GPU clock cap. The first launch is slow while shaders compile.

SENDING FILES BETWEEN THE DECK AND A PC (Wi-Fi, no cable)
  A Steam Deck doesn't show up as a drive when plugged into a PC by cable. Use LocalSend:
  free and open source. START-HERE installs it if you say your files are on a PC.
  1. On the PC, download LocalSend from https://localsend.org (Windows, Mac or Linux).
  2. On the Deck, in Desktop Mode, open LocalSend (app menu -> Internet).
  3. Put both on the same Wi-Fi. Each shows the other under Send -> Nearby devices.
  4. Send: choose files, then tap the other device. Receive: keep LocalSend open and
     accept. Files received on the Deck go to ~/Downloads.
  If the PC doesn't appear, allow LocalSend through the Windows firewall (Private
  networks), and make sure neither device is on a guest network.

STABLE INSTEAD OF NIGHTLY
  To go back to stable, close PengVIn, run the same command without --unstable, then run
  step 2 again, because some stable builds refuse the fast_simulation setting. The
  profiles were checked on nightly 65fb330f and have not been run on stable.

KNOWN ISSUES
  - Interiors, car windows and headlights can glow white with ray tracing off. It takes
    ray-traced reflections to fix it, and lighting too for dark rooms, so use rt-clear.
  - The radio and game slow down when real frames fall below 15 per second.
  - Frame generation needs FSR: don't switch the upscaler to "title" without also
    turning frame generation off, or the game won't start from Steam.

FILES
  START-HERE.desktop                   does everything in one go
In pack-files:
  START-HERE-Install-Everything.sh     the script START-HERE runs
  steam-shortcuts.py                   adds the Steam shortcuts (used by START-HERE)
  1-Install-PengVIn.sh / .desktop      installer (Radicle + PengVIn)
  signers                              Radicle's release signing keys (checked by the installer)
  2-Apply-Deck-Settings.sh / .desktop  applies the settings and the audio fix
  deck-settings.toml                   the settings with the four profiles (no game path)
  import-files/                        the same four profiles as PengVIn import files
  pengvin-steam.sh                     starts PengVIn from Steam through its container
