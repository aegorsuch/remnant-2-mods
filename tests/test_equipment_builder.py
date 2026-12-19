import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


BUILDER = Path(__file__).resolve().parents[1] / "mods" / "TenRingSlots" / "build_ten_ring_json.py"


def fixture():
    names = [f"Slot{i}" for i in range(23)]
    names[6] = "Amulet"
    names[12:16] = ["Ring1", "Ring2", "Ring3", "Ring4"]
    slots = [
        {"Name": str(i), "Value": [
            {"Name": "NameID", "Value": name},
            {"Name": "Type", "Value": "amulet" if i == 6 else "ring"},
        ]}
        for i, name in enumerate(names)
    ]
    return {"NameMap": names, "Exports": [
        {"ObjectName": "Inventory", "Data": [{"Name": "EquipmentSlots", "Value": slots}]}
    ]}


class EquipmentBuilderTests(unittest.TestCase):
    def run_builder(self, root, *args):
        env = os.environ.copy()
        env["REMNANT2_MODDING_TOOLS"] = str(root)
        return subprocess.run([sys.executable, str(BUILDER), *args], env=env,
                              capture_output=True, text=True)

    def test_ring_only_and_opt_in_amulets(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = fixture()
            (root / "Character_Master_Player.json").write_text(json.dumps(source), encoding="utf-8")
            for args, filename, count in [
                ((), "Character_Master_Player_TenRings.json", 29),
                (("--with-amulets",), "Character_Master_Player_TenRings_FiveAmulets.json", 33),
                (("--with-six-amulets",), "Character_Master_Player_TenRings_SixAmulets.json", 34),
            ]:
                result = self.run_builder(root, *args)
                self.assertEqual(result.returncode, 0, result.stderr)
                asset = json.loads((root / filename).read_text(encoding="utf-8"))
                slots = asset["Exports"][0]["Data"][0]["Value"]
                self.assertEqual(len(slots), count)
                self.assertEqual(slots[:23], source["Exports"][0]["Data"][0]["Value"])
                self.assertEqual([slot["Value"][0]["Value"] for slot in slots[23:29]],
                                 [f"Ring4_{i}" for i in range(5, 11)])
                if count > 29:
                    self.assertEqual([slot["Value"][0]["Value"] for slot in slots[29:]],
                                     [f"Amulet_{i}" for i in range(2, count - 28 + 1)])
                    self.assertTrue(all(slot["Value"][1]["Value"] == "amulet" for slot in slots[29:]))

    def test_rejects_conflicting_amulet_name(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            asset = fixture()
            asset["NameMap"].append("Amulet_2")
            (root / "Character_Master_Player.json").write_text(json.dumps(asset), encoding="utf-8")
            result = self.run_builder(root, "--with-amulets")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Unexpected base name", result.stderr)
            self.assertFalse((root / "Character_Master_Player_TenRings_FiveAmulets.json").exists())
            asset["NameMap"].remove("Amulet_2")
            asset["NameMap"].append("Amulet_6")
            (root / "Character_Master_Player.json").write_text(json.dumps(asset), encoding="utf-8")
            result = self.run_builder(root, "--with-six-amulets")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Unexpected base name: Amulet_6", result.stderr)
            self.assertFalse((root / "Character_Master_Player_TenRings_SixAmulets.json").exists())


if __name__ == "__main__":
    unittest.main()
