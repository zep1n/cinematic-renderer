# 改镜头、拟音和材质

## 单独合成声音

`scripts/sound.py` 使用 NumPy、SciPy 和固定的随机种子。选择带有这两个包的 Python 环境，或在输出目录下建独立虚拟环境。先生成完整 15 秒的 48 kHz、24 位立体声 WAV。传给渲染脚本时仍用整条 WAV，脚本会按起止帧裁切。两组增益范围是 0–3，默认都为 1。响度保护会压低可能削波的混合。两组都要关闭时直接渲染静音版。

```bash
python3 "$SKILL/scripts/sound.py" weather.wav --engine 0.9 --weather 1.2
python3 "$SKILL/scripts/render.py" ground.mp4 --look procedural --shot chase --audio weather.wav --quality hd
```

每帧对应 2,000 个立体声采样点。更改动作或镜头时刻后，检查 `sound.py` 的换挡、过车和水雾触发时间。画面 `--spray` 参数只改变视觉效果。需要不同湿度时相应调整声音，勿把整条音轨简单变速。随附 `assets/foley.wav` 是本片合成的无配乐混音。重新合成的采样值可能有少量差异。

## 超出参数的改动

将整个技能目录复制到项目里，用副本中的 `scripts/render.py`。渲染脚本从自身位置找资源，只会编译 `scripts/metal` 的临时副本。保持原安装可复用。相机按秒取样，主车局部坐标使用米，向前为 +Z，向上为 +Y。

| 想改什么 | 先看哪些文件 | 检查方法 |
| --- | --- | --- |
| 动作和速度 | `director.hpp` 的 advance、line、where、pose 和 shoot | 车辆朝向和车轮转角来自轨迹，改完检查邻车间隙、超车声和尾流 |
| 穿越机 | `director.hpp` 的 ahead、side、alt、aim、angle、roll，`rig.inc` 的近景扰动，`flight.inc` 的俯冲和出弯 | 用世界坐标移动摄影机。给转弯留出反打和回正时间，检查 10.45 和 13.05 秒交接处。倾角曲线与随机震动分开调 |
| 车体与尾翼 | `formula.hpp`、`finishing.inc`、`car.metal`、`wordmark.hpp` | 改尾翼曲率时同步改字样 UV。程序材质可换字、换漆。原片贴图只适于原翼面和原品牌 |
| 城市、路面与光 | `city.hpp`、`wetset.hpp`、`city.metal`、`set.metal`、`asphalt.metal` | 优先保住近处围栏掠过的视差、移动高光和粗糙路面上的破碎倒影。改灯位时核对车身及路面的反射 |
| 水滴、尾流和镜头 | `spray.metal`、`pack.metal`、`glass.metal` | 胎后水雾随车辆运动，前镜片上的水滴随时间滑落。检查 11.7–12.3 秒是否遮挡尾灯或文字 |
| 分屏和后期 | `pre.metal`、`captions.hpp`、`frame.metal`、`glass.metal`、`run.mm` | 同场景同透视叠合线框、白模、材质和成片。分界线的斜率与标签位置要一起改 |
| 更改时长或帧率 | `render.py`、`run.mm`、`director.hpp`、各 shader 和 `sound.py` | 预设只支持 0–15 秒。扩展时间线要同步改帧边界、快门、转场、粒子时钟、字幕、声轨及验证条件 |

`run.mm` 按主相机和镜像相机分别渲染场景，进行快门子帧累加，在深度缓冲和多级高光纹理上做景深与调色。主机侧 `Director`、`Node` 和 Metal 侧 `D`、`Node` 要保持内存布局一致。编译时 Python 生成的 `settings.h` 由 C++ 和 Metal 两边共用。若着色器报错，按 `run.mm` 的拼接顺序定位到各段 `//LINK_`。

## 快速复核

完整视频可先抽取六个位置对照。片段预览要按自身帧号选取。相机运动还要看连续帧，单帧无法反映闪烁、卡顿或换挡时机。

```bash
ffmpeg -v error -i film.mp4 -vf "select='eq(n,12)+eq(n,43)+eq(n,126)+eq(n,201)+eq(n,280)+eq(n,326)',scale=640:360,tile=2x3" -frames:v 1 check.png
ffprobe -v error -show_entries stream=codec_name,width,height,avg_frame_rate,nb_frames,sample_rate,channels,duration -of json film.mp4
```
