# assets/sound

原版音频全部在这里，12 个 wav，共 0.5 MB。两套资源包（中文/英文）里的音频**逐字节相同**，所以只放了一份，没有 `en/` 目录。

| 文件 | 类型 | 原始大小 |
| --- | --- | --- |
| `titelmusic.wav` | 标题 BGM | 158,826 B |
| `gamemusic.wav` | 游戏 BGM | 128,000 B |
| `higsc.wav` | 排行榜 BGM | 115,358 B |
| `start.wav` | 开始 | 音效 |
| `dead.wav` | 死亡 | 音效 |
| `dingoofail.wav` / `dingoowin.wav` | 失败 / 通关 | 音效 |
| `feed_01`–`feed_05.wav` | 吃食物 | 音效 |

`SfxManage.play("feed_01")` 直接用文件名，找不到文件就静默跳过。

**采样率待确认**：原版 `.pcm` 没有头信息，这批 wav 是按 16000 Hz 转的。听着音调不对（偏快/偏慢约一倍）就用下面命令重转，然后重跑整理脚本：

```powershell
python tools/pcm_to_wav.py extracted/pack1_050000 extracted/wav/pack1 --rate 8000
python tools/stage_assets.py extracted game/assets
```

候选采样率：16000（当前）、8000、22050、44100。

## 电平修正（2026-12-03）

原版提出来的这几段**一次性音效电平异常低**，峰值只有：

| 文件 | 峰值 |
| --- | --- |
| `feed_02.wav` | −34.8 dBFS |
| `feed_04.wav` | −27.8 dBFS |
| `feed_03.wav` | −25.8 dBFS |
| `dead.wav` | −25.0 dBFS |
| `feed_01.wav` | −18.9 dBFS |

而三首音乐都是 0 dBFS 满刻度（`gamemusic` / `higsc` 峰值 32768）。按原样播放，吃食物、撞死的声音
会被 BGM 完全盖掉。所以本目录里**所有非音乐 wav 都做了峰值归一化到 −6 dBFS**（增益 +7…+29 dB，
`dingoofail` 本来就 −2.3 dB，未放大），源 `.pcm` 仍留在 `extracted/` 里没有改动。
重新导出后再归一化一次即可（16-bit 单声道，`audioop.mul` 按 `16384/peak` 缩放）。

## 道具 → 音效对应

`game.gd` 的 `ITEM_SFX = {1: feed_01, 2: feed_02, 3: feed_03}`：开胃片/白兔/金星各用一段。
`feed_04`、`feed_05` 留给后续补齐 11 类道具时按类型分配。
