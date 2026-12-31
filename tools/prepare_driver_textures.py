"""Extract and optimize embedded textures from an approved VRoid VRM.

The default HairSample profile retains its original recoloring behavior. The
explicit waitress profile is hash-checked and preserves all source colors.
Requires Pillow (Debian/Ubuntu package: python3-pil). The resulting mapping.json
is consumed by build_detailed_driver.py; the game itself needs no Python packages.
"""

import argparse
import io
import json
import struct
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from waitress_source import validate_waitress_source

parser = argparse.ArgumentParser()
parser.add_argument("--vrm", required=True)
parser.add_argument("--output", required=True)
parser.add_argument("--gender", choices=("female", "male"), required=True)
parser.add_argument("--source-profile", choices=("hairsample", "waitress"), default="hairsample")
args = parser.parse_args()

source = Path(args.vrm)
output = Path(args.output)
output.mkdir(parents=True, exist_ok=True)
data = source.read_bytes()
if data[:4] != b"glTF":
    raise RuntimeError("Driver source must be a binary glTF/VRM file: " + str(source))
json_length = struct.unpack_from("<I", data, 12)[0]
doc = json.loads(data[20:20 + json_length])
meta = doc.get("extensions", {}).get("VRM", {}).get("meta", {})
waitress = args.source_profile == "waitress"
if waitress:
    if args.gender != "female":
        raise RuntimeError("The waitress source profile is only valid for the female driver")
    validate_waitress_source(source)
else:
    if meta.get("licenseName") != "CC0":
        raise RuntimeError("Refusing unclear driver license in " + str(source))
    print("VALIDATED_CC0_SOURCE", meta.get("title", str(source)))
bin_header = 20 + json_length
bin_length, bin_type = struct.unpack_from("<II", data, bin_header)
if bin_type != 0x004E4942:
    raise RuntimeError("VRM binary chunk is missing: " + str(source))
bin_start = bin_header + 8


def percentile(histogram, fraction):
    total = sum(histogram)
    if total == 0:
        return 0
    threshold = total * fraction
    cumulative = 0
    for index, count in enumerate(histogram):
        cumulative += count
        if cumulative >= threshold:
            return index
    return 255


def channel_lut(dark, middle, light):
    values = []
    for index in range(256):
        value = index / 255.0
        if value < 0.5:
            factor = value * 2.0
            color = dark + (middle - dark) * factor
        else:
            factor = (value - 0.5) * 2.0
            color = middle + (light - middle) * factor
        values.append(max(0, min(255, round(color * 255.0))))
    return values


def recolor_hair(image, gender):
    rgba = image.convert("RGBA")
    alpha = rgba.getchannel("A")
    gray = rgba.convert("L")
    mask = alpha.point(lambda value: 255 if value > 12 else 0)
    histogram = gray.histogram(mask)
    low = percentile(histogram, 0.03)
    high = max(percentile(histogram, 0.97), low + 1)
    gray = gray.point(lambda value: max(0, min(255, round((value - low) * 255.0 / (high - low)))))
    if gender == "female":
        dark = (0.10, 0.045, 0.15)
        middle = (0.4157, 0.2392, 0.5608)
        light = (0.66, 0.47, 0.82)
    else:
        dark = (0.035, 0.045, 0.075)
        middle = (0.1255, 0.1686, 0.2706)
        light = (0.29, 0.38, 0.53)
    channels = []
    for channel in range(3):
        lut = channel_lut(dark[channel], middle[channel], light[channel])
        channels.append(gray.point(lut))
    result = Image.merge("RGB", channels).convert("RGBA")
    result.putalpha(alpha)
    return result


def recolor_female_iris(image):
    hsv = image.convert("HSV")
    hue, saturation, value = hsv.split()
    # Preserve the painted shading and saturation, but unify the iris hue.
    hue = hue.point(lambda item: 193)
    return Image.merge("HSV", (hue, saturation, value)).convert("RGBA")


def material_texture_roles(document):
    """Map generic image names to their material and texture-slot roles."""
    roles = {}
    for material in document.get("materials", []):
        material_name = material.get("name", "")
        pbr = material.get("pbrMetallicRoughness", {})
        slots = (
            ("base", pbr.get("baseColorTexture")),
            ("normal", material.get("normalTexture")),
            ("emissive", material.get("emissiveTexture")),
            ("occlusion", material.get("occlusionTexture")),
            ("metallicRoughness", pbr.get("metallicRoughnessTexture")),
        )
        for role, info in slots:
            if not info or "index" not in info:
                continue
            texture = document["textures"][info["index"]]
            if "source" not in texture:
                continue
            roles.setdefault(texture["source"], set()).add((material_name, role))
    return roles


material_roles = material_texture_roles(doc) if waitress else {}
mapping = {}
if waitress:
    print("PRESERVED_SOURCE_COLORS hair irises face and body")
for index, image_info in enumerate(doc.get("images", [])):
    name = image_info.get("name", "image_%02d" % index)
    if "bufferView" not in image_info or name == "Thumbnail":
        continue
    view = doc["bufferViews"][image_info["bufferView"]]
    offset = bin_start + view.get("byteOffset", 0)
    raw = data[offset:offset + view["byteLength"]]
    image = Image.open(io.BytesIO(raw)).convert("RGBA")
    original_size = len(raw)

    if not waitress:
        is_hair = "Hair_00" in name and not any(token in name for token in ("_nml", "_spe", "Matcap"))
        if is_hair:
            image = recolor_hair(image, args.gender)
        if args.gender == "female" and ("EyeIris" in name or "EyeExtra" in name):
            image = recolor_female_iris(image)

    maximum = max(image.size)
    if waitress:
        roles = material_roles.get(index, set())
        role_materials = " ".join(material for material, role in roles)
        role_names = {role for material, role in roles}
        garment_map = any(token in role_materials for token in ("Body", "Tops", "Bottoms", "Shoes"))
        if maximum > 1024 and garment_map:
            image.thumbnail((1024, 1024), Image.Resampling.LANCZOS)
        # Keep the hair normal at its original 512x1024 resolution. Only the
        # larger body/face normals need reduction for this static game driver.
        detail_normal = "normal" in role_names and any(token in role_materials for token in ("Body", "Face"))
        if maximum > 512 and detail_normal:
            image.thumbnail((512, 512), Image.Resampling.LANCZOS)
    else:
        if maximum > 1024 and any(token in name for token in ("Body", "Tops", "Bottoms", "Shoes")):
            image = image.resize((1024, 1024), Image.Resampling.LANCZOS)
        if maximum > 512 and ("_nml" in name or "Normal" in name):
            image = image.resize((512, 512), Image.Resampling.LANCZOS)

    path = output / (name + ".png")
    image.save(path, optimize=True)
    mapping[name] = str(path.resolve())
    print(name, image.size, original_size, "->", path.stat().st_size)

(output / "mapping.json").write_text(json.dumps(mapping, indent=2), encoding="utf-8")
print("TEXTURE_MAPPING", output / "mapping.json")
