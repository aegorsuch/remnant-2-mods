import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class PackagingTests(unittest.TestCase):
    def test_build_check_rejects_mismatch_and_other_game(self):
        with tempfile.TemporaryDirectory() as directory:
            manifest = Path(directory) / "manifest.acf"
            command = [sys.executable, str(ROOT / "check_game_build.py"), str(manifest),
                       "--expected-build", "123"]
            manifest.write_text('"appid" "1282100"\n"buildid" "123"\n', encoding="utf-8")
            self.assertEqual(subprocess.run(command, capture_output=True).returncode, 0)
            manifest.write_text('"appid" "1282100"\n"buildid" "124"\n', encoding="utf-8")
            self.assertNotEqual(subprocess.run(command, capture_output=True).returncode, 0)
            manifest.write_text('"appid" "99"\n"buildid" "123"\n', encoding="utf-8")
            self.assertNotEqual(subprocess.run(command, capture_output=True).returncode, 0)
            manifest.write_text('"appid" "1282100"\n"buildid" "123"\n"buildid" "123"\n',
                                encoding="utf-8")
            self.assertNotEqual(subprocess.run(command, capture_output=True).returncode, 0)

    def test_packages_only_explicit_source_files_and_refuse_overwrite(self):
        with tempfile.TemporaryDirectory() as directory:
            command = [sys.executable, str(ROOT / "build_packages.py"), directory]
            subprocess.run(command, check=True, capture_output=True)
            archives = sorted(Path(directory).glob("*.zip"))
            self.assertEqual(len(archives), 2)
            for path in archives:
                with zipfile.ZipFile(path) as archive:
                    files = archive.namelist()
                    self.assertIn("README.md", files)
                    self.assertIn("LICENSE", files)
                    self.assertIn("check_game_build.py", files)
                    self.assertTrue(all(Path(name).suffix in {".md", ".py", ".lua"} or name == "LICENSE"
                                        for name in files))
                    self.assertIsNone(archive.testzip())
            self.assertNotEqual(subprocess.run(command, capture_output=True).returncode, 0)


if __name__ == "__main__":
    unittest.main()
