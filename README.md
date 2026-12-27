![PengVIn Packs: free setup for Steam Deck and Ubuntu. Unofficial, fan-made.](images/banner.png)

# PengVIn Deck Pack

Sets up [PengVIn](#credits) on a Steam Deck with one double-click: the program, its graphics driver, tuned settings, an audio crackle fix and the Gaming Mode shortcuts.

> **Unofficial fan-made pack. No game files are included.** You need your own legally obtained copy of the game. See [No affiliation](#no-affiliation).

## Before you start

- **Power and internet:** plug the Deck in and connect to Wi-Fi.
- **Graphics memory at 4 GB:** power the Deck off, hold **Volume Up** and press **Power**, then go to Setup Utility → Advanced → UMA Frame Buffer Size → **4G** → Save & Exit.
- **Free space:** 40 GB on the internal drive, plus room for your game folder.
- **Steam:** signed in on the Deck at least once.

## Install

1. Hold the power button and choose **Switch to Desktop**.
2. Open the [latest release](https://github.com/Discodave-Glitch/pengvin-deck-pack/releases/latest) and download **Source code (zip)**, under Assets.
3. Right-click the zip and extract it. Don't run it from inside the zip.
4. Open the folder, double-click **START-HERE** and press **Launch**.
5. Say whether your game files are already on the Deck, then pick your game folder. It's the one with `game_scarlett_master.exe` directly inside it.
6. If it asks for a Radicle passphrase, make one up and keep it private. Radicle is what downloads PengVIn.
7. Leave the window open. Allow 30 minutes or more, because PengVIn and its driver are built on your Deck.
8. Press **Yes** when it asks to restart Steam.

It's finished when it says **All done**. It then starts the game.

After that, play from Gaming Mode: **Library → Non-Steam → Grand Theft Auto VI**.

### Game files on a PC?

Choose **No, they're on my PC**. The pack installs [LocalSend](https://localsend.org) on the Deck and shows you the steps. On the PC, install the LocalSend program, not the web version, and send the whole folder over the same Wi-Fi.

### Only want the file transfer?

You don't need the pack for this. It uses LocalSend, a free app you can install yourself on a Steam Deck, Legion Go or Steam Machine:

1. In Desktop Mode, open **Discover** (the app store), search for **LocalSend** and install it.
2. On the PC, install the Windows program from [localsend.org](https://localsend.org), not the web version, which may not send whole folders.
3. Put both on the same Wi-Fi and open LocalSend on both.
4. On the PC, press **Send**, pick **Folder** and choose your game folder.
5. Click your device's name, then press **Accept** on the device. The files go into Downloads.
6. Move the folder to where you want to keep it before you choose it in the pack or PengVIn. The game may not start if you move it later.

## Legion Go and Steam Machine: install only

The pack has also been used to install PengVIn on a Legion Go and a Steam Machine. START-HERE puts on settings made for the Steam Deck (1280x800, low graphics, 15 real frames per second), so on a faster machine you may prefer to install PengVIn by itself and choose your own:

1. Do steps 1 to 3 above. You can skip the 4 GB graphics memory step.
2. Open the **pack-files** folder and double-click **1-Install-PengVIn**.
3. When it's done, open PengVIn, choose your game folder and install anything it says is missing. Game still on a PC? See [Only want the file transfer?](#only-want-the-file-transfer)
4. Pick your own resolution and graphics settings.

This doesn't add the Deck settings, the audio crackle fix or the Steam shortcuts, and it installs PengVIn's normal version instead of the nightly. Don't run START-HERE or 2-Apply-Deck-Settings afterwards unless you want the Deck settings.

## Presets

Open **PengVIn Launcher** to change preset, then close it before you play.

| Preset | Best for |
|---|---|
| `rt-clear` (default) | Best picture: missions, cutscenes and indoors |
| `rt-fast` | Turns off ray-traced lighting. It wasn't any faster in our test, and rooms lit only by a window can go black and white |
| `medium` | Better textures than low. Indoors can glow white |
| `low` | Lightest graphics. Indoors can glow white |

The pack always installs PengVIn's newest nightly (test build). You can update later from inside PengVIn Launcher, which keeps your own settings. Or close PengVIn and double-click START-HERE again, which also puts the pack's settings back after backing up yours.

The settings aim for 15 real frames per second, shown as 30 with frame generation. Busy parts of the city can dip below that. They were tuned on an LCD Steam Deck with 16 GB of memory.

## If something goes wrong

- **It says STOPPED:** read the message above it, fix that, then double-click START-HERE again. Finished steps are skipped or safely repeated.
- **There's a line starting `problem`:** that's the reason PengVIn gave. It's often a missing or damaged game file.
- **PengVIn says "Couldn't check for updates. Start Radicle":** close it and double-click START-HERE again, which starts Radicle and updates PengVIn, but also puts the pack's settings back. To keep your own settings, open Konsole in Desktop Mode, run the line below, enter the passphrase you made up when you installed it, then press **Try again** in PengVIn.
  ```
  PATH="$HOME/.radicle/bin:$PATH" rad node start
  ```
- **No sound from a DualSense controller's speaker:** the pack's crackling fix turns it off. To get it back, close PengVIn, open `/home/deck/.config/PengVIn/config.toml` in Desktop Mode, delete the line `PULSE_SERVER = "/nonexistent"`, save, and start PengVIn again. If crackling comes back, put the line back. Running START-HERE again also puts it back.
- **The Deck doesn't show up in LocalSend:** put both on the same Wi-Fi, not a guest network. If Windows asks about the firewall, allow Private networks.
- **The game won't start after you moved its folder:** move it back to where it was when you ran START-HERE.
- **The picture looks worse after changing Upscaler Quality in the game's PengVIn menu:** restart the game.

More detail is in [README.txt](README.txt).

## What it changes on your Deck

- Installs Radicle, the newest PengVIn nightly, and a Distrobox container called `pengvin`, all in your home folder
- Writes PengVIn's settings, after backing up any you already have
- Adds two Steam shortcuts, after backing up your shortcut list
- Installs LocalSend, only if you say your files are on a PC

Radicle is peer-to-peer, so while it's running your Deck may share PengVIn's public source code with others.

## No affiliation

This is an unofficial, fan-made project. It is not affiliated with, endorsed by, sponsored by or supported by Rockstar Games, Take-Two Interactive, Valve, Microsoft, AMD, Intel, the PengVIn developers, Radicle, LocalSend or anyone else named here. All names and trademarks belong to their owners and are used only to say what the pack works with.

**No game content:** this repository has no game files, keys or downloads of the game, and no links to any. Please don't ask for them or share them here. Use only a copy you legally own, and check that using it this way is allowed where you live.

**No warranty:** the pack is provided as it is, and you use it at your own risk. It installs third-party software and test builds that can crash or stop working. Back up anything important first. The author isn't responsible for lost data, damage, account problems or anything else that comes from using it.

**Support:** please don't contact the companies or projects above about problems with this pack.

## Credits

PengVIn, Radicle, Mesa, Distrobox and LocalSend are the work of their own developers, under their own licences. This pack only downloads them and sets them up.
