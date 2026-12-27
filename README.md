# Fisch Macro

A macro for the Roblox game Fisch, for Windows. It works the way Natro Macro does for Bee Swarm Simulator: it looks at your screen and uses normal mouse clicks and key presses. It is not an executor. It doesn't inject anything and doesn't touch Roblox's memory or files.

![The Fishing page](pictures/fishing.png)

## What it does

- **Fishing:** casts, shakes and reels, and lets go of the cast on the green line
- **Harpoon and spear:** finds the fish by itself, or you aim and it does the pulling
- **Appraise:** keeps appraising until your fish has what you picked, up to a number of tries and coins you set
- **Enchant:** uses relics at the Keepers Altar until you get an enchant you picked, up to a number you set
- **Swap rods:** another rod at night or in the weather you choose
- **Bait:** goes to the next bait on your list when one runs out
- **Way back:** rejoins after a disconnect and goes back to your spot
- **Tab out:** plays in its own window, so your mouse stays free
- **Phone:** see and control the game from your phone, on the same Wi-Fi or through Discord
- **Alerts:** Discord messages for rare catches, low bait, disconnects and hourly reports

## Start

1. Download `Fisch Macro.exe` from the Releases page, or build it yourself (below).
2. Put it in its own folder. It saves its settings next to it.
3. Open Fisch, hold your rod and press **F1**.

| Key | What it does |
| --- | --- |
| F1 | Start |
| F2 | Pause or resume |
| F3 | Stop |
| F4 | Show what it sees while reeling |

Windows may warn you about the file, because it isn't signed. All the code is in `FischMacro.ahk`, so you can read it and build the program yourself.

## Good to know

- **Never share your `FischMacro.ini` or the `problems` folder.** The settings can hold your private Discord webhook link, and the folder has pictures of your screen.
- It was made and tested mostly on a 2560x1440 screen with Windows 11.
- Tab out asks for your Windows password once, and it doesn't work on every Windows edition.
- Game updates can break it. Check the rules of Fisch and Roblox yourself, and use it at your own risk.
- This project has nothing to do with Roblox or the makers of Fisch.

## Build it yourself

1. Install [AutoHotkey v2](https://www.autohotkey.com/) (64-bit).
2. Double-click `build.ahk`. It makes `Fisch Macro.exe`.

## Credits

- The program runs on [AutoHotkey](https://www.autohotkey.com/), which is under the GPL v2.
- The font is a renamed copy of [Barlow](https://github.com/jpt/barlow), under the SIL Open Font License (`fonts/OFL.txt`).
