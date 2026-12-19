# Cream Handler Dog — experimental

**Experimental:** a 35-second game-thread freeze occurred shortly after an
earlier live test; its cause remains unknown. Later short tests did not show a
repeat, but long-term stability, multiplayer, game-version compatibility, and
behavior after a respawn remain unverified.

This Lua prototype changes the local Handler companion's fur and body
materials and uses a blue iris texture already loaded by the game. It retains
the original fur textures. The user confirmed the live cream-colored appearance
and blue eyes; persistence through a restart or respawn remains unverified.
It does not include game assets or intentionally modify saves.

The blue iris requires an existing game texture to be loaded. No compatible
game version is established.

## Installation

Back up saves before testing. With a compatible Remnant Mod Loader installed,
copy `Scripts\main.lua` into
`Remnant2\Binaries\Win64\Mods\HandlerDogWhite\Scripts\main.lua` and create an
empty `enabled.txt` in the `HandlerDogWhite` directory.

## Removal

Disable or remove the mod, then restart the game to restore the dog's original
materials. Removing the script alone does not immediately undo changes on a
dog already present in the current session.

`diagnostics\material_probe.lua` is a separate read-only material diagnostic;
it is not needed to run the cosmetic.
