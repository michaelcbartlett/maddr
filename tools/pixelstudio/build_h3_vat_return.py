"""Build matching vat-growth endpoints and local MiniMax H3 API prompts."""
import json
from copy import deepcopy
from math import exp
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from queue_h3_animations import atomic_json, read_json

ROOT = Path(__file__).resolve().parents[2]
EXPORT = ROOT / "export/comfyui"
OUT = EXPORT / "vat-return"
ART = ROOT / "godot/art/lab"
CROP = (188, 108, 572, 396)
SIZE = (768, 576)
TEMPLATE = EXPORT / "scientist-modular/queue-api-template.json"
MODEL = "minimax_h3_fl2va_pruned_int8_convrot.safetensors"

GROWTH = """One continuous locked-camera shot in the same illustrated gothic lab. Only the contents of the center vat change. 0.0–0.4s: a small luminous brain floats alone in the upper third of the full blue vat. 0.4–2.5s: a pale translucent head forms around the brain in place, then the neck, shoulders, torso, arms and legs grow downward in a smooth continuous sequence. The wild white hair, sleeping face and charcoal shorts resolve into the exact clone in the last frame. 2.5–3.0s: hold that finished full-body clone asleep, feet suspended, with tiny bubbles rising. The liquid remains full throughout. The neighboring vats, machinery, camera, lighting and chunky pixel-art rendering stay fixed. Soft blue glow, clean magical regeneration, no blood. Silent."""

FALL = """One fixed camera in the same illustrated gothic lab. Start exactly on the supplied frame with the complete sleeping scientist submerged in the center vat. In the first 1.5 seconds, lower the bright cyan liquid surface visibly from his head to below his feet, exposing him from top to bottom. The center vat's two glass doors separate to the sides. He wakes with a small shoulder jerk, reaches forward, slips over the rim, and pitches forward under gravity. Animate the head, arms and knees separately as he tumbles down and to screen right, then catches himself on his hands and knees on the wet tiles. Hold the landing briefly. Keep his entire body inside the frame and the other vats, machinery, composition and pixel-art shading fixed. Silent."""


def stage(name):
    return Image.open(ART / f"gothic-lab-{name}-v1.png").convert("RGB").resize(
        (960, 540), Image.Resampling.LANCZOS
    )


def build_frames():
    full = stage("scientist")
    empty = stage("empty")
    first = full.copy()
    # Rebuild the whole chamber from the empty plate. A body-shaped patch
    # leaves pieces of the painted arms and a visible silhouette.
    bounds = (348, 201, 409, 300)
    glass = empty.crop(bounds)
    width, height = glass.size
    pixels = glass.load()
    for y in range(height):
        for x in range(width):
            edge = exp(-min(x, width - 1 - x) / 6)
            base = exp(-(height - 1 - y) / 13)
            lamp = exp(-((x - width / 2) / 21)**2 - y / 10)
            glow = min(1.0, 0.50 * edge + 0.83 * base + 0.62 * lamp)
            r, g, b = pixels[x, y]
            pixels[x, y] = (min(255, int(r * 0.53 + 10 + 56 * glow)),
                            min(255, int(g * 0.65 + 48 + 145 * glow)),
                            min(255, int(b * 0.72 + 64 + 155 * glow)))
    draw = ImageDraw.Draw(glass)
    bubbles = [(9, 16, 1), (47, 15, 2), (48, 60, 1), (9, 62, 2), (51, 76, 2),
               (17, 81, 1), (7, 43, 1), (51, 38, 1), (13, 27, 2), (40, 31, 1),
               (14, 52, 1), (48, 50, 2), (12, 89, 2), (45, 88, 3), (31, 83, 1)]
    for x, y, radius in bubbles:
        draw.ellipse((x-radius, y-radius, x+radius, y+radius), outline="#81d7eb")
        draw.point((x, y-radius), fill="#c7f6fd")
    mask = Image.new("L", glass.size)
    ImageDraw.Draw(mask).polygon([(0, 9), (8, 3), (17, 0), (47, 0), (57, 4),
                                  (60, 13), (60, 93), (55, 98), (10, 98),
                                  (4, 95), (4, 82), (0, 55)], fill=255)
    first.paste(glass, bounds[:2], mask.filter(ImageFilter.GaussianBlur(0.8)))
    brain = ImageDraw.Draw(first)
    brain.polygon([(369, 226), (369, 221), (373, 217), (378, 217), (381, 215),
                   (386, 216), (390, 219), (392, 224), (391, 229), (387, 232),
                   (384, 232), (383, 235), (380, 235), (379, 232), (374, 232),
                   (370, 230)], fill="#b38faf", outline="#274561")
    brain.line([(371, 222), (374, 219), (378, 219), (380, 221), (383, 218),
                (387, 218), (389, 221)], fill="#f3cadf", width=2)
    brain.line([(372, 226), (376, 224), (379, 225), (381, 228), (386, 226),
                (389, 227)], fill="#715d8d", width=2)
    brain.line([(375, 230), (379, 230), (383, 232), (387, 230)], fill="#8e76a6")
    for name, image in [("brain-in-vat.png", first), ("clone-in-vat.png", full)]:
        image.crop(CROP).resize(SIZE, Image.Resampling.NEAREST).save(OUT / name)


def graph(template, name, prompt, seconds, frames):
    api = deepcopy(template)
    # The modular template uses REF2VA and combat LoRAs. This shot uses the
    # first/last-frame model directly with the same sampler and decoder.
    for node in ("2678", "1512:2588", "1512:2720", "1512:2663"):
        del api[node]
    api["1512:2586"]["inputs"]["unet_name"] = MODEL
    api["1512:2701"]["inputs"]["clip"] = ["1512:2587", 0]
    api["1512:2692"]["inputs"]["model"] = ["1512:1536", 0]
    api["1512:2590"]["inputs"].update(model=["1512:2692", 0], steps=8)
    director = api["2730"]["inputs"]
    del director["ref2va_model"]
    mode = "FL2VA" if len(frames) == 2 else "I2VA"
    director.update(mode=mode, width=SIZE[0], height=SIZE[1], duration=seconds,
                    prompt=prompt, builder_state="")
    director["timeline_data"] = json.dumps({
        "version": 1, "items": [
            {"id": f"vat-frame-{slot}", "type": "image", "slot": slot, "order": slot,
             "enabled": True, "start": slot * seconds, "duration": 1,
             "value": f"mad-villain/vat-return/{filename}",
             "source_width": SIZE[0], "source_height": SIZE[1]}
            for slot, filename in enumerate(frames)
        ], "prompt_blocks": [],
    })
    api["2568"]["inputs"]["filename_prefix"] = f"video/mad-villain/vat-return/{name}"
    atomic_json(OUT / f"{name}-api.json", api)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    build_frames()
    template = read_json(TEMPLATE)
    graph(template, "brain-to-clone", GROWTH, 3.0, ["brain-in-vat.png", "clone-in-vat.png"])
    graph(template, "clone-exit", FALL, 4.0, ["clone-in-vat.png"])


if __name__ == "__main__":
    main()
