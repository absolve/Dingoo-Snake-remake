# Dingoo Snake — Godot 重制工程（骨架）

这是重制版的 Godot 4 工程，目录组织参考 `boxHead-remake` 那套约定。
当前是可运行的最小玩法骨架：贴图和音效已经整理进 `assets/`，但渲染仍是代码画的色块。

## 打开与运行

用 Godot 4.7（GL Compatibility 渲染后端）打开本目录 `game/`，在仓库根执行：

```
godot --path game
```

或在 Godot 项目管理器里「导入」并选择 `game/project.godot`。主场景是 `scene/main.tscn`。

> 语言表是 CSV（`lang/lang.csv`），Godot 会在第一次导入时生成
> `lang.zh.translation` / `lang.en.translation`。这两个文件被 `.gitignore` 忽略（和 boxHead-remake 一样），
> 所以**新克隆仓库后第一次必须先让 Godot 打开/导入一次工程**，否则 `project.godot` 里登记的翻译资源不存在，
> 命令行 `godot --path game` 可能报 “Cannot open file res://lang/lang.en.translation”。
> 手动导入：`godot --headless --path game --import`。

## 目录结构

```
game/
├─ project.godot          工程配置（640×480 视口、像素过滤关闭、自动加载单例、全局主题）
├─ icon.svg               工程图标（临时）
├─ autoload/              全局单例
│  ├─ game_state.gd       分数 / 生命 / 状态机（READY / PLAYING / PAUSED / GAME_OVER）
│  ├─ map_data.gd         网格常量 + 关卡 JSON 读取
│  ├─ settings.gd         音效 / 音乐开关（语言归 I18n 管，这里不存）
│  ├─ sfx_manage.gd       音效播放池（无资源时静默，不报错）
│  ├─ hiscore.gd          高分存档（读写 user://HigScore.bin，沿用原版两列 5 条结构）
│  ├─ i18n.gd             国际化单例：走 Godot 内置 CSV 翻译（TranslationServer），切换语言发信号
│  └─ transition.gd       场景切换：淡出 8 帧 / 全黑 8 帧 / 淡入 8 帧
├─ lang/                  语言表（和 boxHead-remake 同一套做法）
│  ├─ lang.csv            语言表本体，表头 keys,en,zh（唯一需要手改的文件）
│  ├─ lang.zh.translation 导入生成的翻译资源（默认中文，不纳管）
│  ├─ lang.en.translation 导入生成的翻译资源（英文，不纳管）
│  └─ README.md           怎么加语言、键名一览
├─ shaders/
│  ├─ dingoo_bg.gdshader  主菜单背景：紫蓝底 + 斜向砖缝式滚动的 DINGOO 水印
│  ├─ dingoo_bg_material.tres  上面那份的材质参数（主菜单 / 选关 / 关于 / 帮助 / 高分榜共用）
│  ├─ scroll_bg.gdshader  早期程序化格纹背景（已不再被场景引用，留作备份）
│  ├─ scroll_bg_material.tres  格纹背景的材质参数
│  └─ README.md           参数说明、换原版素材当背景的做法
├─ scene/
│  ├─ main.tscn           主菜单：水印背景 + 标题图 + 6 项单列滚动列表 + 底部版权
│  ├─ select.tscn         选关页：同样的背景和标题图 + Map 1–5 一屏列表
│  ├─ about.tscn          关于页：整屏一行「深圳华芯飞科技」
│  ├─ help.tscn           帮助页：help_dis01–07 逐页翻
│  ├─ intro.tscn          早期做的三页厂标（模拟器实测原版没有这段，暂留作备份，未被引用）
│  ├─ highscore.tscn      排行榜：水印背景 + 5 条记录表
│  └─ game.tscn           游戏场景：Game(Node2D) → Snake(Node2D) / HUD(CanvasLayer)
├─ script/
│  ├─ main.gd             主菜单：6 项派发、声音开关、语言切换、标题图换图、标题音乐
│  ├─ menu_list.gd        可复用单列滚动菜单控件（3 行窗口、绿框、三角箭头、循环选择）
│  ├─ ui_util.gd          页面共用：标题图按语言换图 + 2 倍整数放大
│  ├─ select.gd           选关页：Map 1–5，确认后写 GameState.level_index 进游戏
│  ├─ about.gd            关于页：任意键返回
│  ├─ help.gd             帮助页：上下键翻页，B/Esc 返回
│  ├─ intro.gd            早期三页厂标（未引用）
│  ├─ highscore.gd        高分榜：按语言重建表格、高亮新纪录、Esc/B 返回
│  ├─ game.gd             网格、道具、计分、碰撞、关卡入口
│  └─ snake.gd            蛇：自动前进、转向队列、身体增长、自身绘制
├─ assets/
│  ├─ level/              关卡数据 map01–map05.json（不纳管，见下）
│  ├─ sprite/             原版贴图：359 张中文基准 + en/ 34 张英文差异图
│  └─ sound/              原版音频 12 个 wav（两套完全相同，只放一份）
└─ font/
   ├─ ui_theme.tres       全局主题：SystemFont 按名字挑系统中文字体
   └─ README.md           换像素字体的步骤
```

