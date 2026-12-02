# assets/sprite

已整理好的原版贴图，394 张，共 0.12 MB（像素图，体积很小）。用 `tools/stage_assets.py` 生成，可重跑。

## 布局

```
sprite/
├─ *.png          359 张：中文版（pack1）基准图，游戏默认用这一套
└─ en/*.png        34 张：英文版（pack2）里内容不同的同名图
```

两套里 326 张同名同字节的图只留了一份，没重复占空间。

- **只有 pack1 有**的 11 张（名字里带空格的几个，如 `open .png`、`continue game .png`、`exit game_01 .png`，还有 `begin game`、`highsc`、`load`、`link`）已经在基准目录里
- **pack2 独有**：0 张

## 34 张差异图

不完全都是文字页，也有图形/配色不同，接 UI 时别默认“只差文案”：

`0` `1` `2` `3` `4` `about` `about_dis` `close` `continue game` `dingoo` `dingoo02`
`exit game` `exit` `game_help` `help` `help_dis01`–`05` `logo3` `new game` `no` `off` `on`
`open` `option` `ranking` `renew` `score` `sound` `titel` `ui` `yes`

## 接入方式

```gdscript
# 中文（默认）
var tex := load("res://assets/sprite/ui.png")
# 英文变体
var tex_en := load("res://assets/sprite/en/ui.png")
```

建议之后在 `Settings` 里加个 `sprite_dir`，按语言拼前缀，一处切换全局生效。

## 关键贴图尺寸

| 文件 | 尺寸 | 用途 |
| --- | --- | --- |
| `logo3.png` | 320×240 | 满屏启动图（就是它证明原版分辨率是 320×240） |
| `beijin.png` | 70×240 | 左右两侧藤蔓边框竖条 |
| `map.png` | 20×8 | 墙块碎图集：一段墙 + 端帽 |
| `scene.png` | 17×10 | 关卡背景小图 |
| `score.png` | 142×129 | 结算/排行榜面板 |
| `game.png` / `game_01.png` / `game_02.png` | 69×24 / 24×26 | HUD 条与小图标 |
| `titel.png` / `titel_02.png` | 151×68 | 标题 logo |
| `0`–`4` | 11×9 | 大号数字 |
| `5`–`17` | 8×8 | 蛇身、道具、小数字碎片 |
| `help_dis01`–`04` | 210×185 | 规则页 |
| `help_dis05` | 201×89 | 规则页 |
| `help_dis06` / `07` | 176×207 / 176×208 | 规则页（含字母顺序奖励说明） |

工程已全局关掉纹理过滤（`default_texture_filter=0`），导入后就是硬边像素效果。
