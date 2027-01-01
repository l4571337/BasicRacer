#!/usr/bin/env python3
"""Prepare the user-selected alternative-story bust from a human segmentation.

Run rembg's ``u2net_human_seg`` model first, then pass its RGBA output as
``--segmented``. Requires Pillow; the game itself needs no Python packages.
The source hash and retained-RGB checks prevent accidentally substituting the
other local JPEG or pairing it with segmentation from that other image.
"""

import argparse
import hashlib
from pathlib import Path

from PIL import Image, ImageChops

SOURCE_SHA256 = "e3a024209004280f6b81003430e3650c7298db46feb7f7052a3f38163c5654dc"
SOURCE_SIZE = (768, 512)
ALPHA_THRESHOLD = 4
HORIZONTAL_PADDING = 8
CROP_BOTTOM = 400
FADE_START = 370


def file_sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def validate_retained_pixels(source_rgb: Image.Image, segmented: Image.Image) -> None:
    """Require every nontransparent segmentation pixel to match the source RGB."""
    if source_rgb.size != segmented.size:
        raise RuntimeError("Source and segmentation dimensions differ")
    alpha = segmented.getchannel("A")
    retained = alpha.point(lambda value: 255 if value > 0 else 0)
    difference = ImageChops.difference(source_rgb, segmented.convert("RGB"))
    red, green, blue = difference.split()
    maximum = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    retained_difference = ImageChops.multiply(maximum, retained)
    if retained_difference.getbbox() is not None:
        raise RuntimeError("Segmentation RGB pixels do not match the hash-verified source")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path)
    parser.add_argument("--segmented", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()

    actual_hash = file_sha256(args.source)
    if actual_hash != SOURCE_SHA256:
        raise RuntimeError(
            "Alternative portrait source hash mismatch: expected "
            + SOURCE_SHA256
            + ", got "
            + actual_hash
        )
    with Image.open(args.source) as source:
        if source.size != SOURCE_SIZE:
            raise RuntimeError(f"Unexpected source dimensions: {source.size}")
        source_rgb = source.convert("RGB")

    with Image.open(args.segmented) as segmented_source:
        segmented = segmented_source.convert("RGBA")
    if segmented.size != SOURCE_SIZE:
        raise RuntimeError(f"Segmentation dimensions differ from source: {segmented.size}")
    validate_retained_pixels(source_rgb, segmented)

    alpha = segmented.getchannel("A")
    bounds = alpha.point(lambda value: 255 if value > ALPHA_THRESHOLD else 0).getbbox()
    if bounds is None:
        raise RuntimeError("Segmentation is empty")
    left = max(0, bounds[0] - HORIZONTAL_PADDING)
    right = min(segmented.width, bounds[2] + HORIZONTAL_PADDING)
    portrait = segmented.crop((left, 0, right, CROP_BOTTOM))

    # The last 30 rows form a deliberate bust fade. StoryMode places this edge
    # behind the dialogue panel, so no ghosted lower body is visible in game.
    alpha = portrait.getchannel("A")
    pixels = alpha.load()
    fade_rows = CROP_BOTTOM - FADE_START - 1
    for y in range(FADE_START, CROP_BOTTOM):
        factor = (CROP_BOTTOM - 1 - y) / fade_rows
        for x in range(portrait.width):
            pixels[x, y] = round(pixels[x, y] * factor)
    portrait.putalpha(alpha)

    corners = [portrait.getpixel(point)[3] for point in (
        (0, 0),
        (portrait.width - 1, 0),
        (0, portrait.height - 1),
        (portrait.width - 1, portrait.height - 1),
    )]
    if any(corners):
        raise RuntimeError(f"Portrait corners are not transparent: {corners}")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    portrait.save(args.output, format="PNG", optimize=True)
    print(
        "ALTERNATIVE_DRIVER_OK",
        f"size={portrait.width}x{portrait.height}",
        f"source_sha256={actual_hash}",
        f"output_sha256={file_sha256(args.output)}",
        f"output={args.output}",
    )


if __name__ == "__main__":
    main()
