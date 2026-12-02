# lang — 语言表（CSV + Godot 内置翻译）

和 `boxHead-remake` 用的是同一套做法：**一份 CSV，Godot 导入成 `.translation`，运行期交给 `TranslationServer`**。
改文案只改 CSV，不用改代码。

## 文件

```
lang/
├─ lang.csv              语言表本体（表头 keys,en,zh）
├─ lang.en.translation   导入生成的英文翻译（别手改）
├─ lang.zh.translation   导入生成的中文翻译（别手改）
└─ README.md             本说明
```

`lang.csv` 第一列是键名（点分层级，比如 `menu.start`），后面每列一种语言，
表头就是 locale 代码（`en` / `zh`）。带占位符的条目按 GDScript 的 `%` 格式化：
表里写 `高分榜`、`hud.score` 写 `分数 %d`，代码里 `I18n.t("hud.score", [score])`。

CSV 里有逗号、引号的文案要用双引号包起来，内部引号写成两个（标准 CSV 规则）。
文件存成 UTF-8、不带 BOM。

## 工程里怎么登记

`project.godot` 的 `[internationalization]` 段（照 `boxHead-remake` 的写法）：

```ini
[internationalization]

locale/translations=PackedStringArray("res://lang/lang.en.translation", "res://lang/lang.zh.translation")
locale/fallback="zh"
locale/test="zh"
```

CSV 第一次被 Godot 导入时会自动生成两个 `.translation`，路径必须和上面一致。
换机器/新克隆仓库第一次用 Godot 打开工程会自动重跑导入。

## 代码里怎么用

```gdscript
I18n.t("menu.start")                 # 取当前语言文案
I18n.t("hud.score", [score])         # 填 %d 占位符
I18n.lang_label()                    # 当前语言的自称（"中文" / "English"）
I18n.toggle_lang()                   # 中 ⇄ 英
I18n.set_lang("en")                  # 指定语言（内部 TranslationServer.set_locale + 存档 + 发信号）
I18n.language_changed.connect(fn)    # 手动 set 文案的页面接这个信号刷新
```

语言选择存到 `user://settings.cfg` 的 `[i18n] language`，下次启动沿用。
`I18n.t()` 查不到就原样返回键名，一眼能看出漏翻；`locale/fallback="zh"` 保证英文缺条时先回退中文。

## 加一门语言

1. 在 `lang.csv` 末尾加一列，表头写 locale（比如 `jp`），逐行补译文
2. Godot 重新导入，生成 `lang.jp.translation`
3. 在 `project.godot` 的 `locale/translations` 里加上 `"res://lang/lang.jp.translation"`
4. 在 `autoload/i18n.gd` 的 `LANGS` / `LANG_NAMES` 里登记 `"jp"` / `"日本語"`

界面代码不用动，`toggle_lang()` 会按 `LANGS` 顺序轮换。

## 文案键一览

| 键 | 用途 |
| --- | --- |
| `title.name` / `title.subtitle` | 标题主副标题 |
| `menu.exit` / `menu.start` / `menu.about` / `menu.help` / `menu.ranking` | 主菜单项（原版 6 项里的 5 项） |
| `menu.sound_on` / `menu.sound_off` | 声音开关项（就地改字） |
| `menu.hint` | 主菜单底部操作提示 |
| `select.level` / `select.hint` | 选关页 `Map %d`、操作提示 |
| `about.hint` / `help.hint` | 关于页、帮助页的返回/翻页提示（公司名写死中文，不进表） |
| `hud.score` / `hud.lives` | 游戏内 HUD（`%d`） |
| `game.hint_start` / `hint_paused` / `hint_continue` / `hint_gameover` | 游戏内状态提示 |
| `game.new_record` | 破榜提示（`%d` = 名次） |
| `footer.copyright` / `footer.credit` | 底部版权行、重制说明 |
| `highscore.title` / `col_rank` / `col_score` / `col_level` | 排行榜表头 |
| `highscore.empty` / `none` / `new_record` / `back` | 空位、空表提示、新纪录标记、返回提示 |
| `menu.highscore` / `menu.language` / `menu.quit` / `menu.best` | 早期按钮文案（现主菜单已不用，留作备用） |
