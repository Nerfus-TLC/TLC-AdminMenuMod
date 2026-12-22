# Changelog

## 1.2.0 - 2026-12-22

* **Search every cheat at once.** A search box at the top of the Cheats page looks through
  the pages under it: items, parts, materials, weapons, modules, weather and the rest. Type
  two letters or more and the results replace the page buttons; clear the box to get them
  back. Clicking a result does exactly what the real button does. Buttons that crash the
  game, erase a save or manage saves are never offered as results, and the individual
  patterns on the Patterns page are not searched.
* **Seven items the menu's Items page is missing:** ONi Gigagen, Petagen, FLO EH-15 Electric
  Heater, Antlers, Blinking hat, Green hat and Red hat. They have a green background.
* **Fill Station**, next to Bulk Battery on the Storage Modules page.
* Bulk Battery and Fill Station are now built three metres in front of you. When something
  was in the way they could be built right on top of you and leave you stuck inside.
* CTRL + F1 is registered even when another mod has taken F1. Before, losing F1 meant losing
  the panic key too.
* The search box and the seven items need UE4SS v4.0.0 or newer. On an older build they are
  left out and everything else works as before.
* Tested on Update 8.0 "Project Crossing" (build 0.12.0.656598) with UE4SS v4.0.0.

## 1.1.1 - 2026-11-27

* The *with UE4SS* archive now ships **UE4SS v4.0.0**, the first stable UE4SS release that
  supports Unreal Engine 5.8, with a run of crash fixes since the experimental build used
  before. The mod itself is unchanged.
* Tested on Update 7 "Code Connection" (beta build 0.11.0.655503) with UE4SS v4.0.0 and
  with the earlier experimental build `24b12662`.
* Since Update 7 the game asks once per game build whether to start with mods
  ("Mods detected"). Select OK.

## 1.1.0 - 2026-10-11

* **Reset Weather to Default.** A new button at the bottom of the admin menu's Weather
  page puts the game's own weather back.

  Update 6 "The Jump" made temperature part of the game: cold now hurts and slows you
  down. The Weather page's *Customize* option changes the weather that covers the whole
  world, and that change is saved with your game, so a snowy region can stay warm and
  sunny for good. The button resets the world-wide weather to the game's own preset and
  removes any preset picked in the menu this session. Save the game afterwards to keep
  it. The label changes to "Weather reset - save to keep" so you can see it worked.

  Nothing else is touched: the game's regional weather - the snow biome and the local
  wind and rain zones the game spawns - is left alone.
* Tested on Update 6 "The Jump" (build 0.8.5.653002).

## 1.0.1 - 2026-10-02

* **Walk while the menu is open.** Input is now shared between the menu and the game:
  the mouse works the menu and the movement keys still move the character. Placing
  several things in a row no longer means closing the menu, moving and opening it again.
* The camera stays still while the menu is open, so moving the cursor over the menu does
  not turn the view.

## 1.0.0 - 2026-09-05

First release.

* **F1** opens and closes the game's own admin menu.
* **CTRL + F1** panic key restores input from any state.
* **Bulk Battery** added to *Cheats → Spawn/Craft → Storage Modules*. It is styled from a
  neighbouring button so it matches the rest of the menu, and it is built by the game's
  own crafter, so it arrives with the build animation, the right starting charge and the
  right position on the ground.
* No console commands. Everything the mod does is in the menu.

### Not included yet

**Bulk Petrol Tank** and **Bulk Diesel Tank** are missing from the game's cheat menu too,
and this release does not add them.

They are not in the game's craftable list - neither in the craftable enum (66 entries)
nor in the recipe data (57), and no item asset for them can be reached. The only way to
place them is to spawn the module actor directly, and doing that produces a module the
game never initialised: a fill gauge showing charge that is not there, and, in testing,
a hard crash inside the module's own startup.

They are left out on purpose rather than shipped broken. If a future game patch adds them
to the craftable list, adding the buttons is a two line change - see `M.ADDITIONS` in
`catalog.lua`.

---

Written in Lua against the game's own API, so an engine version bump does not break it
the way a cooked blueprint does. Built and tested on Unreal Engine 5.8.1.
