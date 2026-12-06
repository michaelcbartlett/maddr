"""Finish the native portrait gameplay capture as a 30-second, text-free Short."""
from __future__ import annotations

import argparse
import json
import re
import subprocess
from pathlib import Path

from finish_youtube import MUSIC, ROOT, ffmpeg_exe

WORK = ROOT / ".local/youtube-shorts"
OUTPUT = ROOT / "godot/build/trailer/The-Diabolical-Doctor-Shorts-30s-Vertical-No-Text.mp4"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=WORK / "gameplay.avi")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    ffmpeg = ffmpeg_exe()
    probe = subprocess.run([ffmpeg, "-hide_banner", "-i", str(args.input)], capture_output=True, text=True)
    if not re.search(r"Video:[^\n]*\b1080x1920\b", probe.stderr):
        raise ValueError("The Short requires a native 1080 x 1920 capture; refusing to stretch landscape footage.")
    if "Audio:" not in probe.stderr:
        raise ValueError("The gameplay sound effects track is missing.")
    graph = ";\n".join([
        "[0:v]fps=30,trim=duration=30,setpts=PTS-STARTPTS,setsar=1,"
        "fade=t=out:st=29.55:d=0.45,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[vout]",
        "[1:a]atrim=duration=30,asetpts=PTS-STARTPTS,aresample=48000,volume=0.72,"
        "afade=t=in:d=0.12,afade=t=out:st=28.5:d=1.5[music]",
        "[0:a]atrim=duration=30,asetpts=PTS-STARTPTS,aresample=48000,volume=0.48,"
        "apad=whole_dur=30,afade=t=out:st=29.55:d=0.45[sfx]",
        "[music][sfx]amix=inputs=2:duration=first:normalize=0,volume=1.3335,"
        "alimiter=limit=0.89:attack=5:release=80:level=0[aout]",
    ])
    command = [
        ffmpeg, "-hide_banner", "-y", "-filter_complex_threads", "2",
        "-i", str(args.input), "-i", str(MUSIC), "-filter_complex", graph,
        "-map", "[vout]", "-map", "[aout]", "-t", "30", "-r", "30", "-frames:v", "900",
        "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-profile:v", "high",
        "-level:v", "4.1", "-pix_fmt", "yuv420p", "-maxrate", "16M", "-bufsize", "32M",
        "-g", "60", "-color_primaries", "bt709", "-color_trc", "bt709",
        "-colorspace", "bt709", "-color_range", "tv", "-c:a", "aac", "-b:a", "320k",
        "-ar", "48000", "-ac", "2", "-movflags", "+faststart",
        "-metadata", "title=The Diabolical Doctor | 30 Second Gameplay Short",
        "-metadata", "artist=Carakal Games", str(args.output),
    ]
    work = args.input.resolve().parent
    work.mkdir(parents=True, exist_ok=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    (work / "encode-command.json").write_text(json.dumps(command, indent=2), encoding="utf-8")
    subprocess.run(command, check=True)
    print("Saved:", args.output, flush=True)


if __name__ == "__main__":
    main()
