import copy
import json
import os
from pathlib import Path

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

target = root / "Character_Master_Player_TenRings.json"
target.write_text(json.dumps(asset, ensure_ascii=False, indent=2), encoding="utf-8")
print(f"Wrote {target}")
