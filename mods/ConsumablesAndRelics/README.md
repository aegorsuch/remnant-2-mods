# Consumables and Relics — experimental source package

Not ready to install. Effects and multiplayer behavior remain incompletely
verified; concoction stacking flags, stat changes and extended durations may
persist in saves after disabling this mod. No automatic safe reversal is
available. Use only a save you can restore.

## Preparation

1. Exit the game and back up your saves outside the game and Steam Cloud folders.
2. Compare the installed Steam build with an independently verified build ID:
   `python check_game_build.py "C:\SteamLibrary\steamapps\appmanifest_1282100.acf" --expected-build BUILD_ID`.
   Replace the path and `BUILD_ID`. No fully compatible build is established;
   a match only checks identity, not compatibility. Stop if the build differs.
3. With Remnant Mod Loader installed, put `ConsumablesAndRelics\Scripts\main.lua`
   under `Remnant2\Binaries\Win64\Mods`. The local loader uses an `enabled.txt`
   file inside the mod directory to enable it. Do not run original component
   mods alongside this script; their hooks and effects would duplicate.
4. The bundled modules are source for rebuilding with `build.py`; the
   alphabetical sorter is not included in the running script.

## Removing

Exit the game, preserve a separate copy of the current save, and disable the
script. Disabling it does **not** undo persistent effects or stat changes.
For a known clean state, restore a verified pre-mod save using your normal
save and Steam Cloud procedures. This can lose progress since that backup.
Do not delete the only backup or assume expiring effects reverses stat changes.
