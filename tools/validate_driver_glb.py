#!/usr/bin/env python3
"""Validate the self-contained detailed driver GLBs before installing them.

Usage: python3 tools/validate_driver_glb.py --directory assets/models
The directory must contain driver_female.glb and driver_male.glb.
"""

import argparse
import json
from pathlib import Path
import struct

SPECS = {
    "female": {"triangles": 67_726, "materials": 18, "images": 12},
    "male": {"triangles": 68_784, "materials": 17, "images": 11},
}


def validate(path, gender):
    spec = SPECS[gender]
    data = path.read_bytes()
    if len(data) < 28 or data[:4] != b"glTF":
        raise RuntimeError("Not a GLB file: " + str(path))
    if struct.unpack_from("<I", data, 4)[0] != 2:
        raise RuntimeError("Not a glTF 2.0 file: " + str(path))
    if struct.unpack_from("<I", data, 8)[0] != len(data):
        raise RuntimeError("GLB length header mismatch: " + str(path))

    json_length, json_type = struct.unpack_from("<II", data, 12)
    if json_type != 0x4E4F534A:
        raise RuntimeError("GLB JSON chunk is missing: " + str(path))
    document = json.loads(data[20:20 + json_length])
    bin_header = 20 + json_length
    bin_length, bin_type = struct.unpack_from("<II", data, bin_header)
    if bin_type != 0x004E4942 or bin_header + 8 + bin_length != len(data):
        raise RuntimeError("GLB BIN chunk is invalid: " + str(path))

    images = document.get("images", [])
    materials = document.get("materials", [])
    if len(images) != spec["images"] or len(materials) != spec["materials"]:
        raise RuntimeError("Unexpected material/image count: " + str(path))
    for image in images:
        if "bufferView" not in image or "uri" in image:
            raise RuntimeError("External or missing image dependency: " + str(path))
        view = document["bufferViews"][image["bufferView"]]
        if view.get("byteOffset", 0) + view["byteLength"] > bin_length:
            raise RuntimeError("Image bufferView exceeds the BIN chunk: " + str(path))

    triangles = 0
    primitives = 0
    for mesh in document.get("meshes", []):
        for primitive in mesh["primitives"]:
            primitives += 1
            accessor = document["accessors"][primitive["indices"]]
            if accessor["count"] % 3:
                raise RuntimeError("Non-triangle index count: " + str(path))
            triangles += accessor["count"] // 3
    if primitives != spec["materials"] or triangles != spec["triangles"]:
        raise RuntimeError("Unexpected geometry counts: " + str(path))

    extras = [
        node.get("extras", {}) for node in document.get("nodes", [])
        if node.get("extras", {}).get("adult_age") == 21
    ]
    if len(extras) != 1:
        raise RuntimeError("Adult metadata is missing or ambiguous: " + str(path))
    if extras[0].get("avatar_type") != gender or "CC0" not in extras[0].get("reference", ""):
        raise RuntimeError("Avatar/license metadata is wrong: " + str(path))

    print(
        "VALID_DRIVER_GLB", gender, path,
        "triangles=", triangles,
        "materials=", len(materials),
        "embedded_images=", len(images),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", required=True, type=Path)
    args = parser.parse_args()
    for gender in ("female", "male"):
        validate(args.directory / ("driver_" + gender + ".glb"), gender)


if __name__ == "__main__":
    main()
