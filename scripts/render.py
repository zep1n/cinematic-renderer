#!/usr/bin/env python3
"""Render the Night Run timeline, one shot or a still. Python 3.9+ standard library."""
import argparse
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FPS = 24
SHOTS = {"full": (0, 360), "open": (0, 84), "dive": (84, 252),
         "chase": (252, 312), "exit": (312, 360)}
QUALITY = {"draft": (960, 3, 17), "hd": (1920, 12, 14), "4k": (3840, 40, 13)}
DEFAULT_PAINT = "ff6907"
FF = ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y"]


def parse():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("output", type=Path, help="new .mp4, or .png with --still")
    when = p.add_mutually_exclusive_group()
    when.add_argument("--shot", choices=SHOTS, help="full (default), open, dive, chase or exit")
    when.add_argument("--range", nargs=2, metavar=("START", "END"), type=float,
                      help="seconds, from 0 to 15, end exclusive, nearest frame")
    when.add_argument("--still", type=float, help="time in seconds [0,15) for PNG")
    p.add_argument("--quality", choices=QUALITY, default="draft", help="draft 540p, hd 1080p, 4k 2160p")
    p.add_argument("--width", type=int, help="override width, multiple of 32 between 320 and 3840")
    p.add_argument("--samples", type=int, help="override shutter samples per frame, 1 to 64")
    p.add_argument("--brand", default="zep1nyr", help="wing and slate text, max 24 characters, '' to omit")
    p.add_argument("--paint", default=DEFAULT_PAINT, help="body color as RRGGBB, default FF6907")
    p.add_argument("--look", choices=["auto", "study", "procedural"], default="auto",
                   help="auto uses the study image only with the original zep1nyr paint and wordmark")
    p.add_argument("--spray", type=float, default=1, help="rain, tire spray and lens hits, 0 to 2")
    p.add_argument("--shake", type=float, default=1, help="FPV vibration gain, 0 to 2")
    p.add_argument("--no-intro", action="store_true", help="remove opening split and captions")
    p.add_argument("--no-slate", action="store_true", help="stay on car through the last frame")
    audio = p.add_mutually_exclusive_group()
    audio.add_argument("--silent", action="store_true", help="omit all audio")
    audio.add_argument("--audio", type=Path, help="full 15 s effects stem from sound.py")
    p.add_argument("--force", action="store_true", help="replace an existing file after a successful render")
    a = p.parse_args()
    a.output = a.output.expanduser()
    a.output = a.output.parent.resolve() / a.output.name
    if a.output.is_symlink() or (a.output.exists() and not (a.force and a.output.is_file())):
        p.error("choose a new output name, or --force for an existing regular file")
    if ROOT in a.output.resolve().parents:
        p.error("write renders outside the skill directory")
    if a.output.suffix.lower() != (".png" if a.still is not None else ".mp4"):
        p.error("use .png for --still or .mp4 for motion")
    if a.still is not None:
        if not 0 <= a.still < 15 or a.audio:
            p.error("a still requires time in [0,15) and no audio file")
        a.first = math.floor(a.still * FPS)
        a.end = a.first + 1
        a.silent = True
    elif a.range is not None:
        lo, hi = a.range
        if not 0 <= lo < hi <= 15:
            p.error("range must be inside 0 to 15 seconds")
        a.first, a.end = (math.floor(t * FPS + .5) for t in (lo, hi))
        if a.end <= a.first:
            p.error("time range must include a frame")
    else:
        a.first, a.end = SHOTS[a.shot or "full"]
    if not a.silent:
        a.audio = (a.audio or ROOT / "assets/foley.wav").expanduser().resolve()
        if not a.audio.is_file():
            p.error("missing sound stem, supply --audio, or use --silent")
    width, samples, a.crf = QUALITY[a.quality]
    a.width = width if a.width is None else a.width
    a.samples = samples if a.samples is None else a.samples
    if not 320 <= a.width <= 3840 or a.width % 32 or not 1 <= a.samples <= 64:
        p.error("invalid width or samples, see --help")
    if not 0 <= a.shake <= 2 or not 0 <= a.spray <= 2:
        p.error("shake and spray must be in [0,2]")
    if not re.fullmatch(r"#?[A-Fa-f0-9]{6}", a.paint):
        p.error("paint must be six hex digits such as FF6907")
    a.paint = a.paint.lstrip("#").lower()
    a.brand = a.brand.strip()
    if len(a.brand) > 24 or not all(ch.isprintable() for ch in a.brand):
        p.error("use a short single-line brand")
    original = a.paint == DEFAULT_PAINT and a.brand == "zep1nyr"
    if a.look == "study" and not original:
        p.error("study has zep1nyr lettering and orange paint baked in, use auto or procedural")
    a.study = original and a.look != "procedural"
    if platform.system() != "Darwin":
        p.error("Metal rendering needs a Mac with a Metal-capable GPU")
    for tool in ("clang++", "ffmpeg", "ffprobe"):
        if not shutil.which(tool):
            p.error("required program not on PATH: " + tool)
    return a


