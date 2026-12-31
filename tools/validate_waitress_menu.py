#!/usr/bin/env python3
"""Validate the standing menu waitress, its scene, textures, and seated asset."""

import argparse
import hashlib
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

SEATED_SHA256 = "ce9efdff870f3e8d4d1a21f7d8221f534c5df6e1dc13c6c178c88eb62a8c243c"
IDENTITY = (
    (1.0, 0.0, 0.0, 0.0),
    (0.0, 1.0, 0.0, 0.0),
    (0.0, 0.0, 1.0, 0.0),
    (0.0, 0.0, 0.0, 1.0),
)


def matrix_multiply(a, b):
    return tuple(
        tuple(sum(a[row][index] * b[index][column] for index in range(4)) for column in range(4))
        for row in range(4)
    )


def node_matrix(node):
    if "matrix" in node:
        value = node["matrix"]
        if len(value) != 16:
            raise RuntimeError("Invalid node matrix")
        # glTF stores matrices column-major.
        return tuple(tuple(value[column * 4 + row] for column in range(4)) for row in range(4))
    translation = node.get("translation", [0.0, 0.0, 0.0])
    scale = node.get("scale", [1.0, 1.0, 1.0])
    x, y, z, w = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    rotation = (
        (1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - z * w), 2.0 * (x * z + y * w)),
        (2.0 * (x * y + z * w), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - x * w)),
        (2.0 * (x * z - y * w), 2.0 * (y * z + x * w), 1.0 - 2.0 * (x * x + y * y)),
    )
    return (
        (rotation[0][0] * scale[0], rotation[0][1] * scale[1], rotation[0][2] * scale[2], translation[0]),
        (rotation[1][0] * scale[0], rotation[1][1] * scale[1], rotation[1][2] * scale[2], translation[1]),
        (rotation[2][0] * scale[0], rotation[2][1] * scale[1], rotation[2][2] * scale[2], translation[2]),
        (0.0, 0.0, 0.0, 1.0),
    )


def transform_point(matrix, point):
    result = [sum(matrix[row][column] * point[column] for column in range(3)) + matrix[row][3] for row in range(3)]
    w = sum(matrix[3][column] * point[column] for column in range(3)) + matrix[3][3]
    if w not in (0.0, 1.0):
        result = [value / w for value in result]
    return result


def scene_mesh_references(document):
    """Return referenced meshes with their full ancestor transforms."""
    scenes = document.get("scenes", [])
    nodes = document.get("nodes", [])
    meshes = document.get("meshes", [])
    if len(scenes) != 1:
        raise RuntimeError("Menu must contain exactly one glTF scene")
    if document.get("skins"):
        raise RuntimeError("Static menu model unexpectedly contains skins")
    if document.get("animations"):
        raise RuntimeError("Static menu model unexpectedly contains animations")

    visited = set()
    references = []

    def visit(index, parent_matrix):
        if index in visited:
            raise RuntimeError("Menu scene graph contains a cycle or repeated node: " + str(index))
        if index < 0 or index >= len(nodes):
            raise RuntimeError("Menu scene references an invalid node")
        visited.add(index)
        node = nodes[index]
        world = matrix_multiply(parent_matrix, node_matrix(node))
        if "skin" in node:
            raise RuntimeError("Menu mesh node unexpectedly uses a skin: " + str(index))
        if "mesh" in node:
            references.append((index, node["mesh"], world))
        for child in node.get("children", []):
            visit(child, world)

    for root in scenes[0].get("nodes", []):
        visit(root, IDENTITY)
    if visited != set(range(len(nodes))):
        raise RuntimeError("Menu contains unreferenced nodes")
    referenced_meshes = [mesh_index for _, mesh_index, _ in references]
    if len(references) != len(meshes) or set(referenced_meshes) != set(range(len(meshes))):
        raise RuntimeError("Menu contains unreferenced meshes or ambiguous mesh instances")
    return references


def texture_image_index(document, info):
    if not info or "index" not in info:
        return None
    return document["textures"][info["index"]].get("source")


def embedded_png_size(data, bin_start, document, image_index):
    image = document["images"][image_index]
    if "bufferView" not in image or "uri" in image:
        raise RuntimeError("Menu texture is external or missing: " + str(image_index))
    view = document["bufferViews"][image["bufferView"]]
    offset = bin_start + view.get("byteOffset", 0)
    raw = data[offset:offset + view["byteLength"]]
    if raw[:8] != b"\x89PNG\r\n\x1a\n" or len(raw) < 24:
        raise RuntimeError("Expected an embedded PNG texture: " + str(image_index))
    return struct.unpack(">II", raw[16:24])


def validate_import_sidecar(path):
    sidecar = Path(str(path) + ".import")
    if not sidecar.exists():
        return
    text = sidecar.read_text()
    if "gltf/embedded_image_handling=3" not in text:
        raise RuntimeError("Menu import must preserve uncompressed embedded textures (mode 3)")
    if "meshes/generate_lods=false" not in text:
        raise RuntimeError("Menu import must not generate detail-reducing LODs")