### 主菜单（`scene/main.tscn`）

版式照模拟器里量出来的原版 320×240 界面，按 2 倍放到 640×480：

- **背景**：全屏 `ColorRect` 挂 `shaders/dingoo_bg_material.tres`。底色 `#525584`（82,85,132），
  上面铺斜向、砖缝式错位的 `DINGOO` 字标水印（`#5A6184`，用 `dingoo02.png` 的 alpha 当遮罩），
  整片按 `TIME` 缓慢往右下淌。格子 174×88、字标 102×48、倾角 -10°，都是从原版截图里量出来的
  （原版 320×240 上行距 44、字高约 23，2 倍即 88 / 46–48）。参数都在材质里：
  `tile_px` 格子间距、`mark_px` 字标尺寸、`angle_deg` 倾角、`speed_px` 速度，改完重启就能看到效果。
- **标题图**：`titel.png`（中文「迪克蛇 Snake」142×67），英文切 `en/titel.png`（151×68），
  2 倍整数放大、顶部居中在 y=76（对应原版 logo 中心 y≈75/240）。
- **菜单**：单列 6 项、循环滚动、同时可见 3 行，行高 38、字号 22；选中项套绿色圆角框
  （`#73D352`，框宽按原版量出来的 136 px = 文字 + 24 px 左右留白），列表上下各一个青色三角箭头
  （`#428E94`）。顺序照原版：`退出游戏 → 开始游戏 → 关于 → 帮助 → 声音：开/关 → 排行榜`，
  默认停在「开始游戏」。控件是 `script/menu_list.gd`，选关页也复用它（`rows_visible = 5`、
  `show_arrows = false`、`prefix_text = "Map "` 让前缀走青色、数字走黄色）。
- **选中框动画**（`menu_list.gd`，可用 `frame_anim = false` 关掉回到原版硬跳）：
  列表进场时整块从透明淡入 0.28 秒；换项时框从旧行滑到新行（`slide_speed = 22`）；
  框本身还有一点很轻的呼吸亮度（`pulse_speed = 1.2`、`pulse_depth = 0.25`）。
  主菜单由于选中项始终在中间行、视觉上是文字在滚动，只有到列表首尾或选关页才看得到框滑动。
- **版权行**：底部居中 `© 2008 Dingoo Games`（黄 `#E7E352`，字号 16）。
- **音乐**：进标题页循环播 `titelmusic.wav`，`Settings.music_enabled` 关掉就不播。
- **国际化**：所有文案走 `I18n.t()`（底层是 `TranslationServer` + `lang/lang.csv`），按 L 即时切换中/英，
  选择记到 `user://settings.cfg` 的 `[i18n] language`。原版是分语言包发布的，这里合成一个包，语言项不占菜单位，只用 L 键。