def compile_scene(a, tmp):
    src = tmp / "metal"
    shutil.copytree(ROOT / "scripts/metal", src)
    options = {"USE_STUDY": int(a.study), "SHOW_INTRO": int(not a.no_intro),
               "SHOW_SLATE": int(bool(a.brand) and not a.no_slate),
               "SHAKE_FACTOR": f"{a.shake:.6f}f", "SPRAY_FACTOR": f"{a.spray:.6f}f"}
    for name, v in zip(("RED", "GREEN", "BLUE"), bytes.fromhex(a.paint)):
        options["CAR_"+name] = f"{v/255:.9f}f"
        trim = dict(RED=255, GREEN=138, BLUE=10)[name] if a.paint == DEFAULT_PAINT else .78*v + 55
        options["TRIM_"+name] = f"{trim/255:.9f}f"
    (src / "settings.h").write_text("".join(f"#define {k} {v}\n" for k,v in options.items()))
    subprocess.run(["/bin/bash", "build.sh"], cwd=src, check=True)
    if a.study:
        subprocess.run(FF + ["-i", str(ROOT / "assets/study.png"), "-frames:v", "1",
                             "-pix_fmt", "rgba", "-f", "rawvideo", str(tmp/"work/rain.bin")],
                       check=True)
    return src


def encoder(a, target):
    args = FF + ["-f", "rawvideo", "-pixel_format", "rgba",
                 "-video_size", f"{a.width}x{a.width*9//16}", "-framerate", str(FPS), "-i", "pipe:0"]
    if a.still is not None:
        return args + ["-frames:v", "1", "-pix_fmt", "rgb24", "-update", "1", str(target)]
    if not a.silent:
        # 48 kHz / 24 fps = 2,000 stereo sample pairs per video frame.
        audio = (f"aresample=48000,atrim=start_sample={a.first*2000}:end_sample={a.end*2000},"
                 "asetpts=PTS-STARTPTS")
        args += ["-i", str(a.audio), "-map", "0:v:0", "-map", "1:a:0", "-af", audio,
                 "-c:a", "aac", "-b:a", "288k", "-ar", "48000", "-ac", "2"]
    else:
        args += ["-an"]
    vf = ("scale=out_color_matrix=bt709:out_range=tv,format=yuv420p,setsar=1,"
          "setparams=range=limited:color_primaries=bt709:color_trc=bt709:colorspace=bt709")
    return args + ["-vf", vf, "-colorspace", "bt709", "-color_trc", "bt709", "-color_primaries", "bt709",
                   "-c:v", "libx264", "-crf", str(a.crf), "-preset", "fast", "-threads", "8",
                   "-g", "24", "-keyint_min", "12", "-video_track_timescale", "12288",
                   "-movflags", "+faststart+write_colr", str(target)]


def verify(a, target):
    data = subprocess.check_output(["ffprobe", "-v", "error", "-show_streams", "-of", "json", str(target)])
    streams = {s["codec_type"]: s for s in json.loads(data)["streams"]}
    v = streams["video"]
    frames = a.end - a.first
    if (v["width"], v["height"]) != (a.width, a.width*9//16):
        raise ValueError("wrong frame size")
    if a.still is not None:
        if v["codec_name"] != "png":
            raise ValueError("expected PNG")
        return
    if (v["codec_name"] != "h264" or v["avg_frame_rate"] != "24/1"
            or int(v["nb_frames"]) != frames or abs(float(v["duration"])-frames/FPS) > .001):
        raise ValueError("incorrect video timing or codec")
    if ("audio" in streams) == a.silent:
        raise ValueError("unexpected or missing audio track")
    if not a.silent:
        s = streams["audio"]
        if (s["channels"] != 2 or int(s["sample_rate"]) != 48000
                or abs(float(s["duration"])-frames/FPS) > .024):
            raise ValueError("effects stem length, sample rate or channel mismatch")


def main():
    a = parse()
    a.output.parent.mkdir(parents=True, exist_ok=True)
    print(f"{'study' if a.study else 'procedural'} | frames {a.first}..{a.end-1} | "
          f"{a.width}x{a.width*9//16} | {a.samples} samples", file=sys.stderr, flush=True)
    with tempfile.TemporaryDirectory(prefix="cinematic-") as td, \
            tempfile.TemporaryDirectory(dir=a.output.parent, prefix=".render-") as out:
        root = Path(td)
        src = compile_scene(a, root)
        target = Path(out) / ("render" + a.output.suffix.lower())
        command = [str(root/"work/film"), str(a.width), str(a.samples),
                   str(a.first), str(a.end-1), a.brand]
        with subprocess.Popen(command, cwd=src, stdout=subprocess.PIPE) as film:
            try:
                subprocess.run(encoder(a, target), stdin=film.stdout, check=True)
            finally:
                film.stdout.close()
            if film.wait():
                raise RuntimeError(f"renderer exited with status {film.returncode}")
        verify(a, target)
        if a.force:
            os.replace(target, a.output)
        else:
            # A second render may have taken this name while the GPU was busy.
            os.link(target, a.output)
    print(a.output)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.CalledProcessError) as e:
        sys.exit("Render failed: " + str(e))
