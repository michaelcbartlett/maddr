"""Run isolated real-Godot difficulty trials and verify repeatability first.

Example: python godot/tools/balance_study.py --godot C:/Tools/Godot_console.exe
No production tuning or player profile is changed. Each job has private APPDATA.
Generated enemy-sheet caches are removed when each Godot process exits.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
SEEDS = [411, 682, 937, 1201, 1543, 1879, 2213, 2591]
CELLS = {
    "responsive_defense": ("reference", "defense", 0.13, 0.0),
    "responsive_offense": ("reference", "offense", 0.13, 0.0),
    "responsive_economy": ("reference", "economy", 0.13, 0.0),
    "delayed_defense": ("reference", "defense", 0.30, 0.25),
    "delayed_aim_defense": ("slower", "defense", 0.30, 0.25),
}


def clear_profile_sheet_cache(appdata: Path) -> None:
    """Discard only rebuildable atlases from this study's private profile."""
    workspace = ROOT.resolve()
    study_root = (workspace / ".local/study-appdata").resolve()
    profile = appdata.resolve()
    cache = appdata / "Godot/app_userdata/The Diabolical Doctor/enemy_sheets"
    target = cache.resolve()
    if (not study_root.is_relative_to(workspace) or
            profile == study_root or not profile.is_relative_to(study_root) or
            not target.is_relative_to(profile) or not target.is_relative_to(study_root)):
        raise ValueError(f"Refusing cache cleanup outside a private study profile: {cache}")
    if cache.is_symlink() or (hasattr(cache, "is_junction") and cache.is_junction()):
        raise ValueError(f"Refusing linked sheet cache: {cache}")
    if cache.exists():
        shutil.rmtree(target)


def source_manifest() -> dict[str, str]:
    extensions = {".gd", ".json", ".tscn", ".tres", ".gdshader"}
    paths = [ROOT / "godot/project.godot"]
    for directory in ("data", "game", "enemies", "character", "levels", "fx", "ui"):
        paths.extend(p for p in (ROOT / "godot" / directory).rglob("*") if p.is_file() and p.suffix in extensions)
    return {str(p.relative_to(ROOT)).replace("\\", "/"): hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(paths)}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT_PATH"))
    parser.add_argument("--workers", type=int, default=3)
    parser.add_argument("--out", type=Path, default=ROOT / ".local/difficulty-study/isolated")
    parser.add_argument("--seed-count", type=int, default=8)
    parser.add_argument("--cells", default=",".join(CELLS))
    parser.add_argument("--validation-only", action="store_true")
    args = parser.parse_args()
    if not args.godot or not Path(args.godot).is_file():
        parser.error("Provide --godot or GODOT_PATH pointing to a Godot 4.7 console executable")
    cells = args.cells.split(",")
    if any(cell not in CELLS for cell in cells):
        parser.error("Unknown cell; choose " + ", ".join(CELLS))
    if not 1 <= args.seed_count <= len(SEEDS) or args.workers < 1:
        parser.error("seed-count must be 1..8 and workers must be positive")
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    before = source_manifest()
    start = time.monotonic()
    manifest: dict = {"source_before": before, "cells": CELLS, "seeds": SEEDS[:args.seed_count], "jobs": [], "repeatability": []}

    def run_job(tag: str, cell: str, seed: int, waves: int) -> dict:
        skill, profile, navigation, defense = CELLS[cell]
        env = os.environ.copy()
        appdata = ROOT / ".local/study-appdata" / tag
        appdata.mkdir(parents=True, exist_ok=True)
        env["APPDATA"] = str(appdata)
        command = [str(args.godot), "--path", str(ROOT / "godot"), "--audio-driver", "Dummy", "--headless", "--script",
                   "res://game/tests/first_run_playtest.gd", "--", "--full-game", "--seeds", str(seed), "--skills", skill,
                   "--profiles", profile, "--navigation-seconds", str(navigation), "--defense-seconds", str(defense),
                   "--waves", str(waves), "--tag", tag, "--output-dir", str(out)]
        log_path = out / f"{tag}.log"
        then = time.monotonic()
        try:
            with log_path.open("w", encoding="utf-8") as log:
                completed = subprocess.run(command, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT,
                                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0), timeout=1200)
        finally:
            # subprocess.run waits for exit (and kills/waits on timeout) before cleanup.
            clear_profile_sheet_cache(appdata)
        log_text = log_path.read_text(encoding="utf-8", errors="replace")
        path = out / f"{tag}.json"
        record = {"tag": tag, "cell": cell, "seed": seed, "waves": waves, "exit_code": completed.returncode,
                  "host_seconds": round(time.monotonic()-then, 2), "path": str(path), "log": str(log_path)}
        if completed.returncode or "SCRIPT ERROR" in log_text or "\nERROR:" in log_text or not path.exists():
            raise RuntimeError(f"Trial failed: {tag}; see {log_path}")
        report = json.loads(path.read_text(encoding="utf-8-sig"))
        if report["violations"] or len(report["runs"]) != 1:
            raise RuntimeError(f"Trial invariant failure: {tag}")
        record["result"] = report["runs"][0]
        return record

    def batch(jobs: list[tuple]) -> list[dict]:
        records = []
        with ThreadPoolExecutor(max_workers=args.workers) as executor:
            pending = {executor.submit(run_job, *job): job for job in jobs}
            for future in as_completed(pending):
                record = future.result()
                records.append(record)
                result = record["result"]
                print(json.dumps({"finished": record["tag"], "waves_cleared": result["waves_cleared"],
                                  "outcome": result["outcome"], "elapsed_seconds": round(time.monotonic()-start)}), flush=True)
        return records

    validation = []
    for seed in SEEDS[:3]:
        for replica in ("a", "b"):
            validation.append((f"repeat-{seed}-{replica}", "responsive_defense", seed, 5))
    records = batch(validation)
    for seed in SEEDS[:3]:
        pair = [json.loads((out/f"repeat-{seed}-{r}.json").read_text(encoding="utf-8-sig")) for r in ("a", "b")]
        identical = pair[0]["runs"] == pair[1]["runs"] and pair[0]["waves"] == pair[1]["waves"]
        manifest["repeatability"].append({"seed": seed, "identical": identical})
    manifest["validation_jobs"] = records
    (out/"manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    if not all(item["identical"] for item in manifest["repeatability"]):
        raise RuntimeError("Independent repeatability check failed; study not pooled; see manifest.json")
    print("REPEATABILITY PASS: all three independent seed pairs match exactly", flush=True)
    if not args.validation_only:
        jobs = [(f"{cell}-{seed}", cell, seed, 20) for cell in cells for seed in SEEDS[:args.seed_count]]
        manifest["jobs"] = batch(jobs)
    after = source_manifest()
    manifest["source_unchanged"] = before == after
    manifest["changed_sources"] = sorted(path for path in set(before)|set(after) if before.get(path) != after.get(path))
    manifest["elapsed_seconds"] = round(time.monotonic()-start, 2)
    (out/"manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    if before != after:
        raise RuntimeError("Runtime source changed during the study; see manifest.json before interpreting results")
    print(f"STUDY COMPLETE: {len(manifest['jobs'])} isolated trials; stable source", flush=True)


if __name__ == "__main__":
    main()
