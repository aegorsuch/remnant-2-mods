"""Compare an installed Steam build with a separately verified build ID."""

import argparse
import re
import sys
from pathlib import Path


def manifest_value(text, key):
    matches = re.findall(r'^\s*"' + re.escape(key) + r'"\s+"([^"]+)"', text, re.MULTILINE)
    if len(matches) != 1:
        raise ValueError(f"Expected one {key} entry in Steam manifest")
    return matches[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path, help="Steam appmanifest_1282100.acf")
    parser.add_argument("--expected-build", required=True, help="independently verified Steam build ID")
    args = parser.parse_args()
    if not args.expected_build.isdecimal():
        parser.error("--expected-build must be a numeric Steam build ID")
    try:
        text = args.manifest.read_text(encoding="utf-8-sig")
        if manifest_value(text, "appid") != "1282100":
            raise ValueError("Manifest is not for Remnant II")
        build = manifest_value(text, "buildid")
        if not build.isdecimal():
            raise ValueError("Manifest build ID is not numeric")
        if build != args.expected_build:
            raise ValueError(f"Installed build {build} differs from expected build {args.expected_build}")
    except (OSError, UnicodeError, ValueError) as error:
        print(f"Build check failed: {error}", file=sys.stderr)
        return 1
    print(f"Installed Steam build matches {build}. This does not establish mod compatibility.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
