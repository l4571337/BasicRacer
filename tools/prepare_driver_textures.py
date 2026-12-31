"""Extract, optimize, and recolor embedded textures from a CC0 VRoid VRM.

Requires Pillow (Debian/Ubuntu package: python3-pil). The resulting mapping.json
is consumed by build_detailed_driver.py; the game itself needs no Python packages.
"""

import argparse
import io
import json
import struct
from pathlib import Path

from PIL import Image

parser = argparse.ArgumentParser()
parser.add_argument("--vrm", required=True)
parser.add_argument("--output", required=True)
parser.add_argument("--gender", choices=("female", "male"), required=True)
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


mapping = {}
for index, image_info in enumerate(doc.get("images", [])):
    name = image_info.get("name", "image_%02d" % index)
    if "bufferView" not in image_info or name == "Thumbnail":
        continue
    view = doc["bufferViews"][image_info["bufferView"]]
    offset = bin_start + view.get("byteOffset", 0)
    raw = data[offset:offset + view["byteLength"]]
    image = Image.open(io.BytesIO(raw)).convert("RGBA")
    original_size = len(raw)

    is_hair = "Hair_00" in name and not any(token in name for token in ("_nml", "_spe", "Matcap"))
    if is_hair:
        image = recolor_hair(image, args.gender)
    if args.gender == "female" and ("EyeIris" in name or "EyeExtra" in name):
        image = recolor_female_iris(image)

    maximum = max(image.size)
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
