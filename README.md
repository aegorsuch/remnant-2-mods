# Remnant II Mods

## Purpose and Capabilities

Experimental mod sources:

- **Ten Ring Slots** adds six ring slots using a modified player asset and a Lua equipment UI.
- **Consumables and Relics** combines owned-item refills, extended effects, concoction stacking, relic charges, and active-consumable indicators.
- **Cream Handler Dog** experiments with local companion materials and blue eyes.

## Status

Work in progress; not a ready-to-install release. On December 19, 2026, all ten ring IDs survived a restart, six added ring widgets appeared, and several ring actions were active. The user reported removing all ten rings one at a time without displacing the remaining rings, then re-equipping them, but the extra widgets later disappeared. The earlier UI script stops scanning after 30 minutes; with a revised script, all six extra widgets reappeared when the screen was reopened more than 30 minutes after reload. Loadouts, multiplayer, and all conditional effects remain unverified. Keep the matching ring asset package and UI enabled while extra equipment is equipped.

An experimental six-necklace build adds five amulet slots and aligns ring columns. In-game verification is pending; back up saves and keep the matching asset package and UI enabled.

The dog cosmetic prototype was hotloaded against the local companion. The user confirmed its cream coat and blue eyes after adjustments. An earlier test was followed by a 35-second game-thread freeze of unknown cause; later short tests did not repeat it. Restart persistence, long-term stability, and multiplayer remain unverified. It uses no packaged game assets.

The consolidated consumables script was tested in-game on December 19, 2026: consuming Antidote restored its quantity to three, corrosion resistance increased from 20 to 35, and active-item markers appeared. A one-shot test reduced relic charges from three to two, and the mod restored them to three. After a restart, ten concoction actions were active, including Mudtooth's Elixir and Sacred Lakewater, with an XP modifier of 15 and grey-health regeneration of about 2.2. Not all effects or multiplayer behavior were verified. Do not run the script alongside its original component mods: that would duplicate their effects and hooks. Concoction changes may persist after mod removal.

The alphabetical sorter is an inactive experiment and is not included in the consolidated script.

## Point of Contacts

Open an issue in this repository.

## Ports Required

None.

## Equipment Required

Remnant II on Windows and a compatible Remnant Mod Loader installation.

## Equipment Supported

Steam version of Remnant II; game updates may break compatibility.

## Compilation

Run `python mods\ConsumablesAndRelics\build.py` to regenerate the combined Lua script from its component sources. This does not install or enable it.

Ten Ring Slots includes an experimental modified player asset and matching package. Rebuilding it needs a locally obtained player asset and compatible Unreal modding tools. Set `REMNANT2_MODDING_TOOLS` to the directory containing `Character_Master_Player.json` before running its builder. The builder emits a modified JSON file; it does not package or install the asset.

Run `python build_packages.py <empty-output-directory>` to create experimental source-only archives. See each mod's README for preparation and removal guidance. `check_game_build.py` compares a Steam manifest against a separately verified build ID; no fully compatible build is established, and the check does not run automatically in-game.

## Developer Notes

The modified player asset and matching package are included with permission. Saves, other game assets, third-party mods, and modding tools are excluded. Back up saves locally before testing.

## License

Original code is licensed under [GPL-3.0](LICENSE). Remnant II and its included assets remain their owners' property; the code license does not apply to those assets.
