# shaders — 着色器

## dingoo_bg.gdshader（当前主菜单背景）

照原版 320×240 主菜单做的：紫蓝底 + 斜向、砖缝式错位的 `DINGOO` 字标水印，整片缓慢滚动。

做法：把屏幕像素按 `angle_deg` 旋转，切成 `tile_px` 的格子（奇数行右移半格做砖缝），
每格居中画一张 `watermark_tex`，只取它的 alpha 当遮罩，再用 `TIME` 推进偏移量。
材质固定在 `shaders/dingoo_bg_material.tres`，主菜单 / 选关 / 关于 / 帮助 / 排行榜五页共用一份。

| 参数 | 当前值 | 作用 |
| --- | --- | --- |
| `base_color` | `#525584` | 底色（原版量出来的 82,85,132） |
| `mark_color` | `#5A6184` | 水印字色（90,97,132） |
| `mark_alpha` | 1.0 | 水印浓淡，低于 1 会更淡 |
| `viewport_px` | 640×480 | 视口尺寸，改分辨率时同步 |
| `tile_px` | 174×88 | 格子间距（横向/纵向），越小越密；88 来自原版 44 像素行距的 2 倍 |
| `mark_px` | 102×48 | 单个字标占的尺寸，等于字标实际画多大（原版字高约 23，2 倍 46–48） |
| `angle_deg` | -10 | 整片水印的倾角 |
| `speed_px` | 6 | 滚动速度（像素/秒） |
| `drift` | (1, 0.45) | 滚动方向，先归一化再乘速度 |
| `watermark_tex` | `assets/sprite/dingoo02.png` | 字标贴图（白底已抠透明） |

## scroll_bg.gdshader（早期版本，已不再被场景引用）

欢迎界面早期的程序化滚动格纹背景，纯数学实现（不需要贴图）。三层叠加：

| 层 | 效果 | 控制参数 |
| --- | --- | --- |
| 主格纹 | 16 px 一格，斜向滚动 | `cell_px`、`grid_speed` |
| 疏格纹 | 三格一循环、反向滚，做出视差纵深 | `ghost_speed` |
| 斜光带 | 一条缓慢扫过画面的亮带，模拟掌机屏反光 | `band_strength` |
| 暗角 | 边缘压暗，视线收到中间 | `vignette` |

调色：`bg_color`（底色）、`line_color`（格线）、`tint_color`（光带）。

### 想换成原版素材当背景

`pattern_tex` 是预留的贴图层：

1. 把可平铺的背景图拖进 `assets/sprite/`
2. 在 `ShaderMaterial_bg` 里把 `pattern_tex` 指过去
3. `pattern_mix` 从 0 调到 1.0，`pattern_scale` 管平铺密度

格纹会继续压在贴图上滚动，不用改 shader 代码。
项目开了 `default_texture_filter=0`（nearest），所以贴图不会被插值糊掉，像素边缘是硬的。

### 性能

纯屏幕空间数学运算，几百个像素一条，集显也吃不掉多少。GL Compatibility 后端完全支持
（只用 `TIME`、`UV`、`texture()`，没有任何多 pass 或深度依赖）。
