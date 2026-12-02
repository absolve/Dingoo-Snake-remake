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