### 选关页（`scene/select.tscn`）

原版按「开始游戏」直接进选关，没有厂标动画。同一个水印背景 + 同一张标题图，
中间一屏列出 `Map 1`–`Map 5`（`Map` 青色、数字黄色，选中项绿框），确认后把序号写进
`GameState.level_index` 再进 `game.tscn`；B / Esc 回主菜单。

### 关于页 / 帮助页

- `about.tscn`：原版整屏只有一行「深圳华芯飞科技」，按任意键或点鼠标返回。
  **这行公司名写死中文、不跟语言变**——原版英文包里也是中文，只有底部返回提示跟着切。
- `help.tscn`：原版说明图逐页翻（`help_dis01`–`07.png`），按 2 倍放大居中，
  上下/左右键翻页并循环，右下角显示页码；中文 7 页、英文包只有 5 页（`en/help_dis01`–`05.png`），
  页数按语言自动切换。
- 两页都用同一份水印背景，B / Esc 返回主菜单。

### 转场（`autoload/transition.gd`）

尺度的过渡（进选关页、进关于/帮助/排行榜、返回主菜单）都用这一个单例：**淡出 8 帧 → 全黑停 8 帧 →
换场景 → 淡入 8 帧**，60fps 下约 0.4 秒，和原版 8 帧一档的计数器同节奏。

黑色遮罩挂在 `layer = 100` 的 CanvasLayer 上，过渡期间 `mouse_filter` 切成 STOP 挡鼠标，
`Transition.is_busy()` 给按钮连点做保护。用法就一句 `Transition.change_scene(path)`，
不要 `await`（切换过程中调用它的节点会被释放）。标题页的开始/高分榜、高分榜的返回都走这里。

### 高分榜（`scene/highscore.tscn`）

对应原版 MainUI 的第 8 页。进页前播 `higsc.wav`（原版按第 4 项时播的就是索引 2 的音效）。

- 表格 3 列：名次 / 分数 / 关卡，5 行，空位显示 `----------`，一条记录都没有时显示提示语
- 新进的成绩用琥珀色 + `新` 标记高亮（`HigScore.last_rank`）
- 按语言切换时会整表重建，表头和数字都跟着换
- Esc 或 B 返回标题页

存档 `user://HigScore.bin`：沿用原版布局，**5 个 int32 分数 + 5 个 int32 第二列**，共 40 字节，
无文件头无校验；空位写 -1。第二列原版写的是 `engine+0x3C`（语义未确认），重制版先存关卡号。

### 素材为什么只有一套

原版两种资源包里 326 张图同名同字节，重复放没意义。所以 `sprite/` 只放中文版整套，
英文版里**内容不同**的 34 张放进 `sprite/en/`，代码按语言切目录前缀就能切换。
音频两套逐字节一致，`sound/` 一份就够。

素材清单与尺寸对照见 [assets/sprite/README.md](assets/sprite/README.md)，
音频说明见 [assets/sound/README.md](assets/sound/README.md)。

约定沿用 boxHead：场景 `scene/`、脚本 `script/` 同级镜像，跨场景共享的东西进 `autoload/`。

## 操作

| 按键 | 作用 |
| --- | --- |
| ↑↓ / W S | 菜单、选关页：移动选中项（循环） |
| 空格 / 回车 | 确认当前项 |
| L | 主菜单：切换 中文 ⇄ English |
| B / Esc | 选关、关于、帮助、排行榜：返回上一页 |
| ↑↓ ←→ | 帮助页：翻页 |
| W/A/S/D 或方向键 | 游戏内转向（蛇自己会一直往前爬） |
| Space | 开始 / 撞死后续命 / 死后重开 |
| R | 重开一局 |
| Esc | 主菜单退出；游戏内暂停 / 继续 |

## 已经实现的部分

