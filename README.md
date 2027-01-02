![PengVIn Setup: free one-click setup for Steam Deck, Steam Machine, Legion Go, ROG Ally and Linux PC. Unofficial, fan-made.](images/banner.png)

# PengVIn Setup

One double-click sets up [PengVIn](#credits) on a Steam Deck, Steam Machine, Legion Go, ROG Ally or Linux PC. A window walks you through it and finishes with two apps, the game and PengVIn Launcher, on your desktop and in Steam with their pictures.

> **Unofficial fan-made pack. No game files are included.** You need your own legally obtained copy of the game. See [No affiliation](#no-affiliation).

![The first page of the setup window, with Steam Deck, Steam Machine, Legion Go, ROG Ally and Linux PC](images/setup.png)

**All five are supported.** The window spots what you're using and shows the card for your handheld: **ROG Ally** on an Ally, **Legion Go** on everything else. So you'll see four cards, not five.

## What's been tested

**Tested on 2 January 2027:** works with PengVIn 0.3.4 and the latest Nightly on a Steam Deck. The setup installs the Nightly, so you'll get 0.3.4 when it's added there.

| Device | Settings it gets | Tested? |
|---|---|---|
| **Steam Deck** | Tuned for the Deck, with an audio crackle fix | Yes, on an LCD Deck |
| **Legion Go, Go S and Go 2** | The Steam Deck settings, on SteamOS or Bazzite | Used on the original Go and the Go S (Z1 Extreme), with owners reporting 30 fps. These settings are new on the Go 2 |
| **ROG Ally models** | The Steam Deck settings, on SteamOS or Bazzite | New, not tested on a real Ally yet |
| **Steam Machine** | PengVIn's own | An earlier version of this pack was used to install on one. This window is new there |
| **Linux PC, AMD graphics** | To suit your graphics card | New, not tested on a real PC yet |
| **Linux PC, NVIDIA graphics** | PengVIn's own | **Early testing. Not tested by us. It can freeze or restart your PC, so expect problems** |

On a PC it works with Ubuntu, Mint, Fedora, Arch, CachyOS and Bazzite types of Linux. It isn't for Windows or Android.

## Before you start

- **Linux on your device:** a Legion Go or ROG Ally running Windows needs [Bazzite](https://bazzite.gg) or SteamOS installed first. This pack doesn't open on Windows.
- **Power and internet:** plug in and connect to Wi-Fi.
- **Free space:** 40 GB on the drive with your home folder, plus room for your game folder.
- **Steam:** installed and signed in at least once. Without it you still get the desktop shortcuts.
- **Steam Deck, graphics memory at 4 GB:** power the Deck off, hold **Volume Up** and press **Power**, then go to Setup Utility → Advanced → UMA Frame Buffer Size → **4G** → Save & Exit. The window checks this, and its **Restart into BIOS** button takes you to that menu.
- **Legion Go, graphics memory at 4 GB, or 6 GB if yours has 32 GB of memory:** power it off, hold **Volume Up** and press **Power**, then go to BIOS Setup → More Settings → Configuration → UMA Frame Buffer Size (it may be under Display Settings). The window checks this too.

## Install

1. On a Deck, Steam Machine, Legion Go or ROG Ally, hold the power button and choose **Switch to Desktop**.
2. Open the [latest release](https://github.com/Discodave-Glitch/pengvin-deck-pack/releases/latest) and download **PengVIn-Setup.zip**, under Assets.
3. Right-click the zip and extract it. Don't run it from inside the zip.
4. Open the folder and double-click **START-HERE**. Choose **Launch**, **Execute** or **Continue** if it asks. On Ubuntu, right-click it and choose **Allow Launching** first.
5. Pick your device, then your game folder. It's the one with `game_scarlett_master.exe` directly inside it.
6. Close games and web browsers, press **Install** and leave the window open. Allow up to an hour on a handheld, because PengVIn is built on your own device. On a PC it may ask for your password to install build tools.
7. Press **Restart Steam** when it asks.

When it says **All done**, press Play, or play from Gaming Mode: **Library → Non-Steam → The game**.

### Game files on a PC?

Choose that in the window. It installs and opens [LocalSend](https://localsend.org) and shows you each step. On the PC, use the LocalSend program, not the web version, and send the whole folder over the same Wi-Fi. When it arrives, the window moves it to your Games folder.

### SD card or external drive?

That works, as long as it's plugged in whenever you play. The window explains it. Don't move the game folder afterwards.

## Open it again any time

Double-click **START-HERE** again to:

- **Update** PengVIn and keep your own settings
- **Fix a problem** or put the shortcuts and pictures back
- **Update presets** on a Steam Deck. It puts in the newest ones without rebuilding anything
- **Set up again** from the start. Your old settings are backed up first

### It keeps itself up to date

From version 3.0.0, opening **START-HERE** checks this page for a newer version of the setup. If there is one, it asks. Press **Update now** and it downloads it, replaces itself in the same folder and opens again. Press **Not now** and it carries on as normal. If anything goes wrong, the version you had is put back.

Have an older version? Download 3.0.0 from the [latest release](https://github.com/Discodave-Glitch/pengvin-deck-pack/releases/latest). Your game, saves and settings stay as they are.

## Steam Deck presets

Open **PengVIn Launcher** to change preset, then close it before you play.

| Preset | Best for |
|---|---|
| `recommended` (default) | Start here. The smoothest to look at |
| `quick` | The quickest controls, with a few more hitches |
| `steady` | The fewest hitches, with slower controls |
| `original` | What `recommended` was before version 3.2.0. Less smooth |

The first three use Intel's XeSS frame generation at 4x. The game itself runs at about 10 to 15 frames per second and frame generation fills in the rest, so it looks smoother than it feels.

### Full Speed

Below 15 real frames per second the game used to run in slow motion, and frame generation can't change that. From version 3.2.1 the pack adds **Full Speed**, a small PengVIn mod that fixes it. It's on for every preset. On our test route:

| Preset | Game speed before | Full Speed, slider at 100 |
|---|---|---|
| `recommended` | 74% | 99% |
| `quick` | 74% | 97% |
| `original` | 79% | 99% |
| `steady` | 66% | 99% |

It costs 1 to 4 of the frames per second you see.

There's a **Game speed** slider, from 70 to 100. It starts at 95, just under normal speed. To change it, pause the game and open **Settings → PengVIn → Mods**. 100 is normal speed. To switch it off completely, use the **Mods** tab in PengVIn Launcher. Updates leave your choice alone.

It only changes the running game's memory. No game files are touched, and the source is in `pack-files/full-speed`. The pack adds it on a Steam Deck, Legion Go, ROG Ally and other handhelds with SteamOS or Bazzite. It's only been tested on a Steam Deck so far. If your handheld already runs above 15 real frames per second, set the slider to 100.

**Already have the pack?** Open START-HERE, press **Update now**, then **Update presets** on a Steam Deck or **Update PengVIn** on any other handheld.

Two tips:

- **Number plates or mirrors look doubled?** That's from the 4x. In **PengVIn Launcher**, open **Settings → Graphics → Frame Generation** and set **Multiplier** to **3x**. It's cleaner but a bit less smooth.
- **Leave the Upscaling settings in the game's pause menu alone.** On a Steam Deck they say FSR 3.1 even while FSR 4 is running, and changing them there can save the wrong one. Use PengVIn Launcher instead.

**Already have the pack?** Open START-HERE and press **Update presets**. It takes seconds and nothing is rebuilt. Your old settings are saved first, the preset you picked stays picked, and it asks before replacing any you've changed. `alternative` and `basic` stay if you have them.

## Legion Go and ROG Ally presets

**Set the speed slider to 100.** The speed fix is mainly for the Steam Deck. If yours already runs above 15 real fps, 95 makes the game slightly slower than normal. Pause the game, open **Settings → PengVIn → Mods** and set **Game speed** to 100.

These keep the older set until the new ones have been tested there: `recommended` (default), `alternative` if the picture looks wrong, and `basic` for the lightest graphics, where indoors can glow white.

## If something goes wrong

The window says what happened and what to do. Press **Try again** once you've fixed it, and it carries on from there.

- **Still stuck:** press **Report a problem**. It saves a log on your desktop and opens a report here for you to check and post. It takes out your username and other personal details, but read it before you post it.
- **It stops while downloading PengVIn:** it needs `oak.radicle.garden`, a web server that has PengVIn's public source code. If that's busy, wait a few minutes and try again. The newest build then comes by torrent, or from the same server if your internet provider blocks torrents.
- **The window doesn't open:** open a terminal in the folder and run `bash START-HERE.sh`.
- **PengVIn asks for Radicle when it updates:** that's an older PengVIn. Open START-HERE and choose **Update**. Newer ones don't need it.
- **The game has no sound at all:** open START-HERE, choose **Fix a problem**, then **No sound at all**. It checks the sound files PengVIn uses and puts back any that are damaged.
- **No sound from a DualSense controller's speaker on a Deck, Legion Go or ROG Ally:** choose **Set up again** and tick the DualSense box.
- **Your device doesn't show up in LocalSend:** put both on the same Wi-Fi, not a guest network. If Windows asks about the firewall, allow Private networks.
- **The game won't start after you moved its folder:** move it back, or open START-HERE and pick it again.

## What it changes

- Installs PengVIn's newest nightly (test build) in your home folder. SteamOS and Bazzite types also get a Distrobox container called `pengvin`. Other PCs get the build tools PengVIn needs, installed with your password
- Writes PengVIn's settings, after backing up any you already have
- Adds two Steam shortcuts, after backing up your shortcut list, plus desktop and menu shortcuts. The game's pictures are downloaded from SteamGridDB. Pictures you picked yourself are left alone
- Installs LocalSend, only if you say your files are on a PC
- Asks GitHub for this setup's newest version each time you open it. Nothing about you or your device is added to that

PengVIn's own installer downloads its newest build by torrent, so other people sharing it can see your internet address, as with any torrent. This is PengVIn's public source code only, never game files.

Used an older version of this pack? It installed Radicle, which isn't needed any more. It's left where it is, in `~/.radicle`.

## No affiliation

This is an unofficial, fan-made project. It is not affiliated with, endorsed by, sponsored by or supported by Rockstar Games, Take-Two Interactive, Valve, Microsoft, AMD, Intel, the PengVIn developers, Radicle, LocalSend or anyone else named here. All names and trademarks belong to their owners and are used only to say what the pack works with.

**No game content:** this repository has no game files, keys or downloads of the game, and no links to any. Please don't ask for them or share them here. Use only a copy you legally own, and check that using it this way is allowed where you live.

**No warranty:** the pack is provided as it is, and you use it at your own risk. It installs third-party software and test builds that can crash or stop working. Back up anything important first. The author isn't responsible for lost data, damage, account problems or anything else that comes from using it.

**Support:** please don't contact the companies or projects above about problems with this pack.

## Credits

PengVIn, Radicle, Mesa, Distrobox and LocalSend are the work of their own developers, under their own licences. This pack only downloads them and sets them up.

The PengVIn Launcher pictures in `pack-files/launcher-art` are made from PengVIn's own artwork, which is under the [GNU GPL v3](https://www.gnu.org/licenses/gpl-3.0.html). The game's pictures aren't in this pack. They're downloaded from [SteamGridDB](https://www.steamgriddb.com), where nativecoruscant, mipai, Howard_stevenson, r_dsgnd and apfelspeier shared them, and they belong to their owners.
