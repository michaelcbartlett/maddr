"""Make a lossless, 16-color preview of the game's loose color textures.

Requires Pillow and NumPy. Run from any directory with Python 3.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import re

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
DATA_MAP = re.compile(
    r"(?:^|[-_.])(?:n|normals?|rm|orm|roughness|metallic|metalness|"
    r"occlusion|ao|depth|height|specular|mask|masks|displacement)(?:$|[-_.])",
    re.IGNORECASE,
)
NON_GAME_DIRS = {".godot", "build", "test-results", "tests"}


def convert(source, destination, grid):
    with Image.open(source) as image:
        rgba = np.asarray(image.convert("RGBA"))
    height, width = rgba.shape[:2]
    # Choose one visible source color per block, including partial edge blocks.
    # Prefer the pixel nearest the center and keep the original alpha plane.
    coarse = np.zeros(((height + grid - 1) // grid, (width + grid - 1) // grid, 3), dtype=np.uint8)
    occupied = np.zeros(coarse.shape[:2], dtype=bool)
    center = (grid - 1) / 2
    offsets = sorted(
        ((y, x) for y in range(grid) for x in range(grid)),
        key=lambda point: sum((axis - center) ** 2 for axis in point),
    )
    for y, x in offsets:
        samples = rgba[y::grid, x::grid]
        rows, columns = samples.shape[:2]
        block = coarse[:rows, :columns]
        filled = occupied[:rows, :columns]
        take = (~filled) & (samples[:, :, 3] != 0)
        block[take] = samples[:, :, :3][take]
        filled[take] = True

    if occupied.any():
        visible = coarse[occupied]
        # An evenly spaced sample bounds palette training time for large atlases.
        step = max(1, (len(visible) + 262143) // 262144)
        training = Image.fromarray(visible[::step].reshape(1, -1, 3))
        palette = training.quantize(colors=16, method=Image.Quantize.MEDIANCUT)
        # Extend the active colors with copies so Pillow cannot introduce unused
        # entries from its 256-slot palette during the second quantization.
        colors = palette.getpalette()
        entries = [channel for index in sorted(index for _, index in palette.getcolors())
                   for channel in colors[index * 3:index * 3 + 3]]
        entries.extend(entries[:3] * (256 - len(entries) // 3))
        palette.putpalette(entries)
        reduced = Image.fromarray(coarse).quantize(palette=palette, dither=Image.Dither.NONE).convert("RGB")
        if reduced.getcolors(maxcolors=16) is None:
            raise ValueError("output exceeded the 16-color budget")
        pixels = np.asarray(reduced).repeat(grid, axis=0).repeat(grid, axis=1)[:height, :width]
    else:
        pixels = rgba[:, :, :3].copy()
        pixels.fill(0)
    result = Image.fromarray(pixels)
    result.putalpha(Image.fromarray(rgba[:, :, 3]))
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(".png.tmp")
    result.save(temporary, format="PNG", compress_level=3)
    temporary.replace(destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT / "godot")
    parser.add_argument("--output", type=Path, default=ROOT / ".local" / "pixel-art-16")
    parser.add_argument("--grid", type=int, default=2, choices=range(1, 9), metavar="1-8",
                        help="Side of one art pixel in source texels. Default is 2.")
    args = parser.parse_args()
    source = args.source.resolve()
    output = args.output.resolve()
    if not source.is_dir() or output.is_relative_to(source) or source.is_relative_to(output):
        parser.error("source and output must be separate directories")

    jobs = {}
    skipped = 0
    for directory, folders, filenames in os.walk(source):
        folders[:] = sorted(set(folders) - NON_GAME_DIRS)
        for filename in sorted(filenames):
            path = Path(directory) / filename
            if path.suffix.lower() not in {".png", ".jpg", ".jpeg", ".webp", ".bmp"}:
                continue
            if DATA_MAP.search(path.stem):
                skipped += 1
                continue
            destination = output / path.relative_to(source).with_suffix(".png")
            if destination in jobs:
                parser.error(f"output filename collision: {jobs[destination]} and {path}")
            jobs[destination] = path
    if not jobs:
        parser.error("no color textures found")

    def process(item):
        destination, path = item
        try:
            convert(path, destination, args.grid)
        except (OSError, ValueError) as exc:
            return f"{path.relative_to(source)}: {exc}"
        return None

    errors = []
    with ThreadPoolExecutor(max_workers=4) as pool:
        for count, error in enumerate(pool.map(process, jobs.items()), 1):
            if error:
                errors.append(error)
                print(error, flush=True)
            if count % 500 == 0:
                print(f"Processed {count}/{len(jobs)} textures", flush=True)
    print(f"Converted {len(jobs) - len(errors)} textures, skipped {skipped} data maps, "
          f"{len(errors)} errors. Output: {output}")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
