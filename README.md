# Cinematic Renderer

[**简体中文 · 成片与前后对比**](README.zh-CN.md) · [Final film](docs/night-run-final.mp4) · [Before and after](docs/night-run-before-after.mp4) · [Procedural demo](docs/night-run.mp4) · [Codex skill](SKILL.md) · [More films by zep1nyr](https://github.com/zep1n/GPT-6.3-Video/blob/main/README.en.md)

A programmable rain race for Apple Silicon. **Night Run** starts with four views of the same shot, dives through a pack of open-wheel cars, then flies just above the wet asphalt. The camera, geometry, light, spray and engine sound are all editable in source.

[![An orange race car throwing spray under floodlights, rendered using the procedural material](docs/chase.jpg)](docs/night-run.mp4)

The [final film](docs/night-run-final.mp4) uses the original wing texture. For a close look at the lighting, camera and tire spray, watch the [comparison](docs/night-run-before-after.mp4) at normal speed and then in slow motion. The first pass is on top.

The [procedural demo](docs/night-run.mp4) is a 720p viewing copy of a 1080p render at 24 fps. It uses the procedural material and a freshly synthesized stereo sound track. No video generation model, Blender or Unreal Engine was used.

## Render your first shot

On an Apple Silicon Mac, install the Xcode Command Line Tools, Python 3.9+ and FFmpeg with libx264 and ffprobe. The basic renderer uses the Python standard library. Output files go **outside the repository**.

Download and unpack the repository, then run these commands from its root.

```bash
mkdir -p ../night-run-output
python3 scripts/render.py ../night-run-output/frame.png --still 11.68 --look procedural --quality hd
python3 scripts/render.py ../night-run-output/chase.mp4 --shot chase --brand APEX --paint 17AFC7 --shake 0.7 --spray 1.15
```

The first run compiles an Objective-C++ host and Metal shaders locally. Use an unused output name. On a drive without hard links, render to a local APFS directory and copy the result afterward.

## Rebuild Night Run from code

The following commands generate the full 15 seconds of engine, gearbox, wind and rain sound, then render all 360 frames. This path works without either file in `assets/`. The wordmark uses system fonts. There is no background music.

```bash
python3 -m venv .venv
.venv/bin/python -m pip install numpy scipy
.venv/bin/python scripts/sound.py ../night-run-output/race.wav
.venv/bin/python scripts/render.py ../night-run-output/film.mp4 \
  --look procedural --quality hd --samples 18 --audio ../night-run-output/race.wav
```

![Split-screen, dive, passing cars and exit frames](docs/timeline.jpg)

| Shot | Time | Camera |
| --- | --- | --- |
| `open` | 0–3.5 s | Wireframe, clay, paint and wet finish merge into a close pass |
| `dive` | 3.5–10.5 s | Bank down through the city and thread the field |
| `chase` | 10.5–13 s | Catch the rear wing at wheel height |
| `exit` | 13–15 s | Sweep alongside the car and cut to the wordmark |

The preset covers one 15-second race. Use `--range 7.25 12.5` for a different cut or `--still 11.68` for a single frame. Choose `draft`, `hd` or `4k` with `--quality`. Use `--no-intro` to remove the split, `--no-slate` to remove the closing card, and `--silent` to omit audio. Run `python3 scripts/render.py --help` for all options.

## Use with Codex

Copy the skill files from this repository into a new skill directory. The following command stops if that directory already exists.

```bash
skills="${CODEX_HOME:-$HOME/.codex}/skills"
mkdir -p "$skills"
mkdir "$skills/cinematic-renderer" && \
  cp -R SKILL.md README.md README.zh-CN.md LICENSE \
    agents assets docs references scripts "$skills/cinematic-renderer/"
```

Try this prompt in Codex. The bundled skill instructions are written in Chinese. The command-line interface is in English.

> Use $cinematic-renderer for a 2.5-second rain chase. Put APEX on the rear wing, paint the car ice blue, halve the camera shake and keep the engine and rain. Show me a 1080p preview.

## How it works

- [Geometry](scripts/metal/formula.hpp) builds the car from parametric surfaces, wheels and suspension. [The director](scripts/metal/director.hpp) animates the field and camera in 3D.
- [The Metal host](scripts/metal/run.mm) renders direct and mirrored views, accumulates shutter samples and applies depth of field and bloom. [Wet asphalt](scripts/metal/asphalt.metal) and [tire spray](scripts/metal/spray.metal) have dedicated shaders.
- [Sound synthesis](scripts/sound.py) generates a 48 kHz stereo WAV. [The render script](scripts/render.py) aligns sound to the selected frames, encodes H.264 with FFmpeg and checks the export.

This is an offline renderer for a specific scene. New vehicles, locations and longer timelines require changes to the scene and direction code. See the [production notes in Chinese](references/production.md).

## Materials and license

Code and documentation are released under the [MIT License](LICENSE). The included media are listed separately.

- `assets/study.png` is an AI-generated still. The default orange **zep1nyr** preset samples it for rear-wing graphics and surface detail. Change the brand or paint to select the procedural version automatically, or specify `--look procedural`.
- `assets/foley.wav` is a synthesized effects mix. Recreate it with `scripts/sound.py` or supply a full 15-second stem via `--audio`.
- `docs/` includes the final cut, the before-and-after edit, and a separate procedural demo. These files are never used as render inputs.
