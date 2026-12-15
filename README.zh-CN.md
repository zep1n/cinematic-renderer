# Cinematic Renderer · 雨夜追车

[English](README.md)　·　[在 Codex 里使用](#在-codex-里使用)　·　[直接运行脚本](#直接运行脚本)　·　[制作笔记](references/production.md)　·　[更多视频作品](https://github.com/zep1n/GPT-6.3-Video)

**《NIGHT RUN》是一支用代码拍的 15 秒赛车短片。** 镜头从楼群上方俯冲，穿过车阵，贴近橙色赛车的左后轮，再沿车侧掠过。打开声音，能听到换挡、风切和轮胎压过积水的声音。全片没有配乐。

| [▶ 看成片 · 15 秒](docs/night-run-final.mp4) | [▶ 看初版与成片 · 7.5 秒](docs/night-run-before-after.mp4) |
| :---: | :---: |
| [![四层分屏合成雨夜画面，镜头俯冲穿过车阵，紧贴赛车尾翼](docs/night-run-final.webp)](docs/night-run-final.mp4) | [![同一段贴地追拍，上方是初版，下方是成片，原速后半速重放](docs/night-run-before-after.webp)](docs/night-run-before-after.mp4) |
| 1080p · 24 帧/秒 · 立体声 | 上为初版，下为成片 · 先原速，再半速 |

上方动图静音循环，点击画面可打开对应的有声 MP4 文件。下载仓库后，也可以用浏览器打开 [本地放映页](docs/index.html) 播放两段视频。

## 同一个弯，为什么第二版更像雨夜？

看 **10.5 到 13 秒** 的贴地追拍。第一遍盯着尾翼上的 `zep1nyr`，第二遍看左后轮和路面。

- **光从哪里来**　冷白光从车后方照进水雾。轮胎刚压过积水的地方最亮，远处的楼群隐进雨里。
- **水往哪里走**　水花从轮胎接地点向后甩。尾灯的红色倒影被路面纹理和积水打散，随车身一起移动。
- **镜头跟着谁**　相机跟住尾翼，留一点穿越机的震动。车身仍然清晰，近处的路面和护栏快速掠过。

初版和成片的机位也有变化。对比视频用相同的时间段展示两次拍摄，从第 2.5 秒开始以半速重放，方便看水花和反光。

## 在 Codex 里使用

这个 Skill 自带《NIGHT RUN》的三维场景和摄影机路径。在 **Apple Silicon Mac** 上用 Metal 逐帧渲染，需要 Xcode 命令行工具、Python 3.9 或更高版本、带 `libx264` 的 FFmpeg 和 `ffprobe`。使用默认音轨只需 Python 标准库。

下载并解压仓库，或运行以下命令获取源码。

```bash
git clone https://github.com/zep1n/cinematic-renderer.git
cd cinematic-renderer
```

在仓库根目录安装 Skill。已有同名目录时，下面的命令会停止复制，保留原来的版本。

```bash
skills="${CODEX_HOME:-$HOME/.codex}/skills"
mkdir -p "$skills"
mkdir "$skills/cinematic-renderer" && \
  cp -R SKILL.md README.md README.zh-CN.md LICENSE \
    agents assets docs references scripts "$skills/cinematic-renderer/"
```

在 Codex 中打开新对话，先试拍最容易看出差别的 2.5 秒。

> 用 `$cinematic-renderer` 试拍《NIGHT RUN》第 10.5 到 13 秒。保留橙色车漆和 zep1nyr 尾翼，穿越机贴着左后轮跟拍。镜头抖动降到原来的 70%，水雾增加 15%。先给我看第 11.68 秒的静帧，再出同一组参数的 1080p 视频。只保留引擎、换挡和风雨声。

满意后，可以接着说。

> 沿用刚才的参数，渲染完整 15 秒，保留四层分屏开场和片尾字卡。输出 4K、24 帧/秒的 MP4，保留拟音，不加配乐。

## 直接运行脚本

从仓库根目录运行。下面的三条渲染命令沿用试拍提示词里的相机和水雾参数，依次输出效果帧、追拍片段和整支片子。第一次试跑可以把 `4k` 换成 `draft`。

```bash
out="../night-run-output"
mkdir -p "$out"
python3 scripts/render.py "$out/frame.png" \
  --still 11.68 --quality hd --shake 0.7 --spray 1.15
python3 scripts/render.py "$out/chase.mp4" \
  --shot chase --quality hd --shake 0.7 --spray 1.15
python3 scripts/render.py "$out/film.mp4" \
  --shot full --quality 4k --shake 0.7 --spray 1.15
```

脚本会在临时目录编译，输出必须放在仓库外，已有文件默认不会被覆盖。若移动硬盘不支持硬链接，先输出到 Mac 本地目录再复制。

| 选取镜头 | 时间 | 画面 |
| --- | --- | --- |
| `--shot open` | 0–3.5 秒 | 同一机位展示线框、白模、车漆和雨夜成片，水花扫过分屏 |
| `--shot dive` | 3.5–10.5 秒 | 穿越机俯冲入弯，从车阵中穿过 |
| `--shot chase` | 10.5–13 秒 | 压低到后轮高度，追住尾翼 |
| `--shot exit` | 13–15 秒 | 沿车侧掠过，切到片尾字卡 |

![程序材质样片中的分屏、俯冲、穿车与侧追](docs/timeline.jpg)

- **换车漆和尾翼**　加上 `--paint 17AFC7 --brand APEX`。换色或换字会自动启用程序材质。
- **改镜头和水雾**　`--shake` 和 `--spray` 都接受 0 到 2，默认值为 1。水雾调到 0，路面依然湿润。
- **选一段时间**　用 `--range 7.25 12.5` 代替 `--shot`，音轨随画面一起裁切。用 `--still 11.68` 输出 PNG。
- **调整交付版本**　`draft`、`hd`、`4k` 分别为 540p、1080p、2160p。`--no-intro` 关闭分屏，`--no-slate` 去掉片尾字卡。`--silent` 会连引擎和雨声一起去掉。

## 画面和声音是怎么做的？

[车身和悬挂](scripts/metal/formula.hpp) 由代码构建。[摄影机和车辆轨迹](scripts/metal/director.hpp) 决定每一帧的位置。[Metal 渲染程序](scripts/metal/run.mm) 分开绘制主视角和镜像视角，再叠加快门采样、景深和高光。近景可以从 [湿路反射](scripts/metal/asphalt.metal)、[轮胎水雾](scripts/metal/spray.metal) 和 [镜头水滴](scripts/metal/glass.metal) 三处改起。

**成片和纯程序样片有一处重要区别。** 成片的橙色赛车从一张 [AI 生成的静态效果图](assets/study.png) 中采样尾翼图案和部分车尾细节。默认的橙色 `zep1nyr` 预设沿用这张图。[纯程序样片](docs/night-run.mp4) 使用 `--look procedural`，字样来自系统字体。两版都没有使用视频生成模型、Blender 或 UE5。

默认音轨是 [预先合成的立体声拟音](assets/foley.wav)。要自己合成引擎、换挡、风雨和水花声，可以运行下面的命令。这条流程无需读取 `assets/` 里的图片或音频。

```bash
mkdir -p ../night-run-output
python3 -m venv .venv
.venv/bin/python -m pip install numpy scipy
.venv/bin/python scripts/sound.py ../night-run-output/race.wav
.venv/bin/python scripts/render.py ../night-run-output/procedural.mp4 \
  --look procedural --quality hd --samples 18 --audio ../night-run-output/race.wav
```

预设时间线为 15 秒、360 帧。换车型、改城市或延长时间线需要修改场景、运镜和声音代码。详见 [制作与调试](references/production.md) 和 [Skill 指令](SKILL.md)。

## 许可

代码与文档采用 [MIT 许可证](LICENSE)。`docs/` 内的图片和视频供观看和对照，渲染器不会读取它们。
