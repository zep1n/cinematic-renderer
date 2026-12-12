# Cinematic Renderer

[English](README.md) · [15 秒有声样片](docs/night-run.mp4) · [Codex Skill](SKILL.md)

用代码拍一场雨夜方程式赛车。开头四个渲染阶段共享同一台摄影机，轮胎甩起的水雾扫过分屏。随后镜头从楼群高处俯冲，穿过车阵，最终贴近后轮追拍。

[![程序材质生成的橙色赛车在雨夜赛道上行驶](docs/chase.jpg)](docs/night-run.mp4)

仓库里的样片由 1080p、24 fps 母版压制成 720p，画面用程序材质渲染，声音从零合成。制作过程没有使用视频生成模型、Blender 或 UE5。

## 先跑一个镜头

需要 Apple Silicon Mac、Xcode 命令行工具、Python 3.9+、带 libx264 的 FFmpeg 和 ffprobe。常规渲染只用 Python 标准库。下载并解压仓库后，在仓库根目录运行以下命令，输出位置要在仓库之外。

```bash
mkdir -p ../night-run-output
python3 scripts/render.py ../night-run-output/frame.png --still 11.68 --look procedural --quality hd
python3 scripts/render.py ../night-run-output/chase.mp4 --shot chase --brand APEX --paint 17AFC7 --shake 0.7 --spray 1.15
```

第一条渲染命令输出贴地追拍的效果帧。第二条输出一段 2.5 秒的换色样片。每次渲染会在本地编译程序，默认保留已有文件。若移动硬盘不支持硬链接，请先输出到本机 APFS 目录再拷贝。

## 只用源码生成完整短片

以下命令会合成引擎、换挡、风雨和水花声，再渲染 360 帧。这个流程无需读取 `assets/` 里的效果图和音轨，文字使用系统字体，没有配乐。

```bash
python3 -m venv .venv
.venv/bin/python -m pip install numpy scipy
.venv/bin/python scripts/sound.py ../night-run-output/race.wav
.venv/bin/python scripts/render.py ../night-run-output/film.mp4 \
  --look procedural --quality hd --samples 18 --audio ../night-run-output/race.wav
```

![四个镜头的实际渲染画面](docs/timeline.jpg)

| 镜头参数 | 时间 | 画面 |
| --- | --- | --- |
| `--shot open` | 0–3.5 秒 | 线框、白模、车漆与雨夜成片同屏 |
| `--shot dive` | 3.5–10.5 秒 | 穿越机俯冲穿过车群 |
| `--shot chase` | 10.5–13 秒 | 贴近车轮追拍尾翼 |
| `--shot exit` | 13–15 秒 | 掠过车侧、片尾字卡 |

用 `--range 7.25 12.5` 自选时间段，或用 `--still 11.68` 指定静帧。`--quality` 支持 `draft`、`hd`、`4k`。`--no-intro` 关闭分屏，`--no-slate` 关闭片尾字卡，`--silent` 关闭全部声音。更多参数见 `python3 scripts/render.py --help`。

## 在 Codex 里调用

在仓库根目录执行以下命令。若同名 Skill 已存在，命令会停止复制。

```bash
skills="${CODEX_HOME:-$HOME/.codex}/skills"
mkdir -p "$skills"
mkdir "$skills/cinematic-renderer" && \
  cp -R SKILL.md agents assets references scripts LICENSE "$skills/cinematic-renderer/"
```

可以直接这样描述拍摄需求。

> 用 $cinematic-renderer 做一段 2.5 秒雨夜贴地追拍。赛车改成冰蓝色，尾翼写 APEX，镜头抖动减半，保留雨声和引擎声，先出 1080p 样片。

## 从哪里改

[赛车几何](scripts/metal/formula.hpp) 控制车身、车轮与悬挂，[摄影机和车辆轨迹](scripts/metal/director.hpp) 控制编队与运镜。[Metal 渲染程序](scripts/metal/run.mm) 分别计算主视角与倒影，累积快门子帧，再处理景深和高光。[声音脚本](scripts/sound.py) 合成 48 kHz 立体声，[输出脚本](scripts/render.py) 负责音画对齐、编码和检查。

这是一套围绕 15 秒赛车场景设计的离线渲染程序。换车型、换城市或扩展时间线，需要修改场景和镜头代码。具体见[制作与调试说明](references/production.md)。

## 素材和许可证

代码与文档采用 [MIT 许可证](LICENSE)。以下为随附媒体的来源。

- `assets/study.png` 是 AI 生成的效果图。默认橙色 zep1nyr 版本从中采样尾翼图案和部分车尾细节。修改品牌或车漆会自动切换到程序材质。也可以显式指定 `--look procedural`。
- `assets/foley.wav` 是预先合成的无配乐音轨。可以用 `scripts/sound.py` 重新生成，或用 `--audio` 换入完整的 15 秒音轨。
- `docs/` 的预览图片和视频来自纯程序版本，渲染时不会读取。
