# 烬星防线 · MIDI 配乐

每首曲子都提供多轨标准 MIDI 文件。可以直接在编曲软件中改音符、力度和音长，或在 [compose.py](compose.py) 中改和声、旋律、鼓点、分段与声部。后者是生成这些 MIDI 的原创配方。项目内的音色由 [voices.py](voices.py) 的振荡器、噪声、滤波器和包络生成，不依赖外部音源、录音或采样包。

| 游戏位置 | 乐曲与源文件 | 速度 | 结构 | 音乐轨 | 时长 |
| --- | --- | ---: | ---: | ---: | ---: |
| 标题、关卡选择 | [高轨晨光 · High Orbit](menu.mid) | 90 BPM | 36 小节 | 9 | 96.00 秒 |
| 平板配装 | [信号甲板 · Signal Deck](briefing.mid) | 112 BPM | 40 小节 | 9 | 85.71 秒 |
| 出发、战场布防、交战 | [核心围城 · Core Siege](battle.mid) | 140 BPM | 56 小节 | 10 | 96.00 秒 |

三个文件均为 SMF 格式 1，4/4 拍，每拍 480 个刻度。另有一条指挥轨记录速度、拍号、调号、段落和循环结束位置。鼓组使用第 10 通道。直接在其他 MIDI 播放器中打开时，音色由该播放器的音源决定。游戏中的配器和混音可直接听 [三条立体声成品](../../assets/audio/music/)。

## 从 MIDI 制作游戏用音频

在项目根目录执行。开发环境使用 Python 3.12、NumPy 2.4.6、SciPy 1.17.1 和带 libvorbis 的 FFmpeg 8.1。FFmpeg 的可执行文件需位于 PATH。运行游戏不需要这些工具。

```powershell
python -m pip install numpy==2.4.6 scipy==1.17.1
python pipeline/music/render.py
python pipeline/music/check.py
```

- 只处理备战曲时可运行 `python pipeline/music/render.py briefing`。参数可组合，支持 `menu`、`briefing`、`battle`。
- 加上 `--stems` 将各轨干声和总线成品输出到 `pipeline/tmp/music/<曲名>/`。干声为 44.1 kHz 浮点 WAV，已包含声像、轨道增益和低频避让。总线再加入混响、左右延迟和动态处理。
- [render.py](render.py) 直接从 MIDI 解析每个音符，按整首长度回卷跨界的包络、回声和混响。成品输出到 `assets/audio/music/*.ogg`。项目保留对应的 `.import` 文件，开启从 0 秒开始的整曲循环。在 Godot 中重新导入后运行 `tests/audio.gd`。若改了歌曲长度、速度或轨道数量，也要同步更新该测试的预期值、导入的 BPM 及本文表格。
- [check.py](check.py) 把编码后的音频解码，核对音符边界、声道、帧数、峰值和最后一帧到第一帧的跳变。检查命令只读现有文件。

## 改谱与重建

**已在编曲软件改过 MIDI 时直接运行渲染脚本。** `compose.py` 会覆盖相应的 MIDI。先备份自行编辑的文件。只想恢复代码编排的战斗曲可执行 `python pipeline/music/compose.py battle`。不带曲名时重建三首并逐音符回读校验，单独重建 MIDI 只需 Python 标准库。

目前的内置渲染器针对本项目配器。保持每轨一个通道和固定速度，导出格式 1，保留完整尾小节。需要改节奏时修改 MIDI 速度事件。支持音符、力度、时值和每轨固定的乐器编号、音量 CC7、声像 CC10、混响 CC91、延迟 CC93。CC93 在普通 GM 音源中一般作为合唱发送。延音踏板请合并到音长。工程未实现弯音、变速段和连续控制器自动化。零起算的乐器编号与音色映射见 [voices.py](voices.py)。

[scenes/sound.tscn](../../scenes/sound.tscn) 的三个播放器都接入 Score 总线。[game/sound.gd](../../game/sound.gd) 以 0.92 秒等功率渐变切歌，保留静音或离开界面时的播放位置。暂停和弹窗降低背景音乐，游戏倍速不改变节拍。[game/main.gd](../../game/main.gd) 根据当前界面选择曲目。音效独立接入 Effects。
