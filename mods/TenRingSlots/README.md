# Ten Ring Slots — experimental source package

Not ready to install: the required modified player asset package is not included.
Loadouts, multiplayer, multi-slot removal and re-equipping, and conditional
effects remain unverified. Do not use this mod on a save you cannot restore.

## Preparation

1. Exit the game and back up your saves outside the game and Steam Cloud folders.
2. Compare the installed Steam build with an independently verified build ID:
   `python check_game_build.py "C:\SteamLibrary\steamapps\appmanifest_1282100.acf" --expected-build BUILD_ID`.
   Replace the path and `BUILD_ID`. No fully compatible build is established;
   a match only checks identity, not compatibility. Stop if the build differs.
3. This package contains `TenRingSlots\Scripts\main.lua`, not the player asset
   package. Building that asset requires a legally obtained local
   `Character_Master_Player.json`, compatible Unreal tools, and packaging work
   outside this repository. `build_ten_ring_json.py` only generates JSON.
   Never distribute game assets.
4. With Remnant Mod Loader installed, the UI script belongs in
   `Remnant2\Binaries\Win64\Mods\TenRingSlots\Scripts\main.lua`; the local
   loader uses an `enabled.txt` file inside the mod directory to enable it.
   The matching separately built ring asset package must also be enabled.
   Do not enable either component alone while extra rings are equipped.

## Removing

Keep both components enabled. Back up the current save separately, unequip
every extra ring, and verify all extra slots are empty after a restart before
disabling either component. One extra ring was removed and re-equipped in
testing; multi-slot removal is not verified. If any step fails or is uncertain,
keep both components enabled and restore a known-good pre-mod save instead.
Do not delete the only backup.
