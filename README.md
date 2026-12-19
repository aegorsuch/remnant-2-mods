# Remnant II Mods

## Purpose and Capabilities

Two experimental mod bundles:

- **Ten Ring Slots** adds six ring slots using a modified player asset and a Lua equipment UI.
- **Consumables and Relics** combines owned-item refills, extended effects, concoction stacking, relic charges, and active-consumable indicators.

## Status

Work in progress; not a ready-to-install release. The ten-ring UI and slot asset were tested together in one session, but persistence of all six extra rings, loadouts, and multiplayer remain unverified. Keep both ten-ring components enabled while extra rings are equipped.

The consolidated consumables script has not been tested in-game. Do not run it alongside its original component mods: that would duplicate their effects and hooks. Concoction changes may persist after mod removal.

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

Ten Ring Slots additionally needs a locally obtained player asset and compatible Unreal modding tools. Set `REMNANT2_MODDING_TOOLS` to the directory containing `Character_Master_Player.json` before running its builder. The builder emits a modified JSON file; it does not package or install the asset. The game asset and generated packages are not distributed here.

## Developer Notes

Only custom source is stored here. Saves, game assets, third-party mods, and modding tools are excluded. Back up saves locally before testing.

## License

Original code is licensed under [GPL-3.0](LICENSE). Remnant II and its assets belong to their respective owners.
