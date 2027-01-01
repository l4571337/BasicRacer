#!/usr/bin/env python3
"""Unit tests for alternative-portrait source/segmentation binding."""

import importlib.util
from pathlib import Path
import unittest

from PIL import Image

MODULE_PATH = Path(__file__).resolve().parents[1] / "tools" / "prepare_alternative_driver.py"
SPEC = importlib.util.spec_from_file_location("prepare_alternative_driver", MODULE_PATH)
assert SPEC is not None and SPEC.loader is not None
prepare_alternative_driver = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(prepare_alternative_driver)


class RetainedPixelValidationTest(unittest.TestCase):
    def test_matching_retained_rgb_is_accepted(self) -> None:
        source = Image.new("RGB", (2, 2), (10, 20, 30))
        segmented = source.convert("RGBA")
        segmented.putalpha(255)
        prepare_alternative_driver.validate_retained_pixels(source, segmented)

    def test_mismatched_retained_rgb_is_rejected(self) -> None:
        source = Image.new("RGB", (2, 2), (10, 20, 30))
        segmented = source.convert("RGBA")
        segmented.putalpha(255)
        segmented.putpixel((1, 1), (200, 100, 50, 255))
        with self.assertRaisesRegex(RuntimeError, "do not match the hash-verified source"):
            prepare_alternative_driver.validate_retained_pixels(source, segmented)

    def test_fully_transparent_rgb_difference_is_ignored(self) -> None:
        source = Image.new("RGB", (2, 2), (10, 20, 30))
        segmented = Image.new("RGBA", (2, 2), (200, 100, 50, 0))
        segmented.putpixel((0, 0), (10, 20, 30, 255))
        prepare_alternative_driver.validate_retained_pixels(source, segmented)

    def test_dimension_mismatch_is_rejected(self) -> None:
        source = Image.new("RGB", (2, 2), (10, 20, 30))
        segmented = Image.new("RGBA", (1, 1), (10, 20, 30, 255))
        with self.assertRaisesRegex(RuntimeError, "dimensions differ"):
            prepare_alternative_driver.validate_retained_pixels(source, segmented)


if __name__ == "__main__":
    unittest.main()
