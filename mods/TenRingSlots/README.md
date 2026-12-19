# Ten Ring Slots — experimental source package

Experimental: the modified player asset package is included but the latest
six-necklace variant has not been verified in-game.
Extra widgets disappeared after an extended session with the earlier UI script.
After installing a fix for its 30-minute scanning limit, all ten ring icons
reappeared after a restart and screen reopening. The six extra widgets also
reappeared when the screen was reopened more than 30 minutes after script
reload. Loadouts, multiplayer, and conditional effects remain unverified.
Do not use this mod on a save you cannot restore. After moving the extra
columns left, all six extra ring widgets were visible without clipping in the
current window; other resolutions remain unverified.

The **six-necklace prototype** adds five amulet slots after the six extra ring
slots and places their widgets in a row to the right of the original amulet.
The previous five-necklace variant displayed all four added widgets and two
extra amulets were equipped in-game. The new sixth slot, amulet effects, slot
persistence, removal, loadouts, multiplayer, and screen fit at different
resolutions remain unverified. Do not use it on a valued save.

## Preparation

1. Exit the game and back up your saves outside the game and Steam Cloud folders.
2. Compare the installed Steam build with an independently verified build ID:
   `python check_game_build.py "C:\SteamLibrary\steamapps\appmanifest_1282100.acf" --expected-build BUILD_ID`.
   Replace the path and `BUILD_ID`. No fully compatible build is established;
   a match only checks identity, not compatibility. Stop if the build differs.
3. This repository includes the experimental player asset and package in
   `mods\TenRingSlots\assets`; source-only archives do not include them.
   Game assets remain their owners' property.
   Rebuilding the asset requires a legally obtained local
   `Character_Master_Player.json`, compatible Unreal tools, and packaging work
   outside this repository. `build_ten_ring_json.py` only generates JSON.
   The default builder remains ring-only. For the six-necklace variant, run
   `python mods\TenRingSlots\build_ten_ring_json.py --with-six-amulets` after setting
   `REMNANT2_MODDING_TOOLS`; it writes a separate
   `Character_Master_Player_TenRings_SixAmulets.json`. It does not install or
   package the asset. The matching UI and asset must be deployed together,
   after backing up saves; switching asset variants with extra equipment
   equipped risks save data.
4. With Remnant Mod Loader installed, the UI script belongs in
   `Remnant2\Binaries\Win64\Mods\TenRingSlots\Scripts\main.lua`; the local
   loader uses an `enabled.txt` file inside the mod directory to enable it.
   The matching ring asset package must also be enabled.
   Do not enable either component alone while extra rings are equipped.

## Removing

Keep both components enabled. Back up the current save separately, unequip
every extra ring and amulet, and verify all extra slots are empty after a restart before
disabling either component. The user reported removing all ten rings one at a
time without displacing the remaining rings, then re-equipping them, but the
extra widgets later disappeared. If any step fails or is uncertain, keep both
components enabled and restore a known-good pre-mod save instead. Do not
delete the only backup.
