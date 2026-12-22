"""Create the graphics and finish the 60-second Diabolical Doctor YouTube trailer.

Uses only the project's artwork, font, soundtrack, and freshly captured gameplay.
Run --graphics-only to prepare the title graphics without a gameplay capture.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import subprocess

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / ".local/youtube-trailer"
GRAPHICS = WORK / "graphics"
OUTPUT = ROOT / "godot/build/trailer/The-Diabolical-Doctor-YouTube-Trailer-60s.mp4"
FONT = ROOT / "godot/ui/fonts/JetBrainsMono-Bold.ttf"
ART = ROOT / "godot/art/lab/gothic-lab-scientist-v1.png"
MUSIC = ROOT / "godot/audio/doctor_diabolical_scratch.mp3"
FFMPEG_FALLBACK = Path.home() / "AppData/Local/Comfy-Desktop/ComfyUI-Installs/ComfyUI/ComfyUI/.venv/Lib/site-packages/imageio_ffmpeg/binaries/ffmpeg-win-x86_64-v9.0.2.exe"
W, H, FPS = 1920, 1080, 30
GREEN = (180, 255, 60)
WHITE = (242, 246, 238)

# Timings agree with youtube_capture.gd; do not advertise parked/retired mechanics.
CAPTIONS = [
    (0.30, 2.70, "THE CITY HAS A PROBLEM.", WHITE),
    (3.10, 5.10, "YOU.", GREEN),
    (7.20, 10.40, "BUILD YOUR\nDOOMSDAY WEAPON.", WHITE),
    (13.25, 16.10, "DASH IN. PUSH BACK.", WHITE),
    (19.25, 22.20, "BREAK THE BANK.", GREEN),
    (26.25, 29.30, "EXPERIMENT FREELY.", WHITE),
    (32.30, 35.50, "THEY SENT REINFORCEMENTS.", WHITE),
    (46.35, 49.40, "BECOME DIABOLICAL.", GREEN),
]


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT), size)


def tracking(draw: ImageDraw.ImageDraw, xy, text, face, fill, space=5):
    x, y = xy
    for letter in text:
        draw.text((x, y), letter, font=face, fill=fill)
        x += draw.textlength(letter, font=face) + space


def glow_text(canvas: Image.Image, xy, text, face, fill, radius=12):
    halo = Image.new("RGBA", canvas.size)
    d = ImageDraw.Draw(halo)
    d.text(xy, text, font=face, fill=(*fill, 65))
    canvas.alpha_composite(halo.filter(ImageFilter.GaussianBlur(radius)))
    d = ImageDraw.Draw(canvas)
    d.text((xy[0]+3, xy[1]+5), text, font=face, fill=(0, 0, 0, 170), stroke_width=2)
    d.text(xy, text, font=face, fill=(*fill, 255))


def create_graphics():
    GRAPHICS.mkdir(parents=True, exist_ok=True)
    for idx, (_, _, text, color) in enumerate(CAPTIONS):
        im = Image.new("RGBA", (W, 360), (0, 0, 0, 0))
        arr = np.zeros((360, W, 4), dtype=np.uint8)
        arr[:, :, :3] = [3, 9, 15]
        # Darkening only behind the top captions, leaving the action untouched.
        for y in range(360):
            arr[y, :, 3] = int(160 * max(0, 1-y/360) ** 1.2)
        im = Image.fromarray(arr)
        d = ImageDraw.Draw(im)
        size = 66 if "\n" in text else 70
        while max(d.textlength(line, font=font(size)) for line in text.splitlines()) > 1660:
            size -= 1
        face = font(size)
        box = d.multiline_textbbox((0, 0), text, font=face, spacing=6, align="center")
        width, height = box[2]-box[0], box[3]-box[1]
        x, y = (W-width)/2, 94
        d.rounded_rectangle((W/2-44, 68, W/2+44, 72), 2, fill=(*GREEN, 255))
        d.multiline_text((x+3, y+5), text, font=face, spacing=6, fill=(0, 0, 0, 220), align="center", stroke_width=2)
        d.multiline_text((x, y), text, font=face, spacing=6, fill=(*color, 255), align="center")
        im.save(GRAPHICS / f"caption-{idx:02}.png")

    bg = ImageOps.fit(Image.open(ART).convert("RGB"), (W, H), method=Image.Resampling.LANCZOS)
    rgba = bg.convert("RGBA")
    mask = np.zeros((H, W, 4), dtype=np.uint8)
    mask[:, :, :3] = [3, 10, 17]
    for x in range(W):
        # Strong contrast for title left; preserve the luminous lab on the right.
        a = 228 - 120 * (x/W) ** 1.3
        mask[:, x, 3] = int(a)
    rgba.alpha_composite(Image.fromarray(mask))
    # Subtle framing: a spare lab instrument aesthetic rather than a UI screen.
    d = ImageDraw.Draw(rgba)
    d.line((96, 75, 1824, 75), fill=(*GREEN, 95), width=1)
    d.line((96, 1005, 1824, 1005), fill=(*GREEN, 95), width=1)
    for x, y in ((96,75), (1824,75), (96,1005), (1824,1005)):
        d.ellipse((x-3, y-3, x+3, y+3), fill=(*GREEN, 225))
    rgba.convert("RGB").save(GRAPHICS / "endcard-background.png")

    titles = Image.new("RGBA", (W,H))
    d = ImageDraw.Draw(titles)
    tracking(d, (128, 123), "CARAKAL GAMES", font(26), (*WHITE, 230), space=7)
    d.rectangle((128, 293, 228, 299), fill=(*GREEN,255))
    tracking(d, (124, 338), "THE", font(48), (*WHITE,255), space=8)
    glow_text(titles, (119, 395), "DIABOLICAL", font(112), WHITE, radius=8)
    glow_text(titles, (115, 504), "DOCTOR", font(171), GREEN, radius=18)
    tracking(d, (128, 846), "SUBSCRIBE FOR UPDATES", font(30), (*WHITE,255), space=3)
    d.line((128, 907, 852, 907), fill=(*GREEN, 130), width=2)
    titles.save(GRAPHICS / "endcard-type.png")
    rgba.alpha_composite(titles)
    rgba.convert("RGB").save(GRAPHICS / "endcard-preview.jpg", quality=95)
    # A matching upload-ready 16:9 thumbnail, reusing the existing game art.
    rgba.convert("RGB").resize((1280,720),Image.Resampling.LANCZOS).save(GRAPHICS / "youtube-thumbnail.jpg", quality=95)
    manifest = {
        "title": "The Diabolical Doctor — Gameplay Trailer",
        "duration_seconds": 60, "fps": FPS, "resolution": [W,H],
        "gameplay_seconds": 52, "music": str(MUSIC.relative_to(ROOT)),
        "captions": [{"start":a,"end":b,"text":c} for a,b,c,_ in CAPTIONS],
        "endcard": {"start":52, "end":60, "cta":"SUBSCRIBE FOR UPDATES"},
    }
    (GRAPHICS / "edit-manifest.json").write_text(json.dumps(manifest,indent=2),encoding="utf-8")
    return manifest


def ffmpeg_exe():
    p = shutil.which("ffmpeg")
    if p:
        return p
    if FFMPEG_FALLBACK.exists():
        return str(FFMPEG_FALLBACK)
    raise FileNotFoundError("Set ffmpeg on PATH or install the imageio-ffmpeg binary.")


def make_filter(has_audio: bool, *, no_text=False, gameplay_only=False):
    no_text = no_text or gameplay_only
    gameplay_seconds = 60 if gameplay_only else 52
    graph = [
        f"[0:v]fps=30,scale=1920:1080:flags=lanczos,setsar=1,trim=duration={gameplay_seconds},setpts=PTS-STARTPTS[game]",
    ]
    current = "game"
    if gameplay_only:
        # Keep the edges quieter without obscuring the street shadows.
        graph.append("[game]eq=gamma=1.055:saturation=1.07,format=gbrp,vignette=angle=PI/8[graded]")
        current = "graded"
    if not gameplay_only:
        graph += [
        # 8 seconds = 240 frames; the laboratory slowly moves.
        "[2:v]scale=3840:2160,zoompan=z='1.0+0.022*on/239':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d=1:s=1920x1080:fps=30,trim=duration=8,setpts=PTS-STARTPTS[lab]",
        "[lab]format=yuv420p[end]" if no_text else "[lab][3:v]overlay=0:0:shortest=1,format=yuv420p[end]",
        "[game][end]concat=n=2:v=1:a=0[base]",
        ]
        current = "base"
    for idx, (start,end,_,_) in enumerate([] if no_text else CAPTIONS):
        stream=idx+4
        graph.append(f"[{stream}:v]format=rgba,fade=t=in:st={start}:d=0.14:alpha=1,fade=t=out:st={end-0.2}:d=0.2:alpha=1[c{idx}]")
        nxt=f"v{idx}"
        graph.append(f"[{current}][c{idx}]overlay=0:0:enable='between(t,{start},{end})':eof_action=pass[{nxt}]")
        current=nxt
    graph.append(f"[{current}]fade=t=out:st=59.3:d=0.7,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[vout]")
    graph.append("[1:a]atrim=duration=60,asetpts=PTS-STARTPTS,aresample=48000,volume=0.72,afade=t=in:d=0.18,afade=t=out:st=58:d=2[music]")
    if has_audio and gameplay_only:
        # Give transients a little space in the song. Key from the dry game
        # stem so the music recovers naturally between volleys.
        graph += [
            "[0:a]atrim=duration=60,asetpts=PTS-STARTPTS,aresample=48000,apad=whole_dur=60,"
            "highpass=f=36,equalizer=f=105:t=q:w=0.9:g=2.5,afade=t=out:st=59.3:d=0.7,asplit=2[key][fx]",
            "[music][key]sidechaincompress=threshold=0.055:ratio=2.2:attack=7:release=180:link=maximum[bed]",
        ]
        # A short rush of air into the boss, beam and final crowd reveals.
        # The descending low hit starts exactly on the first frame of each cut.
        for cut, lead, pitch in [(30, 0.72, 51), (40, 0.35, 74), (55, 0.95, 46)]:
            graph += [
                f"anoisesrc=color=pink:r=48000:d={lead}:seed={cut},highpass=f=240,lowpass=f=4200,"
                f"afade=t=in:d={lead}:curve=qua,afade=t=out:st={lead-0.035}:d=0.035,"
                f"adelay={round((cut-lead)*1000)}[air{cut}]",
                f"aevalsrc='0.26*sin(2*PI*({pitch}*t+3*(1-exp(-42*t))))*exp(-7*t)':s=48000:d=0.8,"
                f"afade=t=in:d=0.003,adelay={cut*1000}[hit{cut}]",
            ]
        graph += [
            "[bed][fx][air30][hit30][air40][hit40][air55][hit55]"
            "amix=inputs=8:duration=first:weights='1 1.12 0.85 1 0.64 0.65 1 1':normalize=0,"
            "volume=1.80,alimiter=limit=0.82:attack=5:release=90:level=0:latency=1[aout]",
        ]
    elif has_audio:
        graph += [
            f"[0:a]atrim=duration={gameplay_seconds},asetpts=PTS-STARTPTS,aresample=48000,volume=0.48,apad=whole_dur=60[sfx]",
            "[music][sfx]amix=inputs=2:duration=first:normalize=0,volume=1.3335,alimiter=limit=0.89:attack=5:release=80:level=0[aout]",
        ]
    else:
        graph.append("[music]volume=1.3335,alimiter=limit=0.89:attack=5:release=80:level=0[aout]")
    return ";\n".join(graph)


def build_command(source: Path, output: Path, *, test=False, no_text=False, gameplay_only=False):
    no_text = no_text or gameplay_only
    ffmpeg = ffmpeg_exe()
    probe = subprocess.run([ffmpeg,"-hide_banner","-i",str(source)],capture_output=True,text=True)
    has_audio = "Audio:" in probe.stderr
    cmd = [ffmpeg,"-hide_banner","-y","-filter_complex_threads","2","-i",str(source),"-i",str(MUSIC)]
    graphics = [] if gameplay_only else ["endcard-background.png"]
    if not no_text:
        graphics += ["endcard-type.png"]+[f"caption-{i:02}.png" for i in range(len(CAPTIONS))]
    for name in graphics:
        cmd += ["-loop","1","-framerate","30","-i",str(GRAPHICS/name)]
    filter_file=GRAPHICS/("finish-action-filter.txt" if gameplay_only else "finish-no-text-filter.txt" if no_text else "finish-filter.txt")
    filter_file.write_text(make_filter(has_audio,no_text=no_text,gameplay_only=gameplay_only),encoding="utf-8")
    cmd += ["-filter_complex",filter_file.read_text(encoding="utf-8"),"-map","[vout]","-map","[aout]",
            "-t","2" if test else "60","-r","30",
            "-c:v","libx264","-preset","fast" if test else "medium","-crf","18","-profile:v","high",
            "-level:v","4.1","-pix_fmt","yuv420p","-maxrate","16M","-bufsize","32M",
            "-color_primaries","bt709","-color_trc","bt709","-colorspace","bt709","-color_range","tv",
            "-x264-params","colorprim=bt709:transfer=bt709:colormatrix=bt709",
            "-c:a","aac","-b:a","320k","-ar","48000","-ac","2","-movflags","+faststart",
            "-metadata","title=The Diabolical Doctor | 60 Second Gameplay Trailer",
            "-metadata","artist=Carakal Games",str(output)]
    return cmd


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input",type=Path,default=WORK/"gameplay.avi")
    parser.add_argument("--output",type=Path)
    parser.add_argument("--no-text",action="store_true",help="Remove every caption and all title-card text; save a separate version.")
    parser.add_argument("--gameplay-only",action="store_true",help="Use 60 seconds of gameplay, without titles or a lab ending.")
    parser.add_argument("--graphics-only",action="store_true")
    parser.add_argument("--test",action="store_true",help="Encode the first two seconds to validate the graph.")
    args=parser.parse_args()
    args.no_text = args.no_text or args.gameplay_only
    create_graphics()
    print("Graphics:",GRAPHICS,flush=True)
    if args.graphics_only:
        return
    if not args.input.exists():
        raise FileNotFoundError(f"Gameplay capture missing: {args.input}")
    default_output=OUTPUT.with_stem(OUTPUT.stem+"-Action-No-Text") if args.gameplay_only else OUTPUT.with_stem(OUTPUT.stem+"-No-Text") if args.no_text else OUTPUT
    output=WORK/("finish-no-text-smoke.mp4" if args.no_text else "finish-smoke.mp4") if args.test else (args.output or default_output)
    output.parent.mkdir(parents=True,exist_ok=True)
    command=build_command(args.input,output,test=args.test,no_text=args.no_text,gameplay_only=args.gameplay_only)
    command_file="encode-action-command.json" if args.gameplay_only else "encode-no-text-command.json" if args.no_text else "encode-command.json"
    (GRAPHICS/command_file).write_text(json.dumps(command,indent=2),encoding="utf-8")
    subprocess.run(command,check=True)
    if not args.test and not args.no_text:
        shutil.copy2(GRAPHICS/"youtube-thumbnail.jpg",output.with_name("The-Diabolical-Doctor-YouTube-Thumbnail.jpg"))
    print("Saved:",output,flush=True)


if __name__=="__main__":
    main()