def validate(path, seated_path=None):
    path = Path(path)
    data = path.read_bytes()
    if len(data) < 28 or data[:4] != b"glTF" or struct.unpack_from("<I", data, 4)[0] != 2:
        raise RuntimeError("Not a glTF 2.0 GLB: " + str(path))
    if struct.unpack_from("<I", data, 8)[0] != len(data):
        raise RuntimeError("GLB length header mismatch")
    json_length, json_type = struct.unpack_from("<II", data, 12)
    if json_type != 0x4E4F534A:
        raise RuntimeError("GLB JSON chunk is missing")
    document = json.loads(data[20:20 + json_length])
    bin_header = 20 + json_length
    bin_length, bin_type = struct.unpack_from("<II", data, bin_header)
    if bin_type != 0x004E4942 or bin_header + 8 + bin_length != len(data):
        raise RuntimeError("GLB BIN chunk is invalid")
    bin_start = bin_header + 8

    references = scene_mesh_references(document)
    triangles = 0
    primitives = 0
    minimum = [float("inf")] * 3
    maximum = [float("-inf")] * 3
    for node_index, mesh_index, world in references:
        mesh = document["meshes"][mesh_index]
        for primitive in mesh["primitives"]:
            primitives += 1
            triangles += document["accessors"][primitive["indices"]]["count"] // 3
            accessor = document["accessors"][primitive["attributes"]["POSITION"]]
            for x in (accessor["min"][0], accessor["max"][0]):
                for y in (accessor["min"][1], accessor["max"][1]):
                    for z in (accessor["min"][2], accessor["max"][2]):
                        point = transform_point(world, (x, y, z))
                        for axis in range(3):
                            minimum[axis] = min(minimum[axis], point[axis])
                            maximum[axis] = max(maximum[axis], point[axis])
    size = [maximum[axis] - minimum[axis] for axis in range(3)]
    if triangles < 200_000:
        raise RuntimeError("Menu body detail was reduced below 200,000 triangles: " + str(triangles))
    if size[1] < 1.35 or size[0] > 1.05 or size[1] < size[0] * 2.0:
        raise RuntimeError("Menu model is not in the expected standing pose: " + str(size))

    materials = document.get("materials", [])
    images = document.get("images", [])
    if len(materials) < 17 or len(images) < 18 or primitives < 17:
        raise RuntimeError("Menu material/texture detail is incomplete")
    for image in images:
        if "bufferView" not in image or "uri" in image:
            raise RuntimeError("External or missing image dependency")

    texture_sizes = {}
    for token in ("Body_00_SKIN", "Face_00_SKIN", "Tops_01_CLOTH", "Shoes_01_CLOTH"):
        matches = [material for material in materials if token in material.get("name", "")]
        if not matches:
            raise RuntimeError("Missing PBR material: " + token)
        for material in matches:
            if "KHR_materials_unlit" in material.get("extensions", {}):
                raise RuntimeError(token + " is still unlit")
            if material.get("alphaMode") != "MASK":
                raise RuntimeError(token + " must use alpha cutout, not transparent sorting")
            pbr = material.get("pbrMetallicRoughness", {})
            base_index = texture_image_index(document, pbr.get("baseColorTexture"))
            if base_index is None:
                raise RuntimeError(token + " has no base-color texture")
            base_size = embedded_png_size(data, bin_start, document, base_index)
            normal_index = texture_image_index(document, material.get("normalTexture"))
            normal_size = None
            if normal_index is not None:
                normal_size = embedded_png_size(data, bin_start, document, normal_index)
            texture_sizes[token] = (base_size, normal_size)
            if token in ("Body_00_SKIN", "Face_00_SKIN") and normal_size is None:
                raise RuntimeError(token + " lost its full-resolution normal map")

    body_base, body_normal = texture_sizes["Body_00_SKIN"]
    face_base, face_normal = texture_sizes["Face_00_SKIN"]
    tops_base, _ = texture_sizes["Tops_01_CLOTH"]
    if min(body_base) < 2048 or min(body_normal) < 2048:
        raise RuntimeError("Body color/normal textures must remain 2048x2048")
    if min(face_base) < 1024 or min(face_normal) < 1024:
        raise RuntimeError("Face color/normal textures must remain at least 1024x1024")
    if min(tops_base) < 2048:
        raise RuntimeError("Outfit base texture must remain 2048x2048")

    for material in materials:
        name = material.get("name", "")
        if ("_EYE" in name or "_HAIR_" in name) and "KHR_materials_unlit" not in material.get("extensions", {}):
            raise RuntimeError("Original anime eye/hair shading changed: " + name)

    extras = [
        node.get("extras", {}) for node in document.get("nodes", [])
        if node.get("extras", {}).get("adult_age") == 21
    ]
    if len(extras) != 1:
        raise RuntimeError("Adult metadata is missing or ambiguous")
    metadata = extras[0]
    expected = {
        "avatar_type": "female",
        "pose": "standing_menu",
        "reference": WAITRESS_REFERENCE,
        "reference_url": WAITRESS_PAGE_URL,
        "source_profile": "waitress",
        "source_model_id": WAITRESS_MODEL_ID,
        "source_version": WAITRESS_VERSION_ID,
        "source_sha256": WAITRESS_SHA256,
        "license_url": WAITRESS_LICENSE_URL,
    }
    for key, value in expected.items():
        if metadata.get(key) != value:
            raise RuntimeError("Menu source/license metadata is wrong: " + key)

    validate_import_sidecar(path)
    seated_digest = None
    if seated_path is not None:
        seated_digest = hashlib.sha256(Path(seated_path).read_bytes()).hexdigest()
        if seated_digest != SEATED_SHA256:
            raise RuntimeError(
                "Seated racing asset changed; expected SHA-256 " + SEATED_SHA256 + ", got " + seated_digest
            )

    print(
        "VALID_WAITRESS_MENU", path,
        "triangles=", triangles,
        "materials=", len(materials),
        "embedded_images=", len(images),
        "scene_meshes=", len(references),
        "bounds=", tuple(round(value, 4) for value in size),
        "body_textures=", body_base, body_normal,
        "face_textures=", face_base, face_normal,
        "seated_sha256=", seated_digest,
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", required=True, type=Path)
    parser.add_argument(
        "--seated-model",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "assets" / "models" / "driver_female.glb",
    )
    args = parser.parse_args()
    validate(args.model, args.seated_model)


if __name__ == "__main__":
    main()
