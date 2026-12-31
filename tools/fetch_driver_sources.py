#!/usr/bin/env python3
"""Download the pinned CC0 VRoid driver references and verify their licenses.

The source VRMs are development inputs only; they are not needed to run the game.
Usage: python3 tools/fetch_driver_sources.py --output /tmp/racer-driver-sources
"""

import argparse
import hashlib
import json
from pathlib import Path
import struct
import time
import urllib.request

SOURCE_COMMIT = "e16eb187100149a315ad92c3c9968f1d5baa6c7d"
SOURCE_REPOSITORY = "https://github.com/madjin/vrm-samples"
LICENSE_URL = "https://creativecommons.org/publicdomain/zero/1.0/"
SOURCES = (
    {
        "gender": "female",
        "filename": "HairSample_Female.vrm",
        "bytes": 17_518_216,
        "sha256": "adfd242317aaabc773f31f7fff7b013979fbb5baa47e97427a78913d9cb4e979",
    },
    {
        "gender": "male",
        "filename": "HairSample_Male.vrm",
        "bytes": 18_481_892,
        "sha256": "7aeca142dabbc26ba0f5b9c998c8f3cb6df341287d67788427ac837223785a3f",
    },
)


def validate_vrm(data, spec):
    if len(data) != spec["bytes"]:
        raise RuntimeError("Unexpected byte count for " + spec["filename"])
    digest = hashlib.sha256(data).hexdigest()
    if digest != spec["sha256"]:
        raise RuntimeError("SHA-256 mismatch for " + spec["filename"])
    if (
        data[:4] != b"glTF"
        or struct.unpack_from("<I", data, 4)[0] != 2
        or struct.unpack_from("<I", data, 8)[0] != len(data)
    ):
        raise RuntimeError("Not a glTF 2.0 binary file: " + spec["filename"])
    json_length = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20:20 + json_length])
    meta = document.get("extensions", {}).get("VRM", {}).get("meta", {})
    if meta.get("licenseName") != "CC0":
        raise RuntimeError("Source license is not CC0: " + spec["filename"])
    expected_title = "HairSample_" + spec["gender"].capitalize()
    if meta.get("title") != expected_title:
        raise RuntimeError("Unexpected VRM title in " + spec["filename"])


def download(url):
    request = urllib.request.Request(url, headers={"User-Agent": "BasicRacer-CC0-model-builder"})
    last_error = None
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                return response.read()
        except Exception as error:  # Network errors are retried with a fresh request.
            last_error = error
            if attempt < 2:
                time.sleep(attempt + 1)
    raise RuntimeError("Could not download " + url) from last_error


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)

    for spec in SOURCES:
        destination = args.output / spec["filename"]
        if destination.exists():
            data = destination.read_bytes()
            validate_vrm(data, spec)
            print("VERIFIED_EXISTING", destination)
            continue
        url = "https://raw.githubusercontent.com/madjin/vrm-samples/%s/vroid/beta/%s" % (
            SOURCE_COMMIT,
            spec["filename"],
        )
        data = download(url)
        validate_vrm(data, spec)
        destination.write_bytes(data)
        print("DOWNLOADED_CC0", destination, spec["sha256"])

    print("SOURCE_REPOSITORY", SOURCE_REPOSITORY, SOURCE_COMMIT)
    print("LICENSE", "CC0-1.0", LICENSE_URL)


if __name__ == "__main__":
    main()
