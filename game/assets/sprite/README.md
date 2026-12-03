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

## 白底透明化

原版包里所有 PNG 都是 24 位无透明通道、白底（引擎靠白色透明键抠图）。贴到深色背景上会露出一圈白框，
所以对已经在用的 5 张 UI 图做过「只去掉与图像边缘连通的白像素」的洪水填充，画面内部的白（比如爪印、
蛇眼高光）保留：

`dingoo.png` `dingoo02.png` `logo3.png` `titel.png` `en/titel.png`

其它图暂时还是白底，谁先接进界面谁再做一次同样处理（阈值 244、4 邻域、只从四边起填）。

## 黑底透明化（游戏内贴图，`tools/key_alpha.py`）

游戏内那一套贴图跟 UI 相反，**透明色键是纯黑 `#000000`**，导出来是没有 alpha 的 24 位图。
直接画在天空/草地上会是一块块黑框，所以用 `tools/key_alpha.py`（纯标准库，不依赖 Pillow）就地转成 RGBA：

```
python tools/key_alpha.py                 # 处理内置 MANIFEST（41 张，已跑过，会 skip 已处理的）
python tools/key_alpha.py --dry-run       # 只看报告不落盘
python tools/key_alpha.py --list beijin.png yun.png
python tools/key_alpha.py --all --list beijin.png   # 连被枝条围住的封闭黑腔一起抠
python tools/key_alpha.py --thresh 20 --list kaiweipian_01.png  # 底色带一点蓝（#000010）时放宽阈值
```

两种模式：默认从四边 flood fill（不误伤图里的黑色描边）；`--all` 抠掉整图所有纯黑，
用在 `beijin.png` 这种"黑底被藤蔓围成封闭空腔"的图上——原版那些空腔是透出天空的。

已处理的 41 张：`beijin`、`yun`、`imprint_01–04_{a,b,c,d}`(16)、`toubu normal_*`(4)、`shenti1 turn_*`(4)、
`shewei normal_*`(4)、`tuzi_01–03`、`tuboshu_01–06`、`yasuoji_01–02`，外加道具用的
`kaiweipian_01/02`、`jinxing_01–03`（后 5 张用 `--thresh 20`）。
`shenti1 normal_*` 本来就没有黑边，会 skip。

**注意**：`tuzi_01`、`tuboshu_01/02`、`yasuoji_01/02`、`chaojiyasuoji_*` 在 s3dtex 里就是纯色键空图
（有效像素 0，只有 0x0001 色键 + 黑），不是透明化弄丢的，用不上就别选。

## 关键贴图尺寸

| 文件 | 尺寸 | 用途 |
| --- | --- | --- |
| `logo3.png` | 91×83 | DINGOO GAMES 爪印厂标，原版开场第 3 页（`ui2_draw` 画的 `logo3.s3dtex`） |
| `dingoo.png` | 113×10 | `© 2008 Dingoo Games` 版权行，重制版开场第 1 页 |
| `dingoo02.png` | 51×24 | DINGOO 字标，重制版开场第 2 页 |
| `beijin.png` | 70×240 | 左右两侧藤蔓边框竖条 |
| `map.png` | 20×8 | 墙块碎图集：一段墙 + 端帽 |
| `scene.png` | 17×10 | 关卡背景小图 |
| `score.png` | 142×129 | 结算/排行榜面板 |
| `game.png` / `game_01.png` / `game_02.png` | 69×24 / 24×26 | HUD 条与小图标 |
| `titel.png` | 142×67 | 主菜单标题图（中文版「迪克蛇 Snake」） |
| `en/titel.png` | 151×68 | 主菜单标题图（英文版），切语言时换这张 |
| `0`–`4` | 11×9 | 大号数字 |
| `5`–`17` | 8×8 | 蛇身、道具、小数字碎片 |
| `help_dis01`–`04` | 210×185 | 规则页 |
| `help_dis05` | 201×89 | 规则页 |
| `help_dis06` / `07` | 176×207 / 176×208 | 规则页（含字母顺序奖励说明） |

工程已全局关掉纹理过滤（`default_texture_filter=0`），导入后就是硬边像素效果。
