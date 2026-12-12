---
name: cinematic-renderer
description: 基于随附的 Metal 三维渲染器制作或修改雨夜方程式赛车镜头。适用于 Night Run、zep1nyr、雨夜穿越机追车、赛车渲染分屏、程序化赛车拟音，以及从效果帧到成片的制作。在支持 Metal 的 Mac 上输出 PNG 或 MP4，预设时间线为 15 秒。
---

# Cinematic Renderer

把用户的意图落实到镜头、材质、声音和交付格式。沿用用户已确认的设计。此包内有完整的赛车场景和相机路径。超出这些预设的需求，例如改成摩托车、日景或换赛道，需要另写模型、灯光或路径。先识别这些改动，避免只换文字就交付。

## 运行

将 `SKILL` 设为包含本文件的目录绝对路径。从用户选定的输出目录执行命令。渲染需要 Apple Silicon Mac、可用的 Metal GPU、含 clang++ 的命令行工具、Python 3.9+、带 libx264 的 FFmpeg 与 ffprobe。在本地用临时目录编译和渲染，每次输出到新文件。常规流程只用 Python 标准库。完整参数用 `python3 "$SKILL/scripts/render.py" --help` 查看。

```bash
SKILL="${CODEX_HOME:-$HOME/.codex}/skills/cinematic-renderer"
python3 "$SKILL/scripts/render.py" look.png --still 11.68 --quality hd
python3 "$SKILL/scripts/render.py" proof.mp4 --shot chase --quality hd
python3 "$SKILL/scripts/render.py" film.mp4 --shot full --quality 4k
```

- 先按需求选范围。默认全片 15 秒，24 fps，16:9。可选 `--shot open` 0–3.5 秒、`dive` 3.5–10.5 秒、`chase` 10.5–13 秒、`exit` 13–15 秒，或 `--range 7.25 12.5`。片段从原时间线取样，音频跟随同一时间码。
- `--quality draft` 是 960×540 的快速检查，`hd` 是 1920×1080，`4k` 是 3840×2160。效果帧和正式交付时使用同一套车漆、文字、运镜与水雾参数。用户只要看图或试拍时，交付指定范围即可。用户已要求完整成片时，抽检通过后继续输出。
- 复现本片风格时默认用橙色和 zep1nyr。该组合会读取 `assets/study.png`，这张 AI 生成的效果图用于尾翼和部分车尾表面细节。修改品牌或车漆后自动改用程序材质。需要纯程序画面时明确传 `--look procedural`。使用系统字体生成字样。没有视频生成模型或预渲染视频输入。
- 例子 `--brand APEX --paint 12B6F4 --shake 0.7 --spray 1.15`。空字符串 `--brand ''` 去掉尾翼字样和片尾字卡。`--no-intro` 取消开头斜分屏及中文标签，`--no-slate` 保留尾翼字样并去掉片尾字卡。两个选项都不裁短时长。抖动和水雾倍率各为 0–2，基准为 1。水雾调零时赛道仍然湿润。
- 默认采用包内无配乐的立体声拟音。去配乐时保留这条音轨，完全静音才用 `--silent`。需要从零生成声音、改变引擎和风雨比例，或需要调整预设以外的镜头时，读 [制作和调试](references/production.md)。

## 验片

脚本会用 ffprobe 核对画幅、时长、帧数和音轨。再检查实际画面，重点看开头四层是否对齐、下俯穿车群有无穿模、贴地镜头的尾翼文字和轮胎接地、溅水后焦点能否恢复、结尾字样。抽取片段时按片段起点换算时间。声音变化时试听换挡和水滴的相对时间。发现问题只重做对应测试段，修正后再输出用户要求的版本。

交付时链接实际文件，说明规格、是否保留拟音及用了哪种材质。区分实时播放、逐帧离线渲染和已生成的参考图。保留可重跑的参数，用户要求源代码时附上对应版本和素材来源。
