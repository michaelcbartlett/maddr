"""Edit genuine archived builds and current gameplay into a text-free progression Short."""
from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path

from finish_youtube import MUSIC, ROOT, ffmpeg_exe

WORK = ROOT / ".local/youtube-progression"
OUTPUT = ROOT / "godot/build/trailer/The-Diabolical-Doctor-Progression-30s-Vertical-No-Text.mp4"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--initial", type=Path, default=WORK / "initial.avi")
    parser.add_argument("--intermediate", type=Path, default=WORK / "intermediate.avi")
    parser.add_argument("--current", type=Path, default=ROOT / ".local/youtube-shorts-hook/gameplay.avi")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    ffmpeg = ffmpeg_exe()
    for source in [args.initial, args.intermediate, args.current]:
        probe = subprocess.run([ffmpeg, "-hide_banner", "-i", str(source)], capture_output=True, text=True)
        if "1080x1920" not in probe.stderr or "Audio:" not in probe.stderr:
            raise ValueError(f"Expected native portrait gameplay with sound effects: {source}")
    clean = "fps=30,settb=AVTB,setsar=1,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p"
    graph = ";\n".join([
        f"[0:v]{clean},trim=duration=8.5,setpts=PTS-STARTPTS[early]",
        f"[1:v]{clean},trim=duration=8.5,setpts=PTS-STARTPTS[middle]",
        f"[2:v]{clean},split=2[newa][newb]",
        "[newa]trim=duration=8,setpts=PTS-STARTPTS[newfirst]",
        "[newb]trim=start=24:end=30,setpts=PTS-STARTPTS[newlast]",
        "[newfirst][newlast]concat=n=2:v=1:a=0[modern]",
        "[early][middle]xfade=transition=fade:duration=0.5:offset=8[eras]",
        "[eras][modern]xfade=transition=fade:duration=0.5:offset=16,"
        "fade=t=out:st=29.55:d=0.45,format=yuv420p[vout]",
        "[0:a]atrim=duration=8.5,asetpts=PTS-STARTPTS,aresample=48000[earlya]",
        "[1:a]atrim=duration=8.5,asetpts=PTS-STARTPTS,aresample=48000[mida]",
        "[2:a]asplit=2[newaa][newba]",
        "[newaa]atrim=duration=8,asetpts=PTS-STARTPTS,aresample=48000[newfirsta]",
        "[newba]atrim=start=24:end=30,asetpts=PTS-STARTPTS,aresample=48000[newlasta]",
        "[newfirsta][newlasta]concat=n=2:v=0:a=1[moderna]",
        "[earlya][mida]acrossfade=d=0.5:c1=tri:c2=tri[erasa]",
        "[erasa][moderna]acrossfade=d=0.5:c1=tri:c2=tri,volume=0.48,"
        "afade=t=out:st=29.55:d=0.45[sfx]",
        "[3:a]atrim=duration=30,asetpts=PTS-STARTPTS,aresample=48000,volume=0.72,"
        "afade=t=in:d=0.12,afade=t=out:st=28.5:d=1.5[music]",
        "[music][sfx]amix=inputs=2:duration=first:normalize=0,volume=1.3335,"
        "alimiter=limit=0.89:attack=5:release=80:level=0[aout]",
    ])
    command = [ffmpeg, "-hide_banner", "-y", "-filter_complex_threads", "2"]
    for source in [args.initial, args.intermediate, args.current, MUSIC]:
        command += ["-i", str(source)]
    command += [
        "-filter_complex", graph, "-map", "[vout]", "-map", "[aout]",
        "-t", "30", "-r", "30", "-frames:v", "900", "-c:v", "libx264", "-preset", "medium",
        "-crf", "18", "-profile:v", "high", "-level:v", "4.1", "-pix_fmt", "yuv420p",
        "-maxrate", "16M", "-bufsize", "32M", "-g", "60", "-color_primaries", "bt709",
        "-color_trc", "bt709", "-colorspace", "bt709", "-color_range", "tv",
        "-c:a", "aac", "-b:a", "320k", "-ar", "48000", "-ac", "2", "-movflags", "+faststart",
        "-metadata", "title=The Diabolical Doctor | From Pixels to the Current Game",
        "-metadata", "artist=Carakal Games", str(args.output),
    ]
    WORK.mkdir(parents=True, exist_ok=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    (WORK / "encode-command.json").write_text(json.dumps(command, indent=2), encoding="utf-8")
    (WORK / "edit-manifest.json").write_text(json.dumps({
        "resolution": [1080, 1920], "duration_seconds": 30, "text_overlays": False,
        "eras": [
            {"start": 0, "end": 8.5, "commit": "59acb17d", "description": "Initial committed procedural pixel art"},
            {"start": 8, "end": 16.5, "commit": "2baf3bbd", "description": "Layered scientist and imported cop animations"},
            {"start": 16, "end": 30, "description": "Current game, full weapon builds and effects"},
        ],
        "source_note": "Old footage rendered from isolated git archives; original artwork was not simulated by reducing modern sprites.",
    }, indent=2), encoding="utf-8")
    subprocess.run(command, check=True)
    print("Saved:", args.output, flush=True)


if __name__ == "__main__":
    main()
