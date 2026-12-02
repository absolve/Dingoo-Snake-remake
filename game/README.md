# Dingoo Snake — Godot 重制工程（骨架）

这是重制版的 Godot 4 工程，目录组织参考 `boxHead-remake` 那套约定。
当前是可运行的最小玩法骨架：贴图和音效已经整理进 `assets/`，但渲染仍是代码画的色块。

## 打开与运行

用 Godot 4.7（GL Compatibility 渲染后端）打开本目录 `game/`，在仓库根执行：

```
godot --path game
```

或在 Godot 项目管理器里「导入」并选择 `game/project.godot`。主场景是 `scene/main.tscn`。

## 目录结构

```
game/
├─ project.godot          工程配置（640×480 视口、像素过滤关闭、自动加载单例）
├─ icon.svg               工程图标（临时）
├─ autoload/              全局单例
│  ├─ game_state.gd       分数 / 生命 / 状态机（READY / PLAYING / PAUSED / GAME_OVER）
│  ├─ map_data.gd         网格常量 + 关卡 JSON 读取
│  ├─ settings.gd         设置占位（音效开关、语言）
│  └─ sfx_manage.gd       音效播放池（无资源时静默，不报错）
├─ scene/
│  ├─ main.tscn           入口：标题 + START / QUIT
│  └─ game.tscn           游戏场景：Game(Node2D) → Snake(Node2D) / HUD(CanvasLayer)
├─ script/
│  ├─ main.gd             菜单按钮 → 切场景
│  ├─ game.gd             网格、道具、计分、碰撞、关卡切换
│  └─ snake.gd            蛇：自动前进、转向队列、身体增长、自身绘制
├─ assets/
│  ├─ level/              关卡数据 map01–map05.json（不纳管，见下）
│  ├─ sprite/             原版贴图：359 张中文基准 + en/ 34 张英文差异图
│  └─ sound/              原版音频 12 个 wav（两套完全相同，只放一份）
└─ font/                  字体目录（放中文 TTF 后可设成全局默认字体）
```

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
| W/A/S/D 或方向键 | 转向（蛇自己会一直往前爬） |
| Space | 开始 / 撞死后续命 / 死后重开 |
| R | 重开一局 |
| Esc | 暂停 / 继续 |

## 已经实现的部分

- 20×22 网格渲染（最外圈边框 + 中间 18×20 可玩区），尺寸与原版 `.map` 一致
- 从 `assets/level/mapXX.json` 读关卡，读不到就退回默认边框地图
- 出生点自动选「底行往上连续空地最长」的那一列，避免开局 0.8 秒就撞墙
- 自动前进、四向转向、禁止 180° 掉头、转向请求排队（一帧连按两下也不会自撞）
- 吃道具（格子值 1/2/3）加分 + 变长，道具消失
- 撞墙 / 撞边框 / 撞自己 → 扣一条命，三条命用完进入 GAME OVER
- HUD 显示分数与生命，提示行显示当前状态
- 音效已接：吃道具 `feed_01`、撞死 `dead`、Game Over `dingoofail`（原版 wav 已在 `assets/sound/`）

## 还没实现（下一步）

1. **美术替换**：贴图已经整理进 `assets/sprite/`，但 `game.gd` / `snake.gd` 现在还是 `draw_rect` 色块。
   下一步把墙块（`map.png` 碎图集）、边框（`beijin.png`）、蛇身（`0`–`17.png`）、道具换成
   `draw_texture_rect_region`。要先定两件事：
   - 视口用 320×240 直出（贴图原生尺寸），还是保持 640×480 画 2×
   - 格子实际像素尺寸：原版 320 宽 / 20 列 = 16 px；22 行压在 240 高上约 11 px，纵向格子不是正方形
   这两点只能靠 `F:\dingoo-emu.exe` 跑一次截图定，别凭猜。
2. **BGM**：`titelmusic` / `gamemusic` / `higsc` 已就位，接一个循环播放的 AudioStreamPlayer 即可
3. **中文 UI**：把 `AlibabaPuHuiTi-3-85-Bold.ttf` 放进 `font/`，在 项目设置 → GUI → Theme → Custom Font 指过去（`project.godot` 里的 `gui/theme/custom_font`）
4. **规则补完**：字母道具按字母顺序吃的大额奖励、各类特殊道具（`SuperComp`、`Reviver`、`DreamPassage` 等）、排行榜写入、关卡间过场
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
