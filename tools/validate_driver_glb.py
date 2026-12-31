#!/usr/bin/env python3
"""Validate the self-contained detailed driver GLBs before installing them.

Usage: python3 tools/validate_driver_glb.py --directory assets/models
The directory must contain driver_female.glb and driver_male.glb. Add
--female-profile waitress when validating the explicit custom-licensed female.
"""

import argparse
import json
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from waitress_source import (
    WAITRESS_LICENSE_URL,
    WAITRESS_MODEL_ID,
    WAITRESS_PAGE_URL,
    WAITRESS_REFERENCE,
    WAITRESS_SHA256,
    WAITRESS_VERSION_ID,
)

SPECS = {
    "female": {"triangles": 67_726, "materials": 18, "images": 12},
    "male": {"triangles": 68_784, "materials": 17, "images": 11},
    "waitress_female": {"triangles": 76_963, "materials": 21, "images": 14},
}


def validate(path, gender, profile="hairsample"):
    if profile not in ("hairsample", "waitress"):
        raise RuntimeError("Unknown driver source profile: " + str(profile))
    if profile == "waitress" and gender != "female":
        raise RuntimeError("The waitress profile is only valid for the female driver")
    spec = SPECS["waitress_female" if profile == "waitress" else gender]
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
    metadata = extras[0]
    if metadata.get("avatar_type") != gender:
        raise RuntimeError("Avatar metadata is wrong: " + str(path))
    if profile == "waitress":
        expected_metadata = {
            "reference": WAITRESS_REFERENCE,
            "reference_url": WAITRESS_PAGE_URL,
            "source_profile": "waitress",
            "source_model_id": WAITRESS_MODEL_ID,
            "source_version": WAITRESS_VERSION_ID,
            "source_sha256": WAITRESS_SHA256,
            "license_url": WAITRESS_LICENSE_URL,
        }
        for key, value in expected_metadata.items():
            if metadata.get(key) != value:
                raise RuntimeError("Waitress source/license metadata is wrong: " + key)
    elif "CC0" not in metadata.get("reference", ""):
        raise RuntimeError("CC0 license metadata is wrong: " + str(path))

    print(
        "VALID_DRIVER_GLB", gender, profile, path,
        "triangles=", triangles,
        "materials=", len(materials),
        "embedded_images=", len(images),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", required=True, type=Path)
    parser.add_argument("--female-profile", choices=("hairsample", "waitress"), default="hairsample")
    args = parser.parse_args()
    validate(args.directory / "driver_female.glb", "female", args.female_profile)
    validate(args.directory / "driver_male.glb", "male")


if __name__ == "__main__":
    main()
