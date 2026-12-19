import argparse
import copy
import json
import os
from pathlib import Path

parser = argparse.ArgumentParser()
amulets = parser.add_mutually_exclusive_group()
amulets.add_argument("--with-amulets", action="store_true", help="add four experimental amulet slots")
amulets.add_argument("--with-six-amulets", action="store_true", help="add five experimental amulet slots")
args = parser.parse_args()

root = Path(os.environ["REMNANT2_MODDING_TOOLS"])
asset = json.loads((root / "Character_Master_Player.json").read_text(encoding="utf-8-sig"))
inventory = next(e for e in asset["Exports"] if e.get("ObjectName") == "Inventory")
slots = next(p["Value"] for p in inventory["Data"] if p.get("Name") == "EquipmentSlots")


def slot_name(slot):
    return next(p["Value"] for p in slot["Value"] if p["Name"] == "NameID")


if len(slots) != 23 or [slot_name(s) for s in slots[12:16]] != ["Ring1", "Ring2", "Ring3", "Ring4"]:
    raise ValueError("Unexpected original slot layout")
if "Ring4" not in asset["NameMap"]:
    raise ValueError("Ring4 base name missing")

for suffix in range(5, 11):
    name = f"Ring4_{suffix}"
    if name in asset["NameMap"]:
        raise ValueError(f"Unexpected base name: {name}")
    extra = copy.deepcopy(slots[15])
    extra["Name"] = str(len(slots))
    next(p for p in extra["Value"] if p["Name"] == "NameID")["Value"] = name
    slots.append(extra)

if args.with_amulets or args.with_six_amulets:
    if slot_name(slots[6]) != "Amulet" or "Amulet" not in asset["NameMap"]:
        raise ValueError("Unexpected original amulet slot")
    for suffix in range(2, 7 if args.with_six_amulets else 6):
        name = f"Amulet_{suffix}"
        if name in asset["NameMap"]:
            raise ValueError(f"Unexpected base name: {name}")
        extra = copy.deepcopy(slots[6])
        extra["Name"] = str(len(slots))
        next(p for p in extra["Value"] if p["Name"] == "NameID")["Value"] = name
        slots.append(extra)

if args.with_six_amulets:
    filename = "Character_Master_Player_TenRings_SixAmulets.json"
elif args.with_amulets:
    filename = "Character_Master_Player_TenRings_FiveAmulets.json"
else:
    filename = "Character_Master_Player_TenRings.json"
target = root / filename
target.write_text(json.dumps(asset, ensure_ascii=False, indent=2), encoding="utf-8")
print(f"Wrote {target}")