- 主菜单按原版结构：水印滚动背景 + `titel.png` 标题图 + 6 项循环滚动列表（绿框、三角箭头）+ 底部版权，
  默认停在「开始游戏」，标题曲循环播放
- 6 项全部可用：退出游戏 / 开始游戏（→ 选关页）/ 关于 / 帮助 / 声音开关（就地改字、即时启停音乐）/ 排行榜
- 选关页：`Map 1–5` 一屏列表，选完进对应关卡（`GameState.level_index`）
- 关于页（整屏一行公司名）、帮助页（7 页说明图翻页）
- 排行榜：5 条两列记录（名次/分数/关卡），读写 `user://HigScore.bin`，新纪录高亮，空榜有提示
- 中英双语：`lang/lang.csv` 一份 CSV（表头 keys,en,zh，详见 `lang/README.md`），Godot 导入成两个 `.translation` 后在 `project.godot` 的 `[internationalization]` 登记，按 L 即时切换，菜单/HUD/各页文案跟着换
- 20×22 网格渲染（最外圈边框 + 中间 18×20 可玩区），尺寸与原版 `.map` 一致
- 从 `assets/level/mapXX.json` 读关卡，读不到就退回默认边框地图
- 出生点自动选「底行往上连续空地最长」的那一列，避免开局 0.8 秒就撞墙
- 自动前进、四向转向、禁止 180° 掉头、转向请求排队（一帧连按两下也不会自撞）
- 吃道具（格子值 1/2/3）加分 + 变长，道具消失
- 撞墙 / 撞边框 / 撞自己 → 扣一条命，三条命用完进入 GAME OVER
- HUD 显示分数与生命，提示行显示当前状态
- 音效已接：吃道具 `feed_01`、撞死 `dead`、Game Over `dingoofail`、开始 `start`（原版 wav 已在 `assets/sound/`）

## 还没实现（下一步）

1. **美术替换**：贴图已经整理进 `assets/sprite/`，但 `game.gd` / `snake.gd` 现在还是 `draw_rect` 色块。
   下一步把墙块（`map.png` 碎图集）、边框（`beijin.png`）、蛇身（`0`–`17.png`）、道具换成
   `draw_texture_rect_region`。要先定两件事：
   - 视口用 320×240 直出（贴图原生尺寸），还是保持 640×480 画 2×
   - 格子实际像素尺寸：原版 320 宽 / 20 列 = 16 px；22 行压在 240 高上约 11 px，纵向格子不是正方形
   这两点只能靠 `dingoo-emu.exe` 跑一次截图定，别凭猜。
2. **游戏内 BGM**：标题页已经循环播 `titelmusic`，进游戏后的 `gamemusic` 还没接
3. **规则补完**：字母道具按字母顺序吃的大额奖励、各类特殊道具（`SuperComp`、`Reviver`、`DreamPassage` 等）、关卡间过场
4. **死亡流程对齐原版**：现在还是三条命，原版是撞一次就死、进重来/回标题两项菜单（见 `docs/code-notes.md` 第十节）
5. **未知地形语义**：第 2、4 关出现格子码 `4 / 6 / 8 / 12`（成段的竖条结构，疑似管道或传送通道，对应 `DreamPassage`？），目前按实心障碍处理，画成青绿色；需要对着实机确认是否可穿行/传送
6. **相机/滚动**：原版有视口滚动和透视感，需要实机截图对照后再定方案

## 关卡数据说明

`assets/level/*.json` 是从原版 `.map` 解析出来的布局数据（`tools/map_export.py` 生成，
`tools/stage_assets.py` 复制进来），
属于原版游戏内容，只在本机研究用，已加进 `.gitignore`，不要随仓库分发。
删掉这些文件工程也能跑，只是地图退化成空白边框。

## 版权

原版《Dingoo Snake》的代码与美术版权不归本项目所有。本工程只重写玩法逻辑，
原版素材仅限本地个人研究，不得再分发或商用。
