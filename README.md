# Admin Menu Mod

Opens The Last Caretaker's own built-in admin menu with **F1**, adds a search box that
finds any cheat in it, and fills in buttons and items the menu is missing. It also adds a
button that puts the game's own weather back after the menu's Weather page has changed it.

**Works on Update 8.0 "Project Crossing"** (tested on build 0.12.0.656598, Unreal Engine
5.8). The mod is plain Lua and ships no cooked assets, so an engine update does not take it
down. Since Update 7 the game shows a "Mods detected" notice the first time each new game
build starts with UE4SS installed - select OK to play with mods. It remembers the answer
until the next game update.

The game already contains a full admin panel. It just has no key bound to it. This mod
binds one, and fills in what the developers left out.

> **Not included yet:** the 2026-08-31 patch added three bulk containers and the cheat
> menu got buttons for none of them. Only Bulk Battery can be added without risking the
> game — see [Why not the bulk tanks](#why-not-the-bulk-tanks). Bulk Petrol Tank and Bulk
> Diesel Tank are deliberately left out until the game makes them reachable.

## Download

**[Latest release](https://github.com/Nerfus-TLC/TLC-AdminMenuMod/releases/latest)** — two
archives, pick one:

| | |
|---|---|
| `AdminMenuMod-<ver>-with-UE4SS.zip` | Everything, UE4SS included. Extract into `Voyage\Binaries\Win64\` and start the game. |
| `AdminMenuMod-<ver>.zip` | Just the mod, for anyone already running UE4SS. Same place. |

Nothing to edit either way. The mod enables itself.

Also on **[Nexus Mods](https://www.nexusmods.com/thelastcaretaker/mods/230)** - same files,
and the place for comments, endorsements and update notifications.

## What it does

* **F1** opens and closes the game's admin menu.
* **You can walk while the menu is open.** The mouse works the menu and the movement keys
  still move the character, so several things can be placed one after another without
  closing the menu in between. The camera stays still until the menu closes.
* **CTRL + F1** is a panic key. It hands input back to the game whatever state the menu
  is in, so a stuck menu never means killing the game.
* **Search every cheat at once**, from a box at the top of the *Cheats* page. See
  [Searching the menu](#searching-the-menu).
* Adds **Bulk Battery** and **Fill Station** to *Cheats → Spawn/Craft → Storage Modules*.
  They look like the buttons the game ships, because their appearance is copied from a
  neighbouring button at runtime, and they build through the game's own crafter - build
  animation, correct starting charge - three metres in front of you.
* Adds **seven items the Items page is missing**: ONi Gigagen, Petagen, FLO EH-15 Electric
  Heater, Antlers, Blinking hat, Green hat and Red hat. They have a green background and
  work like every other item there: hats go into your inventory, modules drop in beside you.
* Adds **Reset Weather to Default** at the bottom of the menu's *Weather* page. See
  [Weather stuck after using the admin menu](#weather-stuck-after-using-the-admin-menu).

Everything is in the menu. The mod adds no console commands.

## Searching the menu

The Cheats page has more than a thousand buttons spread over dozens of pages. Type two
letters or more in the box at the top of the left column and the matching buttons take the
place of the page buttons, each with the page it comes from: *Bulk Battery (Storage)*.
Clicking a result does exactly what the real button does. Clear the box to get the page
buttons back.

* Up to 30 results are shown. If there are more, the last line says how many - keep typing.
* *Trigger Crash*, *Erase save* and the save management buttons are never offered.
* The individual patterns on the *Patterns* page are not searched, because the game only
  lists one type at a time.
* The game's own item list holds many entries with the same name. They are the game's, not
  duplicates made by the search.

## Weather stuck after using the admin menu

Update 6 "The Jump" made temperature part of the game: cold now hurts you and slows you
down. The *Customize* option on the admin menu's Weather page changes the weather that
covers the whole world, and that change is saved with your game. If you have ever used
it, a snowy region can stay warm and sunny for good, and the game itself has no way to
undo it.

**Reset Weather to Default**, at the bottom of the Weather page, does. Press it, then save
the game. The label changes to *Weather reset - save to keep* so you can see it worked,
and cold regions are cold again.

It puts the world-wide weather back to the game's own preset and removes any preset you
picked in the menu this session. Nothing else is touched: the game's regional weather -
the snow biome and the local wind and rain zones the game spawns - is left alone.

## Why Lua

A mod shipped as cooked blueprint assets is tied to the engine version it was cooked for.
When the game moves to a new engine version, as it did on 2026-08-31 from 5.7 to 5.8.1,
those assets stop loading and the mod has to be rebuilt.

This mod is plain Lua. It ships no game content and no compiled assets. It asks the game
to open a widget the game already has, and to build an item the game already knows how to
build, so an engine bump does not break it.

## Why not the bulk tanks

The 2026-08-31 patch added three bulk storage containers, and the cheat menu got buttons
for none of them. Only one of the three can be added honestly.

The game builds modules through an item system that addresses everything by soft asset
reference. **Bulk Battery** is in the game's craftable list, as "Large Battery", so the
mod can ask the game's own crafter to build it and everything comes out right.

**Bulk Petrol Tank** and **Bulk Diesel Tank** are not in that list - not in the craftable
enum, not in the recipe data. The only way to place them is to spawn the actor directly,
which produces a module the game never initialised: a fill gauge showing charge that is
not there, and, in testing, a hard crash inside the module's own startup. A mod that can
crash the game is worse than a mod that does less, so those two are left out.

## Requirements

**UE4SS**, a build that supports Unreal Engine 5.8. The `-with-UE4SS` archive ships the
official **UE4SS v4.0.0** release unmodified, so with that one there is nothing more to get.

With the mod-only archive, install UE4SS yourself first: the stable **v4.0.0** release or
newer from [RE-UE4SS releases](https://github.com/UE4SS-RE/RE-UE4SS/releases). v4.0.0 is
the first stable release that knows Unreal Engine 5.8 - the older stable v3.0.1 does not.
The search box and the seven extra items need v4.0.0. On the experimental build `24b12662`
that versions 1.0.0 to 1.1.0 shipped with, they are left out and the rest works. That build
reports itself as `v3.0.1 Beta #0` in `UE4SS.log`, the same version number as the old
stable release, so go by the commit and the asset date, not the version string.

Check the release **asset** date rather than the tag date when judging how current a
build is. The tag can be years older than the file.

## Install

1. Install UE4SS into the game, so that `dwmapi.dll` and `ue4ss/` sit in the folder
   below. If you took the `-with-UE4SS` archive, extracting it there does this for you:

   ```
   <SteamLibrary>/steamapps/common/Voyage/Voyage/Binaries/Win64/
   ```

2. Extract the `ue4ss` folder from the release archive into that same folder. You should
   end up with:

   ```
   Voyage/Binaries/Win64/ue4ss/Mods/AdminMenuMod/enabled.txt
   Voyage/Binaries/Win64/ue4ss/Mods/AdminMenuMod/Scripts/*.lua
   ```

3. Start the game and load a save. Press **F1**.

There is nothing to edit. `enabled.txt` turns the mod on by itself - `mods.txt` does not
need touching.

## Uninstall

Delete `ue4ss/Mods/AdminMenuMod`. The mod writes no files and changes no settings. What
you do in the admin menu - modules you build, weather you change on the Weather page - is
saved with your game and stays after the mod is gone. **Reset Weather to Default** only
ever puts the weather back to the game's own values, so if you changed the weather, press
it and save before you uninstall.

## Known behaviour

**A module put down on the boat does not follow the deck through the swell.** It stays
where the world put it while the boat rides up and down. This is not a fault in the mod -
the game's own admin menu does the same with its own modules.

To make one part of the boat, it has to go through the game's own building. Small modules
can simply be picked up and placed. Larger ones - Medium Battery and Bulk Battery among
them - cannot be carried at all: break them down with the **Dismantle Tool** for parts,
then build them again from the in-game build menu.

## If F1 does nothing

Look for `ue4ss/UE4SS.log`. If it is not there, UE4SS never started, and the cause is
almost always `dwmapi.dll`, the UE4SS loader. Without it the game starts as normal but
loads no mods at all. It has to sit in `Voyage/Binaries/Win64/`, next to
`VoyageSteam-Win64-Shipping.exe` and the `ue4ss/` folder. The usual ways it ends up
somewhere else:

* in the top `Voyage/` folder, next to `Voyage.exe`, instead of in `Binaries/Win64/`
* in an extra subfolder that Windows' *Extract All* creates
* left behind when the files are moved or copied by hand

If the file is where it should be, check whether your antivirus has quarantined it. On
Steam Deck or Proton, set the game's launch options to
`WINEDLLOVERRIDES="dwmapi=n,b" %command%`.

## If F1 is taken

If another mod has already bound F1, this mod does not take the key. `UE4SS.log` says so,
and `TOGGLE_KEY` at the top of `main.lua` is where to pick another one. CTRL + F1 is
registered either way.

## Reporting a problem

`Voyage/Binaries/Win64/ue4ss/UE4SS.log` records what the mod did, step by step, right up
to the moment anything went wrong. Attach it to any bug report - the last line before a
crash usually names the exact call that caused it.

## Building from source

`tools/build.ps1` produces both release archives.

Four of the files under `AdminMenuMod/Scripts` are developer tools and are deliberately
left out of them: **`menu.lua`** adds a `menuscan` command that walks the game's live
widget tree, **`craft.lua`** adds `craftlist` and `craftdata`, which read the game's
craftable list and recipe data, **`patterns.lua`** adds `patterns`, which lists the build
and craft patterns not yet unlocked, and **`weather.lua`** adds `weatherscan`, which lists
every weather volume in the world with its priority, climate and preset, plus commands
that change a volume - each previews first and only acts with `confirm`. `main.lua` loads
them with `pcall`, so their absence is normal.

They are worth keeping. If a patch renames the menu panel this mod injects into,
`menuscan` finds the new name in a minute. If a patch makes the bulk tanks craftable,
`craftlist bulk` is the command that says so.

`tools/` also holds `luacheck.py`, which checks the Lua for syntax errors and for local
functions used before they are declared, `test_weatherreset.py`, which runs the weather
reset against stand-in objects without the game, `test_search.py`, which does the same for
the search, and `jmap.py`, which reads objects out
of a UE4SS reflection dump.

## Licence

MIT, © 2026 Nerfus. See [LICENSE](LICENSE).

UE4SS is a separate project, MIT licensed, © 2022 Narknon. It is not part of this
repository. The `-with-UE4SS` release archive redistributes the official build unmodified,
with its licence alongside it in `ue4ss/LICENSE`.
