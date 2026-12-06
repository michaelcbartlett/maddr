"""Run one MoGe-2 job per isolated scenery texture and install aligned normals."""

import argparse
import hashlib
import io
from pathlib import Path
import sys
import time
import urllib.parse

from PIL import Image

from redraw_gothic_lab import ART as PARTS, ROOT

sys.path.insert(0, str(ROOT / "tools/pixelstudio"))
import queue_h3_animations as queue
from comfy_persistent_client import PersistentClient
from moge_workflow import MODEL, graph

STATE = ROOT / ".local/gothic-lab-moge"
PROVENANCE = PARTS / "moge-provenance.json"


def prepare(source):
    sprite = Image.open(source).convert("RGBA")
    scale = 672 / max(sprite.size)
    size = tuple(max(1, round(dimension * scale)) for dimension in sprite.size)
    canvas_size = tuple(max(192, ((dimension + 127) // 64) * 64) for dimension in size)
    x, y = ((canvas - art) // 2 for canvas, art in zip(canvas_size, size))
    frame = Image.new("RGB", canvas_size, (35, 38, 50))
    sized = sprite.resize(size, Image.Resampling.NEAREST)
    frame.paste(sized, (x, y), sized)
    key = hashlib.sha256(frame.tobytes() + str(canvas_size).encode()).hexdigest()[:24]
    input_file = STATE / (key + ".png")
    if not input_file.exists():
        frame.save(input_file)
    server_path = "MadVillain_Normals/" + input_file.name
    api = graph(key, server_path)
    job = {"id": "lab-" + source.stem, "key": queue.digest(api), "api": api, "workflow": {},
           "assets": {"frame": {"source": str(input_file), "server_path": server_path}}}
    row = {"source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(), "key": key,
           "crop": [x, y, x + size[0], y + size[1]], "input_size": list(canvas_size),
           "size": list(sprite.size)}
    return job, row


def install(client, record, source, row):
    prompt_id = record["prompt_id"]
    response = client.get("/history/" + prompt_id).get(prompt_id)
    if response is None:
        return None
    if response["status"]["status_str"] != "success":
        raise RuntimeError(f"MoGe-2 failed for {source.name}: {response['status']}")
    result = response["outputs"]["5"]["images"][0]
    query = urllib.parse.urlencode({key: result[key] for key in ("filename", "subfolder", "type")})
    normal = Image.open(io.BytesIO(client.request("/view?" + query)))
    if list(normal.size) != row["input_size"]:
        raise ValueError(f"MoGe-2 changed the canvas size for {source.name}")
    if hashlib.sha256(source.read_bytes()).hexdigest() != row["source_sha256"]:
        raise ValueError(f"{source.name} changed after queuing")
    sprite = Image.open(source).convert("RGBA")
    aligned = normal.convert("RGB").crop(row["crop"]).resize(sprite.size, Image.Resampling.BILINEAR).convert("RGBA")
    alpha = sprite.getchannel("A")
    # The empty border is neutral, with the exact same silhouette as the sprite.
    neutral = Image.new("RGBA", sprite.size, (128, 128, 255, 255))
    aligned = Image.composite(aligned, neutral, alpha)
    aligned.putalpha(alpha)
    aligned.save(source.with_name(source.stem + "_n.png"), optimize=True)
    return {**row, "prompt_id": prompt_id}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--url", default="http://127.0.0.1:8188")
    args = parser.parse_args()
    client = PersistentClient(args.url)
    with queue.submission_lock(STATE):
        files = [source for source in sorted(PARTS.glob("*.png")) if not source.stem.endswith("_n")]
        completed = queue.read_json(PROVENANCE)["assets"] if PROVENANCE.exists() else {}
        pending = {}
        jobs = []
        for source in files:
            job, row = prepare(source)
            normal = source.with_name(source.stem + "_n.png")
            if completed.get(source.stem, {}).get("source_sha256") == row["source_sha256"] and normal.is_file():
                continue
            pending[source] = (job, row)
            jobs.append(job)
        if not pending:
            print(f"All {len(files)} lab maps are already installed.")
            return
        queue.check_server(client, [{"api": {key: node for key, node in jobs[0]["api"].items() if key != "1"}}])
        queue.submit_jobs(client, jobs, STATE)
        ledger = queue.read_json(STATE / "queue-log.json")["jobs"]
        deadline = time.monotonic() + 1800
        while pending:
            for source, (job, row) in list(pending.items()):
                record = ledger[queue.digest({"server": client.url, "job": job["key"]})]
                installed = install(client, record, source, row)
                if installed is not None:
                    completed[source.stem] = installed
                    del pending[source]
                    queue.atomic_json(PROVENANCE, {"model": MODEL, "assets": completed})
                    print(f"Installed {source.stem} ({len(files) - len(pending)}/{len(files)})", flush=True)
            if pending:
                if time.monotonic() >= deadline:
                    raise TimeoutError(f"{len(pending)} scenery maps are still queued. Rerun to collect.")
                time.sleep(3)


if __name__ == "__main__":
    main()
