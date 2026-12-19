"""Create source-only experimental mod archives."""

import argparse
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parent
MODS = {
    "TenRingSlots": [
        "Scripts/main.lua",
        "build_ten_ring_json.py",
    ],
    "ConsumablesAndRelics": [
        "Scripts/main.lua",
        "build.py",
        "modules/Consumables3.lua",
        "modules/CurativesInfinite3.lua",
        "modules/InfiniteConcoctions.lua",
        "modules/RelicCharges3.lua",
        "modules/ActiveConsumableIndicators.lua",
    ],
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="directory for the archives")
    output = parser.parse_args().output
    output.mkdir(parents=True, exist_ok=True)
    targets = [output / f"{name}-experimental-source.zip" for name in MODS]
    if any(target.exists() for target in targets):
        parser.error("an output archive already exists; choose an empty output directory")
    for name, files in MODS.items():
        target = output / f"{name}-experimental-source.zip"
        with ZipFile(target, "x", ZIP_DEFLATED) as archive:
            archive.write(ROOT / "LICENSE", "LICENSE")
            archive.write(ROOT / "check_game_build.py", "check_game_build.py")
            archive.write(ROOT / "mods" / name / "README.md", "README.md")
            for path in files:
                archive.write(ROOT / "mods" / name / path, f"{name}/{path}")
        print(f"Wrote {target}")


if __name__ == "__main__":
    main()
