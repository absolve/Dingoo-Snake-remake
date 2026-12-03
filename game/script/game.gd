extends Node2D

## 游戏主逻辑：棋盘绘制、道具、计分、碰撞、关卡切换
# 关卡数据来自 assets/level/mapXX.json（tools/map_export.py 从原版 .map 导出）
#
# 画面构成按模拟器实测的原版对准（原版 320×240 → 这里 2 倍画在 640×480）：
#   天空 #18a6ff + 飘云 + 左右藤蔓（game_bg.gd）
#   棋盘 = 土黄地面 #c68e4a + 边缘草齿 + 暗红木框（带上下高光/阴影）
#   地图里的 1/2/3 = 地面装饰（爪印），4 以上 = 实心块

## 实心块：墙、端帽、未知地形（4/6/8/12 疑似管道），撞上即死
const SOLID_VALUES := [4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17]
## 装饰值：原版地图里 1/2/3 是地面印记，不是道具（实测截图里棋盘上没有食物）
const DECOR_VALUES := [1, 2, 3]

## 棋盘配色（从模拟器截图取色）
const COLOR_GROUND := Color("#c68e4a")
const COLOR_GROUND_EDGE := Color("#b5754f")
const COLOR_FRAME_HI := Color("#a2614d")
const COLOR_FRAME_MID := Color("#763f39")
const COLOR_FRAME_DEEP := Color("#582526")
const COLOR_FRAME_DARK := Color("#522021")
const COLOR_SKY_SHADOW := Color("#2b7ab5")
## HUD 顶部条（原版 ui.png 的青蓝描边深色条）
const COLOR_HUD_BG := Color("#003031")
const COLOR_HUD_EDGE := Color("#00aaad")

## 地面装饰：爪印用原版 `imprint_01–04_{a,b,c,d}`（16 张 8×8 实心爪），碎点用 `1/2/3.png` 里的小斑
const DECOR_TILES := [
	preload("res://assets/sprite/imprint_01_a.png"), preload("res://assets/sprite/imprint_01_b.png"),
	preload("res://assets/sprite/imprint_01_c.png"), preload("res://assets/sprite/imprint_01_d.png"),
	preload("res://assets/sprite/imprint_02_a.png"), preload("res://assets/sprite/imprint_02_b.png"),
	preload("res://assets/sprite/imprint_02_c.png"), preload("res://assets/sprite/imprint_02_d.png"),
	preload("res://assets/sprite/imprint_03_a.png"), preload("res://assets/sprite/imprint_03_b.png"),
	preload("res://assets/sprite/imprint_03_c.png"), preload("res://assets/sprite/imprint_03_d.png"),
	preload("res://assets/sprite/imprint_04_a.png"), preload("res://assets/sprite/imprint_04_b.png"),
	preload("res://assets/sprite/imprint_04_c.png"), preload("res://assets/sprite/imprint_04_d.png"),
]

## 2–3px 的细碎斑点（原版 1/2/3.png 瓦片里的碎块）
const DECOR_DABS := [
	preload("res://assets/sprite/1.png"),
	preload("res://assets/sprite/2.png"),
	preload("res://assets/sprite/3.png"),
]

## 撞死瞬间的星形爆闪（原版 die_01..04，24×16，四帧由小到大再炸散）
## `assets/sprite/fx/` 下是把原图黑底/白底抠成透明后的版本（原图是 8bit 索引色，黑/白当背景色用）
const DIE_FRAMES := [
	preload("res://assets/sprite/fx/die_01.png"),
	preload("res://assets/sprite/fx/die_02.png"),
	preload("res://assets/sprite/fx/die_03.png"),
	preload("res://assets/sprite/fx/die_04.png"),
]
## 飞溅的土块（原版 dust_01..04，8×8 深褐碎块，同样抠了白底）
const DUST_FRAMES := [
	preload("res://assets/sprite/fx/dust_01.png"),
	preload("res://assets/sprite/fx/dust_02.png"),
	preload("res://assets/sprite/fx/dust_03.png"),
	preload("res://assets/sprite/fx/dust_04.png"),
]
const BURST_FRAME_TIME := 0.075   # 一帧爆闪停留时间（4 帧共 0.3s）
const BURST_DUST_TIME := 0.06     # 土块换帧间隔
const BURST_LIFE := 0.46          # 土块存活（带阻尼+重力飞散）
const DUST_COUNT := 6
## 爆闪演完再亮高分榜页（原版就是先炸一下再上榜）
const BURST_TO_HS_DELAY := 0.42
## 冲刺（按住与当前朝向一致的键）：每格帧数乘这个系数，原版看起来接近「一档变速」；
## 下限用 ACTIVATOR_FRAMES（2 帧/格），不会比加速剂还快
const DASH_FRAME_SCALE := 0.5

## 道具的类型、贴图、分数、身长、存活秒、音效全部收在 script/item_defs.gd 里
## （12 类：白兔/地鼠/开胃片/金星/银星/彩蛋/催化针/地震锤/加速剂/胃药/消化药/字母）

## 游戏内 BGM（原版 gamemusic.wav；标题曲在 main.gd 里单独接）
const GAME_MUSIC := "res://assets/sound/gamemusic.wav"
const MAIN_SCENE := "res://scene/main.tscn"
## 暂停菜单沿用主菜单那套滚动列表控件（同一套字体、选框、循环行为）
const MenuList := preload("res://script/menu_list.gd")
## 暂停菜单 5 项，顺序照原版：继续 / 重开 / 回标题 / 音乐开关 / 保存并退出
const PAUSE_ITEMS := ["resume", "restart", "to_title", "music", "save_exit"]

## 原版实机：开局棋盘上就有 1 个白兔，4 秒内没再刷第二个（未测到上限）
const ITEM_INTERVAL := 4.0
const MAX_ITEMS := 2
const START_ITEMS := 1
## DINGOO 字母链：按顺序吃满 6 个拿一次性大额奖励（help_dis05/07 原文）
const LETTERS := ["D", "I", "N", "G", "O", "O"]
const LETTER_BONUS := 200
## 地震锤一次唤出的地鼠数量（help_dis06「a horde of moles」）
const HAMMER_MOLES := 5
## 道具剩余 2.5 秒开始闪烁提醒即将消失（原版有计时字段 +0x06，到点就撤）
const ITEM_BLINK := 2.5
## 传送/复活光圈的持续时间（秒）
const PULSE_TIME := 0.45
## 撞死后先弹「高分榜」页停留这么多秒，再切「游戏结束」菜单（原版实测约 2 秒；按任意键可跳过）
const HS_DELAY := 2.0
## 原版逻辑步进跑在 60fps 上：`+0x1C70` 是「走一格要几帧」，换成秒就是 /60
const FRAME_RATE := 60.0
## 加速剂把每格帧数直接压到这个值（原版 `Activator` 的槽 5 行为，最快档）
const ACTIVATOR_FRAMES := 2
## 开局蛇长（格）：原版实机开局是「头+身+尾」3 格
const START_LEN := 3
## 开局朝向：原版实机是横向朝右出生
const START_DIR := Vector2i(1, 0)
## 出生行（相对棋盘左上角）：原版实机蛇头在第 13 行附近
const START_ROW := 13
## 出生点前方必须留出的空地格数（避免一开局就撞墙）
const RUNWAY := 8
const ANIM_FPS := 6.0
## 原版内部墙（格子码 4–17）在实机上是「撞得死但画不出来」的，为了像素一致默认不画；
## 想看障碍布局按 F1 或启动加 `--show-walls`（见 `_show_walls`），这里只决定启动默认值
const SHOW_WALLS := false
## 空地上补撒装饰瓦片的概率（把整盘覆盖率补到原版的约 6.7%）
const DECOR_CHANCE := 0.07
## 爪印贴图 8×8 画成 16×16（原版爪印在 640 下约 12×11 px）
const DECOR_PAW_SCALE := 1.6
## 每格撒一小撮碎点的概率
const DECOR_DAB_CHANCE := 0.12
## 原版棋盘比可玩区左右各宽两格（384 宽 vs 320），多出来的是草地，这里照样补上
const SIDE_PAD := 32.0
## 木框厚度：上/左薄 4px，底厚 14px，右中 7px（原版就是上左下右不对称）
const FRAME_LT := 4.0
const FRAME_B := 14.0
const FRAME_R := 7.0

var cols := 0
var rows := 0
var cell := 0
var grid: Array = []
var board_origin := Vector2.ZERO
var move_interval := 0.16
## 本关「每格帧数」与换算出的常态间隔（原版 `+0x1C70`）：关卡给，加速剂临时改
var base_frames := MapData.DEFAULT_FRAMES_PER_CELL
## `--slow`：外部脚本注入按键时把步进压到 0.6s/步（调试用，会盖过关卡速度）
var _slow := false
var level_index := 0

## 场地上的道具：格子坐标 -> {kind:int, ttl:float, phase:float, letter:int}
## ttl = 0 表示不会自己消失（白兔），>0 表示还剩多少秒
var items: Dictionary = {}
## 三种状态类道具的剩余秒数：开胃片 / 催化针 / 加速剂
var _buffs := {"appetizer": 0.0, "catalyst": 0.0, "activator": 0.0, "slim": 0.0}
## 连吃计数（原版 +0x1C74，消化药清零；分 = count*6+2）
var _combo := 0
## DINGOO 字母链进度：下一个该吃 LETTERS[_letter_index]
var _letter_index := 0
var _buff_cache := ""
## 复活之心的存量（吃心 +1，撞死时消耗 1 次原地续命）
var _revive := 0
## 传送/复活时的扩散光圈（纯特效，不影响判定）：{pos, t}
var _pulses: Array[Dictionary] = []
## 预计算的地面装饰：{tex, rect}
var decor: Array[Dictionary] = []

var _accum := 0.0
var _item_timer := 0.0
var _anim := 0.0
var _hint_key := ""
var _hint_args: Array = []
## `_flash_hint` 用的"临时提示"状态：到点后恢复成原来的文案
var _hint_prev_key := ""
var _hint_prev_args: Array = []
var _hint_hold := 0.0
## 撞死后「高分榜」页的剩余停留时间；>0 表示这一页正盖在棋盘上，游戏暂停
var _hs_timer := 0.0
var _hs_rank := -1
var _hs_panel: Panel
## 暂停菜单（纯代码搭在 HUD/Root 下，和游戏结束面板同一层）
var _pause_root: Control
var _pause_panel: Panel
var _pause_title: Label
var _pause_menu: Control
## 撞死爆闪：t<0 表示没在播；pos 是死亡格中心（屏幕坐标）
var _burst_t := -1.0
var _burst_pos := Vector2.ZERO
var _burst_chunks: Array = []
## 爆闪演完 → 亮榜页的延时（原版顺序：先炸再上榜）
var _hs_delay := 0.0
var _hs_pending_rank := -2
## 冲刺状态（按住同向键），影响步频和蛇的贴图
var _dashing := false
## `--demo-dash N`：把蛇钉在第 N 套冲刺贴图上出图（空 = 关）
var _demo_dash := ""
var _rng := RandomNumberGenerator.new()
## 调试演示：`--demo-snake` 时蛇自动绕圈（只为出图检查贴图朝向）
var _demo := false
var _demo_steps := 0
## `--demo-loop`：每 10 步右转一次，绕方形，用来检查四个方向的 45° 转弯头
var _demo_loop := 0
## 绕圈演示每次转向前走几格（`--loop-step N`，默认 4；蛇变长后 4×4 的圈会咬到自己，可以调到 6）
var _loop_step := 4
## `--show-walls`：把"实心但不可见"的内部墙画出来（默认关闭，保持原版观感）
var _show_walls := SHOW_WALLS
var _log_input := false
## `--demo-hunt`：让蛇自己追最近的道具（只为自动跑一遍道具/字母链路，不是正常玩法）
var _hunt := false

@onready var snake: Snake = $Snake
@onready var stage_label: Label = $HUD/Root/Stage
@onready var score_label: Label = $HUD/Root/Score
@onready var hint_label: Label = $HUD/Root/Hint
## 状态条：开胃片/催化针/加速剂的剩余秒数
@onready var buff_label: Label = $HUD/Root/Buff
@onready var gameover_panel: Control = $HUD/Root/GameOver
## 原版「游戏结束」是美术字：中文用 4 张 24×26 汉字（游戏结束），英文用 over.png
@onready var gameover_banner_zh: Control = $HUD/Root/GameOver/Banner/Zh
@onready var gameover_banner_en: TextureRect = $HUD/Root/GameOver/Banner/En
@onready var gameover_menu: Control = $HUD/Root/GameOver/Menu

## 游戏内 BGM（和标题曲一样靠 finished 重播做循环）
var _music: AudioStreamPlayer = null


func _ready() -> void:
	cols = MapData.COLS
	rows = MapData.ROWS
	cell = MapData.CELL
	_bind_arrow_keys()

	var view := get_viewport_rect().size
	board_origin = Vector2(
		floor((view.x - cols * cell) * 0.5),
		floor((view.y - rows * cell) * 0.5))

	GameState.score_changed.connect(_on_score_changed)
	I18n.language_changed.connect(_on_language_changed)
	GameState.reset()

	# 死亡菜单：原版是「游戏结束 + 重新开始 / 退出游戏」，和主菜单同一套滚动列表控件
	gameover_panel.visible = false
	gameover_menu.activated.connect(_on_gameover_selected)

	load_level(GameState.level_index)
	_enter_ready()
	_on_score_changed(GameState.score)

	# 调试/出图用：`godot --path . res://scene/game.tscn -- --auto-start` 跳过「空格开始」
	# 再加 `--demo-snake` 会让蛇自己拐弯绕圈（用来检查头/身/拐角/尾的贴图朝向）
	var args := OS.get_cmdline_user_args()
	if "--log-input" in args:
		print("[args] ", args)
	_demo = "--demo-snake" in args
	_demo_loop = 0
	if "--demo-loop" in args:
		_demo_loop = 1
	elif "--demo-loop-l" in args:
		_demo_loop = -1
	_show_walls = _show_walls or "--show-walls" in args
	var ls := args.find("--loop-step")
	if ls >= 0 and ls + 1 < args.size():
		_loop_step = maxi(2, int(args[ls + 1]))
	# 演示模式默认把墙画出来，否则绕圈绕到隐形墙上会看成"莫名其妙撞死"
	if _demo:
		_show_walls = true
	# `--level N`：直接开第 N 关（出帧/对比用，1 起算）
	var li := args.find("--level")
	if li >= 0 and li + 1 < args.size():
		GameState.level_index = clampi(int(args[li + 1]) - 1, 0, maxi(0, MapData.count() - 1))
		load_level(GameState.level_index)
		# HUD 的「场景 N」要跟着换，否则出图会和实际关卡对不上
		_refresh_hud()
	# `--lang en|zh`：出图/对照时强制切语言（会写进 user://settings.cfg，之后记得切回来）
	var la := args.find("--lang")
	if la >= 0 and la + 1 < args.size():
		I18n.set_lang(args[la + 1])
	# `--log-input`：把真实按键→转向、每步的头部/朝向打到 stdout，用来验证键鼠链路
	# `--slow`：把步进放慢到 0.6s/步，方便外部脚本注入按键时观察
	_log_input = "--log-input" in args
	_hunt = "--demo-hunt" in args
	if "--slow" in args:
		_slow = true
		move_interval = 0.6
	if "--auto-start" in args or _demo:
		_start_round.call_deferred()
	# `--demo-crash`：开局 1.5 秒后强制撞死，用来给「游戏结束」菜单出图
	if "--demo-crash" in args:
		get_tree().create_timer(1.5).timeout.connect(_on_crash)
	# `--item-test`：无头跑一遍每类道具的吃入口，把分数/身长/buff 变化打到 stdout
	if "--item-test" in args:
		_item_selftest.call_deferred()
	# `--demo-hs`：开局直接把「高分榜」页钉在屏幕上（给这一页出图/对齐原版用）
	if "--demo-hs" in args:
		get_tree().create_timer(0.8).timeout.connect(func():
			_show_highscore_page(-1)
			_hs_timer = 1e9)
	# `--shot <path>`：等画面稳定后由引擎自己存一张 640×480 的 PNG 再退出
	# （比抓窗口可靠，不受前台窗口/缩放影响）
	var sh := args.find("--shot")
	if sh >= 0 and sh + 1 < args.size():
		var shot_delay := 1.4
		var sd := args.find("--shot-delay")
		if sd >= 0 and sd + 1 < args.size():
			shot_delay = float(args[sd + 1])
		_capture_and_quit(args[sh + 1], shot_delay)
	# `--demo-burst`：开局 1.0 秒后强制撞死（配 `--shot` 抓爆闪的那几帧）
	if "--demo-burst" in args:
		get_tree().create_timer(1.0).timeout.connect(_on_crash)
	# `--audio-test`：打印当前音效/音乐开关读到的值（验证持久化用）
	if "--audio-test" in args:
		var cfg_probe := ConfigFile.new()
		var loaded := cfg_probe.load("user://settings.cfg")
		print("[audio] runtime sfx=%s music=%s | file load=%d audio.sfx=%s audio.music=%s | path=%s" % [
			Settings.sfx_enabled, Settings.music_enabled, loaded,
			str(cfg_probe.get_value("audio", "sfx", "<无>")),
			str(cfg_probe.get_value("audio", "music", "<无>")),
			ProjectSettings.globalize_path("user://settings.cfg")])
	# `--audio-set on|off`：把两个开关一起写盘（只为验证持久化）
	var aset := args.find("--audio-set")
	if aset >= 0 and aset + 1 < args.size():
		var want := args[aset + 1] == "on"
		Settings.set_sfx(want)
		Settings.set_music(want)
		print("[audio] set sfx=%s music=%s" % [Settings.sfx_enabled, Settings.music_enabled])
	# `--demo-items`：棋盘上摆满 12 类道具 + 6 个字母，用来出对照图
	if "--demo-items" in args:
		_item_showcase.call_deferred()
	# `--pause-test`：无头跑一遍暂停菜单（开→读 5 项→切音乐→关），把状态打到 stdout
	if "--pause-test" in args:
		_pause_selftest.call_deferred()
	# `--dash-test`：无头验证冲刺（步频对折 + 1/2/3 三套贴图能加载）
	if "--dash-test" in args:
		_dash_selftest.call_deferred()
	# `--dash-live`：真的往 InputMap 里注入「按住同向键」，看 _dashing 与步频是否真的跟着变
	if "--dash-live" in args:
		_dash_live_test.call_deferred()
	# `--demo-dash N`：钉在第 N 套冲刺贴图上出图（N=1..3），顺便把游戏冻住方便逐张对比
	var dd := args.find("--demo-dash")
	if dd >= 0 and dd + 1 < args.size():
		_demo_dash = args[dd + 1]
		get_tree().create_timer(0.9).timeout.connect(func():
			GameState.state = GameState.State.PAUSED)
	# `--demo-pause`：开局把暂停菜单钉在屏幕上（给这一页出图用）
	if "--demo-pause" in args:
		get_tree().create_timer(0.6).timeout.connect(func():
			_open_pause()
			_pause_menu.frame_anim = false)


## 道具自检：不靠蛇走位，直接对每类道具调 `_eat_item()`，把结果打成一行日志。
## 用于验证「计分 / 加长 / 状态效果 / 字母链」四条链路，跑法见 README。
func _item_selftest() -> void:
	# 先把 5 张图的「每格帧数 → 秒」打出来，方便核对关卡速度表
	for i in MapData.count():
		print("[test] map%d frames/cell=%d interval=%.3fs" % [
			i + 1, MapData.frames_per_cell(i), float(MapData.frames_per_cell(i)) / FRAME_RATE])
	for i in MapData.count():
		load_level(i)
		print("[test] load map%d -> move_interval=%.3fs" % [i + 1, move_interval])
	load_level(GameState.level_index)
	_start_round()
	var probe := Vector2i(MapData.PLAY_X + 1, MapData.PLAY_Y + 1)
	# 造一条 10 格的直蛇（朝右），这样「缩短 / 头尾对调」这类效果在日志里看得见
	var start := Vector2i(MapData.PLAY_X + 9, MapData.PLAY_Y + 13)
	var cells: Array[Vector2i] = []
	for i in range(10):
		cells.append(start - Vector2i(i, 0))
	snake.body.assign(cells)
	snake.prev_body.assign(cells)
	snake.dir = Vector2i(1, 0)
	snake.grow_pending = 0
	var body_len := snake.body.size()
	print("[test] begin score=%d len=%d dir=%s" % [GameState.score, body_len, snake.dir])
	for kind in ItemDefs.table():
		items.clear()
		_combo = 0
		_buffs["appetizer"] = 0.0
		_buffs["catalyst"] = 0.0
		_buffs["activator"] = 0.0
		_buffs["slim"] = 0.0
		_revive = 0
		_letter_index = 0
		# 每条用例前把蛇恢复成 10 格朝右，避免上一条用例的缩短/反转污染下一条
		snake.body.assign(cells)
		snake.prev_body.assign(cells)
		snake.dir = Vector2i(1, 0)
		snake.grow_pending = 0
		_place_item(probe, int(kind))
		if not items.has(probe):
			print("[test] kind=%d %s PLACE FAILED" % [kind, ItemDefs.name_key(kind)])
			continue
		var score_before := GameState.score
		var grow_before := snake.grow_pending
		var len_before := snake.body.size()
		var dir_before := snake.dir
		var head_before := snake.head()
		_eat_item(probe)
		print("[test] kind=%2d %-20s score %d->%d grow %d->%d pending=%d len %d->%d dir %s->%s head %s->%s revive=%d buffs=%s combo=%d letter=%d iv=%.3f" % [
			kind, ItemDefs.name_key(kind), score_before, GameState.score,
			grow_before, snake.grow_pending, snake.grow_pending, len_before, snake.body.size(),
			dir_before, snake.dir, head_before, snake.head(), _revive, str(_buffs), _combo, _letter_index, move_interval])
	# 字母链：按 D I N G O O 顺序吃满，再吃错一个看是否归零
	_letter_index = 0
	items.clear()
	print("[test] letter chain start index=%d" % _letter_index)
	for step in range(LETTERS.size() + 1):
		items.clear()
		_place_item(probe, ItemDefs.Kind.LETTER)
		var idx := int(items[probe]["letter"])
		var score_before := GameState.score
		_eat_item(probe)
		print("[test] letter step=%d expect=%s spawned_idx=%d score %d->%d next_index=%d" % [
			step, LETTERS[mini(step, LETTERS.size() - 1)], idx, score_before, GameState.score, _letter_index])
	# 吃错顺序：先刷到 index 2，再塞一个 index 5 的字母
	_letter_index = 2
	items.clear()
	_place_item(probe, ItemDefs.Kind.LETTER)
	items[probe]["letter"] = 5
	_eat_item(probe)
	print("[test] wrong letter -> index=%d (expect 0)" % _letter_index)
	# 复活之心：攒一次后强制撞死，应该原地续命（状态仍是 PLAYING）而不是弹结算
	GameState.state = GameState.State.PLAYING
	GameState.add_score(0)
	_revive = 1
	var score_keep := GameState.score
	_on_crash()
	print("[test] revive crash -> state=%s revive=%d score=%d(expect %d) head=%s gameover=%s" % [
		GameState.state, _revive, GameState.score, score_keep, snake.head(), gameover_panel.visible])
	# 没有存货时应该正常进结算：先演爆闪（约 0.42s）→ 亮高分榜页 → 到点弹菜单
	_revive = 0
	_on_crash()
	print("[test] second crash -> state=%s burst=%s hs_delay=%.2f hs_page=%s gameover=%s" % [
		GameState.state, _burst_t >= 0.0, _hs_delay,
		_hs_panel != null and _hs_panel.visible, gameover_panel.visible])
	_update_death_burst(BURST_TO_HS_DELAY + 0.02)
	print("[test] burst 4th frame -> burst=%s(dust %d) t=%.2f" % [
		_burst_t >= 0.0, _burst_chunks.size(), _burst_t])
	_update_hs_delay(BURST_TO_HS_DELAY + 0.02)
	print("[test] after burst -> hs_page=%s gameover=%s" % [
		_hs_panel != null and _hs_panel.visible, gameover_panel.visible])
	_update_highscore_page(HS_DELAY + 0.1)
	_update_death_burst(BURST_LIFE)
	print("[test] after hs page -> hs_page=%s gameover=%s burst_over=%s" % [
		_hs_panel != null and _hs_panel.visible, gameover_panel.visible, _burst_t < 0.0])
	print("[test] done")


## 出图：等 `delay` 秒让面板/动画就位，存整屏 PNG 后退出
func _capture_and_quit(path: String, delay: float = 1.4) -> void:
	var t := get_tree().create_timer(delay)
	t.timeout.connect(func():
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var err := img.save_png(path)
		print("[shot] %s err=%d size=%dx%d" % [path, err, img.get_width(), img.get_height()])
		get_tree().quit())


## 真实按键链路：注入「按住与朝向一致的键」，确认 _dashing 和步频真的变，松手真的复原
func _dash_live_test() -> void:
	_start_round()
	print("[dashlive] dir=%s start interval=%.3f" % [snake.dir, move_interval])
	var action := _action_for_dir(snake.dir)
	print("[dashlive] hold action=%s" % action)
	_send_action_key(action, true)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[dashlive] holding dashing=%s interval=%.3f" % [_dashing, move_interval])
	_send_action_key(action, false)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[dashlive] released dashing=%s interval=%.3f" % [_dashing, move_interval])
	# 反方向键不该触发冲刺
	var other := _action_for_dir(-snake.dir)
	print("[dashlive] hold opposite action=%s (expect dashing=false)" % other)
	_send_action_key(other, true)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[dashlive] opposite dashing=%s interval=%.3f" % [_dashing, move_interval])
	_send_action_key(other, false)
	await get_tree().process_frame
	print("[dashlive] done")


func _action_for_dir(d: Vector2i) -> String:
	if d == Vector2i(0, -1):
		return "move_up"
	if d == Vector2i(0, 1):
		return "move_down"
	if d == Vector2i(1, 0):
		return "move_right"
	return "move_left"


func _send_action_key(action: String, pressed: bool) -> void:
	# 直接改 action 状态：`Input.parse_input_event` 在 headless 下不会刷新 is_action_pressed
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


## 冲刺自检：步频对折 + 三套贴图逐个 load + 和加速剂叠加时不低于地板
func _dash_selftest() -> void:
	_start_round()
	print("[dash] base frames=%d interval=%.3f" % [base_frames, move_interval])
	_dashing = true
	_apply_speed()
	var want := maxf(float(ACTIVATOR_FRAMES), float(base_frames) * DASH_FRAME_SCALE) / FRAME_RATE
	print("[dash] dashing interval=%.3f (expect %.3f)" % [move_interval, want])
	snake.dash = true
	for i in range(Snake.DASH_SETS.size()):
		snake.dash_time = float(i) / Snake.DASH_FPS
		var set_name: String = snake._dash_set()
		var all_ok := true
		for part in ["head", "body", "corner", "tail"]:
			for key in ["s", "x", "y", "z"]:
				if snake._tex(part, key) == null:
					all_ok = false
		print("[dash] set=%s head_x=%s body_s=%s corner_s=%s tail_s=%s all_loaded=%s" % [
			set_name,
			snake._tex("head", "x").resource_path.get_file(),
			snake._tex("body", "s").resource_path.get_file(),
			snake._tex("corner", "s").resource_path.get_file(),
			snake._tex("tail", "s").resource_path.get_file(),
			all_ok])
	# 冲刺 + 加速剂：不能比 ACTIVATOR_FRAMES 还快
	_buffs["activator"] = 1.0
	_apply_speed()
	print("[dash] dash+activator interval=%.3f (expect %.3f)" % [move_interval, float(ACTIVATOR_FRAMES) / FRAME_RATE])
	_buffs["activator"] = 0.0
	# 松手恢复常态
	snake.dash = false
	snake.dash_time = 0.0
	_dashing = false
	_apply_speed()
	print("[dash] release interval=%.3f head_x=%s" % [move_interval, snake._tex("head", "x").resource_path.get_file()])
	print("[dash] done")


## 暂停菜单自检：开菜单 → 读 5 项文案 → 切一次音乐 → 关菜单，全程打印状态
func _pause_selftest() -> void:
	_start_round()
	print("[pause] before state=%s menu=%s" % [GameState.state, _pause_root != null and _pause_root.visible])
	_open_pause()
	print("[pause] opened state=%s visible=%s items=%s selected=%d" % [
		GameState.state, _pause_root.visible, str(_pause_menu.items), _pause_menu.get_selected()])
	print("[pause] music=%s label=%s" % [Settings.music_enabled, _pause_menu.items[3]])
	_toggle_music_from_pause()
	print("[pause] toggled music=%s label=%s" % [Settings.music_enabled, _pause_menu.items[3]])
	_toggle_music_from_pause()
	print("[pause] toggled back music=%s label=%s" % [Settings.music_enabled, _pause_menu.items[3]])
	# 选中项循环：5 项时按上应该绕到最后一项
	_pause_menu.set_selected(0)
	_pause_menu._move(-1)
	print("[pause] wrap up -> selected=%d (expect 4)" % _pause_menu.get_selected())
	_pause_menu.set_selected(4)
	_pause_menu._move(1)
	print("[pause] wrap down -> selected=%d (expect 0)" % _pause_menu.get_selected())
	_close_pause()
	print("[pause] closed state=%s visible=%s" % [GameState.state, _pause_root.visible])
	# 语言切换后菜单文案要跟着变
	I18n.set_lang("en")
	_open_pause()
	print("[pause] en items=%s" % str(_pause_menu.items))
	I18n.set_lang("zh")
	print("[pause] zh items=%s" % str(_pause_menu.items))
	_close_pause()
	print("[pause] done")


## 出图用：棋盘上按两排摆满 12 类道具，再单摆一排 D I N G O O
func _item_showcase() -> void:
	_start_round()
	items.clear()
	GameState.add_score(120)
	_buffs["appetizer"] = 12.0
	_buffs["catalyst"] = 7.0
	_buffs["activator"] = 4.0
	_refresh_buff_text()
	var kinds: Array = ItemDefs.table().keys()
	var x := MapData.PLAY_X + 1
	var y := MapData.PLAY_Y + 3
	var count := 0
	for kind in kinds:
		if int(kind) == ItemDefs.Kind.LETTER:
			continue  # 字母单独摆一排
		_place_item(Vector2i(x, y), int(kind))
		count += 1
		if count % 7 == 0:
			x = MapData.PLAY_X + 1
			y += 3
		else:
			x += 2
	# 字母链：D I N G O O（避开蛇身所在的那一行）
	x = MapData.PLAY_X + 2
	for i in range(LETTERS.size()):
		var cell_pos := Vector2i(x, y + 2)
		if _place_item(cell_pos, ItemDefs.Kind.LETTER):
			items[cell_pos]["letter"] = i
		x += 2
	# 冻结画面，方便外部截图对照（道具倒计时也一并停住）
	GameState.state = GameState.State.PAUSED
	_set_hint("")
	queue_redraw()


## 原版实机用方向键控制；project.godot 里只绑了 WASD，这里补上箭头键
func _bind_arrow_keys() -> void:
	var pairs := {
		"move_up": KEY_UP,
		"move_down": KEY_DOWN,
		"move_left": KEY_LEFT,
		"move_right": KEY_RIGHT,
	}
	for action in pairs:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var key: int = pairs[action]
		var exists := false
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey and (ev as InputEventKey).keycode == key:
				exists = true
				break
		if exists:
			continue
		var ev := InputEventKey.new()
		# 方向键用逻辑 keycode：物理键码在 Godot 4.7 里对特殊键另有偏移，
		# 用 physical_keycode 会匹配不上（实测事件 physical=4194444 / keycode=4194321）
		ev.keycode = key
		InputMap.action_add_event(action, ev)


## 调试：`--log-input` 时把到达窗口的按键事件原样打出来，用于排查映射问题
func _input(event: InputEvent) -> void:
	# 高分榜页停留期间按任意键直接跳过，进「游戏结束」菜单
	if _hs_timer > 0.0 and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		_close_highscore_page()
		get_viewport().set_input_as_handled()
		return
	# 暂停菜单里 B 当返回（Esc 走 pause 这个 action，在 _process 里收）
	if _pause_root != null and _pause_root.visible and event is InputEventKey:
		var kb := event as InputEventKey
		if kb.pressed and not kb.echo and kb.keycode == KEY_B:
			_close_pause()
			get_viewport().set_input_as_handled()
			return
	# F1：临时把内部墙画出来看一眼（原版这些格子实心但不可见，容易莫名其妙撞死）
	if event is InputEventKey:
		var k1 := event as InputEventKey
		if k1.pressed and not k1.echo and k1.keycode == KEY_F1:
			_show_walls = not _show_walls
			_flash_hint("game.hint_walls_on" if _show_walls else "game.hint_walls_off", [], 1.8)
			queue_redraw()
			return
	if not _log_input:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		print("[ev] key physical=%d keycode=%d pressed=%s echo=%s" % [k.physical_keycode, k.keycode, k.pressed, k.echo])


## 临时提示：显示 `secs` 秒后自动恢复成之前的提示文案
func _flash_hint(key: String, args: Array, secs: float) -> void:
	_hint_prev_key = _hint_key
	_hint_prev_args = _hint_args
	_set_hint(key, args)
	_hint_hold = secs


## 统一收口 HUD 提示文案，切换语言时能按 key 重新取一次
func _set_hint(key: String, args: Array = []) -> void:
	_hint_key = key
	_hint_args = args
	hint_label.text = "" if key == "" else I18n.t(key, args)


func _on_language_changed(_lang: String) -> void:
	_set_hint(_hint_key, _hint_args)
	_on_score_changed(GameState.score)
	_refresh_gameover_texts()
	if _hs_panel != null and _hs_panel.visible:
		_fill_highscore_panel()
	if _pause_root != null and _pause_root.visible:
		_pause_title.text = I18n.t("pause.title")
		_pause_menu.set_items(_pause_items())


## 失焦时把冲刺状态清掉：按住同向键切出窗口（Alt+Tab），回来时按键抬起事件可能收不到，
## `is_action_pressed` 会一直为 true，蛇就变成「没按键也一直在跑」的假冲刺
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_dashing = false
		if snake != null:
			snake.update_dash(false, 0.0)


func _process(delta: float) -> void:
	_anim += delta
	_update_pulses(delta)
	_update_highscore_page(delta)
	_update_hs_delay(delta)
	_update_death_burst(delta)
	# 冲刺：只有真正在跑图时才判（暂停/开局前/死亡后都不算），松手立刻回常速
	# `--demo-dash N` 出对照图时强制钉在第 N 套冲刺贴图上
	_dashing = (_demo_dash != "") or (GameState.state == GameState.State.PLAYING and _dash_key_held())
	snake.update_dash(_dashing, delta)
	if _demo_dash != "":
		snake.dash = true
		snake.dash_time = float(int(_demo_dash) - 1) / Snake.DASH_FPS
		snake.queue_redraw()
	# buff 会自然到期（加速剂结束就该回到本关常态速度），每帧合成一次开销可以忽略
	_apply_speed()
	# 临时提示（F1 看墙之类的）到点恢复
	if _hint_hold > 0.0:
		_hint_hold -= delta
		if _hint_hold <= 0.0:
			_set_hint(_hint_prev_key, _hint_prev_args)

	# 死亡后一切交给「游戏结束」列表处理（上下选、空格确认），这里不再自己吃键
	if GameState.state == GameState.State.GAME_OVER:
		return

	if Input.is_action_just_pressed("pause"):
		_toggle_pause()

	if Input.is_action_just_pressed("restart") and GameState.state == GameState.State.PLAYING:
		_restart_match()
		return

	if Input.is_action_just_pressed("confirm"):
		if GameState.state == GameState.State.READY:
			_start_round()
			return

	if GameState.state != GameState.State.PLAYING:
		return

	var turn := Vector2i.ZERO
	if Input.is_action_just_pressed("move_up"):
		turn = Vector2i(0, -1)
	elif Input.is_action_just_pressed("move_down"):
		turn = Vector2i(0, 1)
	elif Input.is_action_just_pressed("move_left"):
		turn = Vector2i(-1, 0)
	elif Input.is_action_just_pressed("move_right"):
		turn = Vector2i(1, 0)
	if turn != Vector2i.ZERO:
		var before := snake.pending.size()
		snake.request_turn(turn)
		if _log_input:
			print("[key] turn=%s queued=%s -> pending=%d" % [turn, snake.pending, snake.pending.size()])
			if snake.pending.size() == before and before >= 2:
				print("[key] rejected (queue full)")

	_accum += delta
	while _accum >= move_interval:
		_accum -= move_interval
		_step()
	# 原版是连续移动：把「本步走到哪了」喂给蛇，由它做像素插值，画面不再一格一格跳
	snake.set_progress(_accum / move_interval)

	_item_timer += delta
	if _item_timer >= ITEM_INTERVAL:
		_item_timer = 0.0
		_spawn_item()
	# 道具自己的存活倒计时 + 状态类 buff 倒计时
	_update_items(delta)

	queue_redraw()


## 载入第 index 张关卡；没有关卡文件时用默认边框地图兜底
func load_level(index: int) -> void:
	level_index = index
	var data := MapData.level(index)
	if data.is_empty():
		grid = _default_grid()
	else:
		var raw: Array = data["grid"]
		grid = _copy_grid(raw)
	# 原版每关速度不同：`.map` 头第 2 字节就是「每格帧数」，12/11/9/19/12
	base_frames = MapData.frames_per_cell(index)
	_apply_speed()
	items.clear()
	_build_decor()
	queue_redraw()


## 把「常态间隔 + 加速剂」合成当前实际步进间隔（原版是直接改写 `+0x1C70`）
func _apply_speed() -> void:
	if _slow:
		move_interval = 0.6
		return
	var frames := float(base_frames)
	if float(_buffs["activator"]) > 0.0:
		frames = minf(frames, float(ACTIVATOR_FRAMES))
	# 冲刺：按住与当前朝向一致的键时每格帧数打对折（和加速剂一样压到不高于 ACTIVATOR_FRAMES 的地板）
	if _dashing:
		frames = maxf(float(ACTIVATOR_FRAMES), frames * DASH_FRAME_SCALE)
	move_interval = maxf(frames / FRAME_RATE, 1.0 / FRAME_RATE)


## 冲刺判定：按住的方向键和蛇当前朝一致才算（原版就是这么个条件，换向键不会触发）
func _dash_key_held() -> bool:
	var d := snake.dir
	if d == Vector2i(0, -1):
		return Input.is_action_pressed("move_up")
	if d == Vector2i(0, 1):
		return Input.is_action_pressed("move_down")
	if d == Vector2i(1, 0):
		return Input.is_action_pressed("move_right")
	if d == Vector2i(-1, 0):
		return Input.is_action_pressed("move_left")
	return false


func _copy_grid(src: Array) -> Array:
	var out: Array = []
	for row in src:
		var line: Array = []
		for value in row:
			line.append(int(value))
		out.append(line)
	return out


func _default_grid() -> Array:
	var out: Array = []
	for y in range(rows):
		var line: Array = []
		for x in range(cols):
			var value: int = MapData.Cell.EMPTY
			if y == 0:
				value = MapData.Cell.EDGE_T
			elif y == rows - 1:
				value = MapData.Cell.WALL
			elif x == 0:
				value = MapData.Cell.EDGE_L
			elif x == cols - 1:
				value = MapData.Cell.EDGE_R
			line.append(value)
		out.append(line)
	return out


## 地面印记：原版是稀疏的 6–8px 实心爪印（`imprint_*`），整盘十几块大的、散布在干净地面上。
## 这里按格子撒、固定种子（同一关每次进来一样），位置带半格抖动，避免排成规则网格。
func _build_decor() -> void:
	decor.clear()
	_rng.seed = 7919 + level_index * 31
	for y in range(rows):
		for x in range(cols):
			var value: int = int(grid[y][x])
			if SOLID_VALUES.has(value):
				continue
			var chance := DECOR_CHANCE
			if DECOR_VALUES.has(value):
				# 地图里标了 1/2/3 的格子密度再高一点
				chance = minf(1.0, DECOR_CHANCE * 2.5)
			if _rng.randf() < chance:
				var tex: Texture2D = DECOR_TILES[_rng.randi_range(0, DECOR_TILES.size() - 1)]
				var jitter := Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-4.0, 4.0))
				decor.append(_decor_entry(tex, board_origin + Vector2(x * cell, y * cell) + jitter,
						DECOR_PAW_SCALE))
			# 小碎点（原版地面还有大量 2–3px 的细碎斑点，对应 1/2/3.png 那三张瓦片里的碎块）
			if _rng.randf() < DECOR_DAB_CHANCE:
				var dab: Texture2D = DECOR_DABS[_rng.randi_range(0, DECOR_DABS.size() - 1)]
				var jitter2 := Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-6.0, 6.0))
				decor.append(_decor_entry(dab, board_origin + Vector2(x * cell, y * cell) + jitter2))

	# 左右两块草地上也撒一些，别让边框里空得发亮
	for side in [-1, 1]:
		for i in range(12):
			var edge_x: float = board_origin.x + (0.0 if side < 0 else cols * cell)
			var span: float = SIDE_PAD - cell * 0.6
			var cx: float = edge_x + side * _rng.randf_range(cell * 0.5, span)
			var cy: float = board_origin.y + _rng.randf_range(cell * 0.5, rows * cell - cell * 1.5)
			var tile: Texture2D = DECOR_TILES[_rng.randi_range(0, DECOR_TILES.size() - 1)]
			decor.append(_decor_entry(tile, Vector2(cx, cy), DECOR_PAW_SCALE))


## 印记贴图 8×8，按 `scale` 放大后画在格子正中（原版爪印在 640 下约 12×11 px，所以放 2 倍）
func _decor_entry(tex: Texture2D, cell_pos: Vector2, scale_f: float = 1.0) -> Dictionary:
	var side := float(tex.get_width()) * scale_f
	var center := cell_pos + Vector2(cell, cell) * 0.5
	return {"tex": tex, "rect": Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side))}


func _enter_ready() -> void:
	GameState.state = GameState.State.READY
	_accum = 0.0
	snake.visible = false
	_set_hint("game.hint_start")


func _start_round() -> void:
	var start := _start_cell()
	var start_dir := START_DIR
	if _demo:
		# 演示模式改从棋盘底部中部往上走（那一列一定是长空地），方便连续拐两个弯
		var d := _demo_start_cell()
		start = d[0]
		start_dir = d[1]
	# 开局蛇身 3 格（头/身/尾），和原版实机一致；身尾按朝向反方向排在头后面
	for k in range(START_LEN):
		var c := start - start_dir * k
		if c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows:
			grid[c.y][c.x] = MapData.Cell.EMPTY
	_build_decor()
	queue_redraw()

	snake.position = board_origin
	snake.setup(start, start_dir, cell, START_LEN)
	items.clear()
	_buffs["appetizer"] = 0.0
	_buffs["catalyst"] = 0.0
	_buffs["activator"] = 0.0
	_buffs["slim"] = 0.0
	_apply_speed()
	_combo = 0
	_letter_index = 0
	_revive = 0
	_pulses.clear()
	_refresh_buff_text()
	for i in range(START_ITEMS):
		# 开局那一个固定是白兔（原版实机开局棋盘上就是一只兔子）
		_spawn_item(ItemDefs.Kind.FOOD)
	_item_timer = 0.0
	_demo_steps = 0
	if _demo:
		# 演示模式先给一段长度，好让头/身/拐角/尾同时出现
		snake.grow(14)
	gameover_panel.visible = false
	GameState.state = GameState.State.PLAYING
	_set_hint("")
	_start_music()
	_accum = 0.0


func _start_cell() -> Vector2i:
	# 原版实机：蛇从棋盘左侧中部横向朝右出生（3 格）。这里从左往右找第一段
	# 能放下 START_LEN 格的空地，行号优先用 START_ROW，找不到再看相邻行。
	var rows_to_try := [START_ROW, START_ROW - 1, START_ROW + 1, START_ROW - 2,
		START_ROW + 2, START_ROW - 3, START_ROW + 3]
	for ry in rows_to_try:
		var y: int = MapData.PLAY_Y + int(ry)
		if y < MapData.PLAY_Y or y >= MapData.PLAY_Y + MapData.PLAY_H:
			continue
		for x in range(MapData.PLAY_X + START_LEN - 1, MapData.PLAY_X + MapData.PLAY_W):
			var ok := true
			# 身后留 START_LEN 格、身前留 RUNWAY 格空地，保证开局不会马上撞墙
			for k in range(-(START_LEN - 1), RUNWAY + 1):
				if _is_solid(x + k, y):
					ok = false
					break
			if ok:
				return Vector2i(x, y)

	# 兜底：从底行往上找一段最长的空地
	var bottom := MapData.PLAY_Y + MapData.PLAY_H - 1
	var best_x := MapData.PLAY_X
	for x in range(MapData.PLAY_X, MapData.PLAY_X + MapData.PLAY_W):
		if not _is_solid(x, bottom):
			best_x = x
			break
	return Vector2i(best_x, bottom)


## 演示模式专用出生点：在底部行找一列最长的竖向空地，从最底下往上走
func _demo_start_cell() -> Array:
	var bottom := MapData.PLAY_Y + MapData.PLAY_H - 1
	# 先量中间那一列，后面只在"严格更长"时才改选——否则地图没有墙时，
	# 所有列一样长，会一路选到最左边 x=1，一拐弯就撞边框。
	var center := MapData.PLAY_X + MapData.PLAY_W / 2
	var best_x := center
	var best_run := _vertical_run(center, bottom)
	for x in range(MapData.PLAY_X, MapData.PLAY_X + MapData.PLAY_W):
		if x == center:
			continue
		var run := _vertical_run(x, bottom)
		if run > best_run:
			best_run = run
			best_x = x
	# 头放在离底边 4 格的位置，给身后的身/尾留出格位，不画出棋盘外
	var head_y := maxi(MapData.PLAY_Y, bottom - 4)
	return [Vector2i(best_x, head_y), Vector2i(0, -1)]


## 从 `y` 往上数这一列连续空地有多少格
func _vertical_run(x: int, y: int) -> int:
	var run := 0
	while y >= MapData.PLAY_Y and not _is_solid(x, y):
		run += 1
		y -= 1
	return run


func _is_solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return true
	var value: int = int(grid[y][x])
	return SOLID_VALUES.has(value)


## 在空格里随机放一个道具。kind 为 0 时按权重随机，否则指定类型（地鼠 / 开局白兔）
## ignore_cap=true 给字母链用：字母是任务目标，不占用普通道具的名额
func _spawn_item(kind: int = 0, ignore_cap: bool = false) -> bool:
	if not ignore_cap and items.size() >= MAX_ITEMS:
		return false
	var free := _free_cells()
	if free.is_empty():
		return false
	if kind == 0:
		kind = _pick_kind()
	var pick: Vector2i = free[_rng.randi_range(0, free.size() - 1)]
	return _place_item(pick, kind)


## 在指定格子放道具，成功返回 true
func _place_item(cell_pos: Vector2i, kind: int) -> bool:
	if items.has(cell_pos) or snake.occupied().has(cell_pos) or _is_solid(cell_pos.x, cell_pos.y):
		return false
	var d := ItemDefs.def(kind)
	items[cell_pos] = {
		"kind": kind,
		"ttl": float(d.get("life", 0.0)),
		"phase": _rng.randf_range(0.0, 8.0),
		"letter": _letter_index if kind == ItemDefs.Kind.LETTER else -1,
	}
	queue_redraw()
	return true


## 棋盘内所有「不是墙、没有道具、没有蛇身」的格子
func _free_cells() -> Array[Vector2i]:
	var free: Array[Vector2i] = []
	var body := snake.occupied()
	for y in range(MapData.PLAY_Y, MapData.PLAY_Y + MapData.PLAY_H):
		for x in range(MapData.PLAY_X, MapData.PLAY_X + MapData.PLAY_W):
			if _is_solid(x, y):
				continue
			var c := Vector2i(x, y)
			if items.has(c) or body.has(c):
				continue
			free.append(c)
	return free


## 按权重随机一个道具类型（权重表在 ItemDefs 里）
func _pick_kind() -> int:
	var total := ItemDefs.spawn_weight_total()
	if total <= 0:
		return ItemDefs.Kind.FOOD
	var roll := _rng.randi_range(1, total)
	for kind in ItemDefs.table():
		roll -= int(ItemDefs.def(kind).get("weight", 0))
		if roll <= 0:
			return int(kind)
	return ItemDefs.Kind.FOOD


## 地震锤 / 彩蛋：一次唤出一群地鼠
func _release_moles(count: int) -> void:
	for _i in range(count):
		_spawn_item(ItemDefs.Kind.MOLE, true)


## 刷出字母链里「当前该吃的那一个」（场上已经有一个就不再刷）
func _spawn_letter() -> void:
	for c in items:
		if int(items[c]["kind"]) == ItemDefs.Kind.LETTER:
			return
	_spawn_item(ItemDefs.Kind.LETTER, true)


## 道具倒计时 + 状态类 buff 倒计时，每帧调用
func _update_items(delta: float) -> void:
	if not items.is_empty():
		var expired: Array[Vector2i] = []
		for c in items:
			var entry: Dictionary = items[c]
			if float(entry["ttl"]) <= 0.0:
				continue
			entry["ttl"] = float(entry["ttl"]) - delta
			if float(entry["ttl"]) <= 0.0:
				expired.append(c)
		for c in expired:
			items.erase(c)
	for key in _buffs:
		if _buffs[key] > 0.0:
			_buffs[key] = maxf(0.0, float(_buffs[key]) - delta)
	_refresh_buff_text()


## 顶部状态条右侧那行「开胃 12s · 催化 5s · 加速 8s」
func _refresh_buff_text() -> void:
	var parts: Array[String] = []
	for row in [["appetizer", "item.appetizer"], ["catalyst", "item.catalyst"], ["activator", "item.activator"], ["slim", "item.slim"]]:
		var left := float(_buffs[row[0]])
		if left > 0.0:
			parts.append("%s %ds" % [I18n.t(row[1]), int(ceil(left))])
	if _revive > 0:
		parts.append(I18n.t("item.revive_left", [_revive]))
	var text := "  ".join(parts)
	if text == _buff_cache:
		return
	_buff_cache = text
	buff_label.text = text


## 吃到道具：计分 / 加长 / 状态效果 全在这里收口
func _eat_item(cell_pos: Vector2i) -> void:
	var entry: Dictionary = items[cell_pos]
	items.erase(cell_pos)
	var kind := int(entry["kind"])
	var d := ItemDefs.def(kind)
	SfxManage.play(String(d.get("sfx", "feed_01")))

	var is_animal := kind == ItemDefs.Kind.FOOD or kind == ItemDefs.Kind.MOLE
	var score := int(d.get("score", 0))
	var grow := int(d.get("grow", 0))
	var shrink := 0
	# 基础分 + 连吃加成（原版 +3 / count*6+2，见 docs/code-notes.md 第五节）
	if is_animal:
		_combo += 1
		score += _combo * 6 + 2
	# 开胃片：一段时间内一切得分额外增加
	if score > 0 and float(_buffs["appetizer"]) > 0.0:
		score = int(round(float(score) * ItemDefs.APPETIZER_MULT))
	# 催化针：吃动物多长；加速剂的加速在 _apply_speed() 里统一生效，这里不再改身长
	if is_animal and float(_buffs["catalyst"]) > 0.0:
		grow += ItemDefs.CATALYST_EXTRA_GROW
	# 超级压缩机的瘦身期：吃动物完全不增长
	if is_animal and float(_buffs["slim"]) > 0.0:
		grow = 0

	match kind:
		ItemDefs.Kind.APPETIZER:
			_buffs["appetizer"] = ItemDefs.BUFF_APPETIZER
		ItemDefs.Kind.CATALYST:
			_buffs["catalyst"] = ItemDefs.BUFF_CATALYST
		ItemDefs.Kind.ACTIVATOR:
			_buffs["activator"] = ItemDefs.BUFF_ACTIVATOR
			_apply_speed()
			_flash_hint("item.hint_activator", [], 1.6)
		ItemDefs.Kind.STOMACH_PILL:
			_buffs["activator"] = 0.0
			_apply_speed()
			_flash_hint("item.hint_stomach_pill", [], 1.6)
		ItemDefs.Kind.DIGEST_PILL:
			_combo = 0
			_flash_hint("item.hint_digest_pill", [], 1.6)
		ItemDefs.Kind.HAMMER:
			_release_moles(HAMMER_MOLES)
			_flash_hint("item.hint_hammer", [], 1.6)
		ItemDefs.Kind.COLOR_EGG:
			_open_egg()
		ItemDefs.Kind.LETTER:
			_eat_letter(int(entry["letter"]))
		ItemDefs.Kind.REVERSE_STAR:
			snake.reverse()
			_flash_hint("item.hint_reverse", [], 1.8)
		ItemDefs.Kind.COMPRESSOR:
			shrink = ItemDefs.COMPRESS_SHRINK
			_flash_hint("item.hint_compressor", [], 1.8)
		ItemDefs.Kind.SUPER_COMPRESSOR:
			shrink = ItemDefs.SUPER_COMPRESS_SHRINK
			_buffs["slim"] = ItemDefs.BUFF_SLIM
			_flash_hint("item.hint_super_compressor", [], 1.8)
		ItemDefs.Kind.REVIVER:
			_revive += 1
			_refresh_buff_text()
			_flash_hint("item.hint_reviver", [], 1.8)
		ItemDefs.Kind.DREAM_PASSAGE:
			_teleport_head()
			_flash_hint("item.hint_dream_passage", [], 1.8)

	if grow > 0:
		snake.grow(grow)
	elif grow < 0:
		snake.shrink(-grow)
	if shrink > 0:
		snake.shrink(shrink)
	if score != 0:
		GameState.add_score(score)
	if _log_input:
		print("[eat] kind=%d %s score=%+d grow=%+d shrink=%d combo=%d buffs=%s items=%d" % [
			kind, ItemDefs.name_key(kind), score, grow, shrink, _combo, str(_buffs), items.size()])
	_refresh_buff_text()
	queue_redraw()


## 梦境通道：整条蛇瞬移到另一处空地（头落目标格、身体朝身后排开），
## 起点与终点各放一个紫色扩散光圈。原版效果未确认，这里是按名字推定的实现。
func _teleport_head() -> void:
	var head := snake.head()
	var dir := snake.dir
	var length := maxi(snake.body.size(), 3)
	var occupied := snake.occupied()
	var targets: Array[Vector2i] = []
	for y in range(MapData.PLAY_Y, MapData.PLAY_Y + MapData.PLAY_H):
		for x in range(MapData.PLAY_X, MapData.PLAY_X + MapData.PLAY_W):
			if _is_solid(x, y):
				continue
			var c := Vector2i(x, y)
			# 瞬移距离太近没意义
			if c.distance_to(Vector2(head)) < 6.0:
				continue
			var ok := true
			# 身体占 c-dir*1 … c-dir*(length-1)，身前再留 3 格跑道
			for k in range(-(length - 1), 4):
				var cc: Vector2i = c + dir * k
				if _is_solid(cc.x, cc.y) or occupied.has(cc):
					ok = false
					break
			if ok:
				targets.append(c)
	if targets.is_empty():
		return
	var target: Vector2i = targets[_rng.randi_range(0, targets.size() - 1)]
	_add_pulse(head)
	_add_pulse(target)
	snake.setup(target, dir, cell, length)
	_accum = 0.0


## 光圈特效：0.45 秒内从半格扩到两格并淡出
func _add_pulse(cell_pos: Vector2i) -> void:
	_pulses.append({"pos": cell_pos, "t": 0.0})


func _update_pulses(delta: float) -> void:
	if _pulses.is_empty():
		return
	for i in range(_pulses.size() - 1, -1, -1):
		_pulses[i]["t"] = float(_pulses[i]["t"]) + delta
		if float(_pulses[i]["t"]) >= PULSE_TIME:
			_pulses.remove_at(i)


func _draw_pulses() -> void:
	for p in _pulses:
		var t := clampf(float(p["t"]) / PULSE_TIME, 0.0, 1.0)
		var center: Vector2 = board_origin + (Vector2(p["pos"]) + Vector2(0.5, 0.5)) * cell
		draw_arc(center, cell * (0.4 + 1.6 * t), 0.0, TAU, 22, Color(0.72, 0.45, 1.0, 1.0 - t), 2.0)


## 彩蛋：随机奖惩（help_dis04「吞食后随机奖惩」），有一档是推进字母链
func _open_egg() -> void:
	match _rng.randi_range(0, 5):
		0:
			GameState.add_score(80)
			_flash_hint("item.hint_egg_score_up", [], 1.6)
		1:
			GameState.add_score(-30)
			_flash_hint("item.hint_egg_score_down", [], 1.6)
		2:
			snake.grow(3)
			_flash_hint("item.hint_egg_grow", [], 1.6)
		3:
			snake.shrink(2)
			_flash_hint("item.hint_egg_shrink", [], 1.6)
		4:
			_release_moles(4)
			_flash_hint("item.hint_egg_moles", [], 1.6)
		_:
			_spawn_letter()
			_flash_hint("item.hint_egg_letter", [], 1.6)


## 按 DINGOO 顺序吃字母：吃对推进一格，吃满 6 个拿 LETTER_BONUS；吃错链条归零
func _eat_letter(idx: int) -> void:
	if idx != _letter_index:
		_letter_index = 0
		_flash_hint("item.hint_letter_reset", [], 1.8)
		return
	_letter_index += 1
	if _letter_index >= LETTERS.size():
		GameState.add_score(LETTER_BONUS)
		_letter_index = 0
		SfxManage.play("dingoowin")
		_flash_hint("item.hint_dingoo", [LETTER_BONUS], 2.4)
		return
	_flash_hint("item.hint_letter_next", [LETTERS[_letter_index]], 1.8)
	_spawn_letter()


func _restart_match() -> void:
	_hs_timer = 0.0
	_hs_delay = 0.0
	_hs_pending_rank = -2
	_burst_t = -1.0
	_burst_chunks.clear()
	if _hs_panel != null:
		_hs_panel.visible = false
	GameState.reset()
	load_level(level_index)
	_start_round()


## 暂停：原版在游戏中按退出键会弹一个 5 项菜单
## （继续游戏 / 重开一局 / 回标题 / 音乐开-关 / 保存高分并退出），不是简单的"停一下"
func _toggle_pause() -> void:
	if GameState.state == GameState.State.PLAYING:
		_open_pause()
	elif GameState.state == GameState.State.PAUSED:
		_close_pause()


func _open_pause() -> void:
	GameState.state = GameState.State.PAUSED
	_build_pause_panel()
	_pause_menu.rows_visible = PAUSE_ITEMS.size()
	_pause_menu.set_items(_pause_items())
	_pause_menu.set_selected(0)
	_pause_root.visible = true
	_pause_title.text = I18n.t("pause.title")
	_set_hint("")
	SfxManage.play("feed_02")


func _close_pause() -> void:
	if _pause_root != null:
		_pause_root.visible = false
	if GameState.state == GameState.State.PAUSED:
		GameState.state = GameState.State.PLAYING
	_accum = 0.0


## 5 项文案（第 4 项的开关状态跟着 Settings.music_enabled 走）
func _pause_items() -> Array:
	var list: Array = []
	for key in PAUSE_ITEMS:
		if key == "music":
			list.append(I18n.t("pause.music_on" if Settings.music_enabled else "pause.music_off"))
		else:
			list.append(I18n.t("pause." + String(key)))
	return list


func _build_pause_panel() -> void:
	if _pause_root != null:
		return
	var root := Control.new()
	root.name = "PausePage"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	$HUD/Root.add_child(root)

	var panel := Panel.new()
	panel.position = Vector2(170, 104)
	panel.size = Vector2(300, 272)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.192, 0.557, 0.58)
	style.border_color = Color(0.0, 0.604, 0.612)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)

	var title := Label.new()
	title.position = Vector2(0, 14)
	title.size = Vector2(300, 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.98, 0.9, 0.34))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(title)

	var menu: Control = MenuList.new()
	menu.name = "Menu"
	menu.position = Vector2(20, 56)
	menu.size = Vector2(260, 200)
	menu.row_height = 36.0
	menu.font_size = 20
	menu.frame_padding = 16.0
	menu.frame_height = 28.0
	menu.show_arrows = false
	panel.add_child(menu)
	menu.activated.connect(_on_pause_selected)

	_pause_root = root
	_pause_panel = panel
	_pause_title = title
	_pause_menu = menu


func _on_pause_selected(index: int) -> void:
	if Transition.is_busy():
		return
	SfxManage.play("start")
	match index:
		0:
			_close_pause()
		1:
			_close_pause()
			_restart_match()
		2:
			# 回标题：主菜单自己会起标题曲
			_save_scores()
			_stop_music()
			Transition.change_scene(MAIN_SCENE)
		3:
			_toggle_music_from_pause()
		4:
			_save_scores()
			_stop_music()
			Transition.change_scene(MAIN_SCENE)


## 游戏内音乐开关（原版暂停菜单第 4 项），只动 BGM，不动音效
func _toggle_music_from_pause() -> void:
	Settings.set_music(not Settings.music_enabled)  # 会落盘，重启后保持
	if Settings.music_enabled:
		_start_music()
	else:
		_stop_music()
	# 只换第 4 行文字，别把光标位置重置掉
	var items := _pause_items()
	for i in range(mini(items.size(), _pause_menu.items.size())):
		_pause_menu.items[i] = items[i]
	_pause_menu.queue_redraw()


## 退出前落盘（原版暂停菜单「保存高分并退出」；写盘失败只警告）
func _save_scores() -> void:
	HigScore.save_scores()


## 演示模式：第 6 步右转一次（上→右，拐角 turn_s），之后一路向右。
## 目的只是把「头/身/拐角/尾」四个方向的贴图同时摆出来，方便逐像素比对。
func _turn_demo() -> void:
	_demo_steps += 1
	if _demo_loop != 0:
		# 每 4 步右转（`--demo-loop`）或左转（`--demo-loop-l`）一次，绕方形，
		# 把四个右转 / 四个左转的 45° 转弯头分别过一遍
		if _demo_steps >= 6 and (_demo_steps - 6) % _loop_step == 0:
			var dl := snake.dir
			snake.request_turn(Vector2i(-dl.y, dl.x) * _demo_loop)
	elif _demo_steps == 6:
		var d := snake.dir
		snake.request_turn(Vector2i(-d.y, d.x))


func _step() -> void:
	if _demo:
		_turn_demo()
	elif _hunt:
		_hunt_turn()
	var new_head := snake.advance()
	if _log_input:
		print("[step] head=%s dir=%s len=%d" % [new_head, snake.dir, snake.body.size()])
	if _is_blocked(new_head):
		if _log_input:
			var why := "unknown"
			if new_head.x < 0 or new_head.y < 0 or new_head.x >= cols or new_head.y >= rows:
				why = "out of bounds"
			elif _is_solid(new_head.x, new_head.y):
				why = "solid cell"
			else:
				why = "self collision"
			print("[crash] head=%s why=%s" % [new_head, why])
		_on_crash()
		return

	if items.has(new_head):
		_eat_item(new_head)
		queue_redraw()


## `--demo-hunt`：朝最近的道具贪心走（只求自动化验证道具/字母链路，不是正常玩法）。
## 注意转向是"落在格子上"才生效的（`snake.advance()` 先推进再换向），
## 所以这里不能在 head 上判方向，要在「这一步走完之后站的那格」上判，否则会贴着墙硬撞。
func _hunt_turn() -> void:
	var head := snake.head()
	var next_cell: Vector2i = head + snake.dir
	if _is_blocked(next_cell):
		# 这一步已经躲不掉了（正常玩家会在上一格提前转）
		return
	var target := Vector2i(-1, -1)
	var best := 1 << 30
	for c in items:
		var dist: int = absi(int(c.x) - next_cell.x) + absi(int(c.y) - next_cell.y)
		if dist < best:
			best = dist
			target = c
	var cands: Array[Vector2i] = []
	if target.x >= 0:
		if target.x > next_cell.x:
			cands.append(Vector2i(1, 0))
		elif target.x < next_cell.x:
			cands.append(Vector2i(-1, 0))
		if target.y > next_cell.y:
			cands.append(Vector2i(0, 1))
		elif target.y < next_cell.y:
			cands.append(Vector2i(0, -1))
	cands.append(snake.dir)
	# 兜底：四个方向都试一遍，免得演示蛇一路撞墙（原版玩家也不会这么开）
	cands.append_array([Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)])
	for c in cands:
		if c.x == -snake.dir.x and c.y == -snake.dir.y:
			continue
		if _is_blocked(next_cell + c):
			continue
		snake.request_turn(c)
		return


func _is_blocked(check: Vector2i) -> bool:
	if _is_solid(check.x, check.y):
		return true

	# 撞到自己（跳过头部那一格）
	var body := snake.occupied()
	for i in range(1, body.size()):
		if body[i] == check:
			return true
	return false


## 撞死：原版撞一次就直接「游戏结束」（没有命数），判分后弹出「重新开始 / 退出游戏」
func _on_crash() -> void:
	if GameState.state != GameState.State.PLAYING:
		return
	# 复活之心：还有存货就先续命——回到出生点、身长归 3、分数/等级/buff 全部保留
	if _revive > 0:
		_revive -= 1
		var start := _start_cell()
		_add_pulse(snake.head())
		snake.setup(start, START_DIR, cell, START_LEN)
		_add_pulse(start)
		_accum = 0.0
		_refresh_buff_text()
		SfxManage.play("start")
		_flash_hint("item.hint_revived", [], 2.0)
		queue_redraw()
		return
	GameState.state = GameState.State.GAME_OVER
	_stop_music()
	SfxManage.play("dead")
	# 原版撞死先炸一下：星形爆闪 + 土块飞散（贴图 die_01..04 / dust_01..04）
	_spawn_death_burst(snake.head())
	snake.visible = false
	# 状态类道具随死亡一起清空，重开后不残留加速/催化
	_buffs["appetizer"] = 0.0
	_buffs["catalyst"] = 0.0
	_buffs["activator"] = 0.0
	_buffs["slim"] = 0.0
	_refresh_buff_text()

	# 原版在死亡时就判高分（FUN_80a02ec0 插入排序，返回 >=0 表示进榜位次）
	var rank := HigScore.submit(GameState.score, level_index + 1)
	_set_hint("")
	# 榜页等爆闪演完再出（`_update_hs_delay` 收口），否则面板一盖就看不见爆炸了
	_hs_pending_rank = rank
	_hs_delay = BURST_TO_HS_DELAY
	SfxManage.play("dingoofail")


## 撞死爆闪：4 帧星形 + 若干土块，全部 2 倍放大（和棋盘同一缩放）
func _spawn_death_burst(cell_pos: Vector2i) -> void:
	_burst_pos = board_origin + Vector2(cell_pos.x * cell, cell_pos.y * cell) + Vector2(cell, cell) * 0.5
	_burst_t = 0.0
	_burst_chunks.clear()
	for i in DUST_COUNT:
		var ang := TAU * float(i) / float(DUST_COUNT) + randf_range(-0.35, 0.35)
		_burst_chunks.append({
			"p": _burst_pos,
			"v": Vector2(cos(ang), sin(ang)) * randf_range(34.0, 78.0),
			"frame": i % DUST_FRAMES.size(),
		})
	queue_redraw()


func _update_death_burst(delta: float) -> void:
	if _burst_t < 0.0:
		return
	_burst_t += delta
	var damp: float = maxf(0.0, 1.0 - 2.6 * delta)
	for c in _burst_chunks:
		c["p"] = Vector2(c["p"]) + Vector2(c["v"]) * delta
		c["v"] = (Vector2(c["v"]) * damp) + Vector2(0.0, 150.0) * delta
	if _burst_t > BURST_LIFE:
		_burst_t = -1.0
		_burst_chunks.clear()
	queue_redraw()


func _draw_death_burst() -> void:
	if _burst_t < 0.0:
		return
	var fi := int(_burst_t / BURST_FRAME_TIME)
	if fi < DIE_FRAMES.size():
		var tex: Texture2D = DIE_FRAMES[fi]
		var size: Vector2 = tex.get_size() * 2.0
		draw_texture_rect(tex, Rect2(_burst_pos - size * 0.5, size), false)
	# 土块：后半段开始淡出
	var fade := clampf((BURST_LIFE - _burst_t) / 0.18, 0.0, 1.0)
	if fade <= 0.0:
		return
	var dfi := int(_burst_t / BURST_DUST_TIME)
	for c in _burst_chunks:
		var idx: int = (int(c["frame"]) + dfi) % DUST_FRAMES.size()
		var dtex: Texture2D = DUST_FRAMES[idx]
		var dsize: Vector2 = dtex.get_size() * 2.0
		draw_texture_rect(dtex, Rect2(Vector2(c["p"]) - dsize * 0.5, dsize), false, Color(1, 1, 1, fade))


## 爆闪演完再亮榜页；期间按键不跳过（就 0.42 秒）
func _update_hs_delay(delta: float) -> void:
	if _hs_delay <= 0.0:
		return
	_hs_delay -= delta
	if _hs_delay <= 0.0:
		var rank := _hs_pending_rank
		_hs_pending_rank = -2
		_show_highscore_page(rank)


## 撞死后先亮「高分榜」页（原版实测：先榜后菜单，榜停留约 2 秒，按键可跳过）
func _show_highscore_page(rank: int) -> void:
	_hs_rank = rank
	_hs_timer = HS_DELAY
	_build_highscore_panel()
	_hs_panel.visible = true
	_fill_highscore_panel()
	SfxManage.play("higsc")


## 榜页计时；到点（或按键跳过）就收起来换「游戏结束」菜单
func _update_highscore_page(delta: float) -> void:
	if _hs_timer <= 0.0:
		return
	_hs_timer -= delta
	if _hs_timer <= 0.0:
		_close_highscore_page()


func _close_highscore_page() -> void:
	_hs_timer = 0.0
	if _hs_panel != null:
		_hs_panel.visible = false
	_show_gameover(_hs_rank)


## 榜单面板只在第一次用到时搭出来（纯代码建，避免再动 game.tscn）。
## 版式照原版实机：外面一圈土黄色边框，里面一块墨绿底，顶部「高分榜」金字，下面 5 行
func _build_highscore_panel() -> void:
	if _hs_panel != null:
		return
	var outer := Panel.new()
	outer.name = "HighScorePage"
	outer.position = Vector2(155, 90)
	outer.size = Vector2(380, 300)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var outer_style := StyleBoxFlat.new()
	outer_style.bg_color = Color(0.80, 0.48, 0.20)
	outer_style.border_color = Color(0.45, 0.23, 0.08)
	outer_style.set_border_width_all(4)
	outer.add_theme_stylebox_override("panel", outer_style)
	$HUD/Root.add_child(outer)

	var inner := Panel.new()
	inner.name = "Inner"
	inner.position = Vector2(20, 18)
	inner.size = Vector2(340, 264)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inner_style := StyleBoxFlat.new()
	inner_style.bg_color = Color(0.12, 0.42, 0.42)
	inner_style.border_color = Color(0.38, 0.80, 0.74)
	inner_style.set_border_width_all(2)
	inner.add_theme_stylebox_override("panel", inner_style)
	outer.add_child(inner)
	_hs_panel = outer


func _fill_highscore_panel() -> void:
	# 只重建内层内容，外框留着
	var inner: Panel = _hs_panel.get_node("Inner")
	for child in inner.get_children():
		child.queue_free()

	var title := _hs_label(I18n.t("highscore.title"), 22, Color(0.98, 0.84, 0.33))
	title.position = Vector2(0, 10)
	title.size = Vector2(340, 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(title)

	for i in HigScore.MAX_ENTRIES:
		var top := 46.0 + i * 42.0
		var score: int = HigScore.scores[i]
		var level: int = HigScore.levels[i]
		# 空位在原版是 (0, 1) 这种占位；存档里 -1 会回读成 4294967295，一并按空位显示 0 分 / Map 1
		if score < 0 or score >= 0x7FFFFFFF:
			score = 0
			level = 1
		if level < 1 or level >= 0x7FFFFFFF:
			level = 1
		var is_new: bool = (i == _hs_rank)
		var gold := Color(1.0, 0.88, 0.30) if is_new else Color(0.98, 0.84, 0.33)
		var pale := Color(0.96, 0.96, 0.74)

		var rank_label := _hs_label(_rank_text(i), 20, gold)
		rank_label.position = Vector2(14, top)
		rank_label.size = Vector2(96, 28)
		inner.add_child(rank_label)

		var map_label := _hs_label("%s %d" % [I18n.t("highscore.map"), level], 20, pale)
		map_label.position = Vector2(110, top)
		map_label.size = Vector2(120, 28)
		map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(map_label)

		var score_label := _hs_label("%d" % score, 20, gold)
		score_label.position = Vector2(244, top)
		score_label.size = Vector2(82, 28)
		score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		inner.add_child(score_label)

		# 行下的虚线（原版每行都有一条底色更深的隔线）
		var line := ColorRect.new()
		line.color = Color(0.20, 0.33, 0.33)
		line.position = Vector2(12, top + 34)
		line.size = Vector2(316, 2)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(line)


## 名次文字：英文按原版 1St/2Nd/3Rd/4Th/5Th，中文用「第 N 名」
func _rank_text(index: int) -> String:
	if I18n.current_lang == "zh":
		return "第 %d 名" % (index + 1)
	var suffix := ["St", "Nd", "Rd", "Th", "Th"]
	return "%d %s" % [index + 1, suffix[index]]


func _hs_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## 弹出「游戏结束」面板：美术字标题 + 重新开始 / 退出游戏（进榜时底部提示名次）
func _show_gameover(rank: int) -> void:
	_apply_gameover_lang()
	gameover_menu.set_items([I18n.t("gameover.restart"), I18n.t("gameover.exit")])
	gameover_menu.set_selected(0)
	gameover_panel.visible = true
	if rank >= 0:
		_set_hint("game.new_record", [rank + 1])


## 标题美术字按语言切：中文 4 个汉字并排，英文用 over.png
func _apply_gameover_lang() -> void:
	var zh := I18n.current_lang == "zh"
	gameover_banner_zh.visible = zh
	gameover_banner_en.visible = not zh


## 死亡面板还在屏上时切语言，文案跟着换（不重置选中项）
func _refresh_gameover_texts() -> void:
	if not gameover_panel.visible:
		return
	_apply_gameover_lang()
	var sel: int = gameover_menu.get_selected()
	gameover_menu.set_items([I18n.t("gameover.restart"), I18n.t("gameover.exit")])
	gameover_menu.set_selected(sel)


func _on_gameover_selected(index: int) -> void:
	if Transition.is_busy():
		return
	SfxManage.play("start")
	if index == 0:
		_restart_match()
	else:
		_stop_music()
		Transition.change_scene(MAIN_SCENE)


## 游戏内 BGM：Settings.music_enabled 关掉时整段不播
func _start_music() -> void:
	if not Settings.music_enabled:
		return
	if _music != null:
		if not _music.playing:
			_music.play()
		return
	if not ResourceLoader.exists(GAME_MUSIC):
		return
	var stream: AudioStream = load(GAME_MUSIC)
	if stream == null:
		return
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = -8.0
	add_child(_music)
	_music.finished.connect(_loop_music)
	_music.play()
	if _log_input:
		print("[music] gamemusic %.1fs playing=%s" % [_music.stream.get_length(), _music.playing])


## 原版 gamemusic 是短循环，播完接回去（只在还在玩的时候）
func _loop_music() -> void:
	if _music != null and Settings.music_enabled and GameState.state == GameState.State.PLAYING:
		_music.play()


func _stop_music() -> void:
	if _music != null:
		_music.stop()


## 左格显示「场景 N」，右格显示「分数 N」——原版状态条就只有这两项，不显示命数
func _refresh_hud() -> void:
	stage_label.text = I18n.t("hud.level", [level_index + 1])
	score_label.text = I18n.t("hud.score", [GameState.score])


func _on_score_changed(_value: int) -> void:
	_refresh_hud()


func _draw() -> void:
	_draw_hud_bar()
	_draw_board()
	_draw_decor()
	_draw_solid_cells()
	_draw_items()
	_draw_pulses()
	# 爆闪画在最上层（蛇已经隐藏，爆闪就是这一刻的主角）
	_draw_death_burst()


## 棋盘上方那条青蓝描边的深色状态条，给 HUD 文字当底
func _draw_hud_bar() -> void:
	var board := _board_rect()
	var bar := Rect2(board.position.x + 16.0, board.position.y - 58.0,
			board.size.x - 32.0, 32.0)
	draw_rect(bar, COLOR_HUD_BG)
	draw_rect(bar, COLOR_HUD_EDGE, false, 2.0)
	# 内圈高光，模仿 ui.png 的双层描边
	draw_rect(Rect2(bar.position + Vector2(4, 4), bar.size - Vector2(8, 8)),
			Color(COLOR_HUD_EDGE, 0.28), false, 1.0)


func _board_rect() -> Rect2:
	# 外框矩形：可玩格子区 + 左右各 SIDE_PAD 的草地
	return Rect2(board_origin - Vector2(SIDE_PAD, 0.0),
			Vector2(cols * cell + SIDE_PAD * 2.0, rows * cell))


## 棋盘：木框 + 土黄地面 + 边缘草齿
## 原版框是"薄上左 / 厚下右"的斜角木框：上左只有 3–4px 高光，
## 下右是一整条 8px 周期的横纹带（草齿→高光→木身带竖槽→最暗→天空投影）
func _draw_board() -> void:
	var board := _board_rect()
	var ground := Rect2(board.position + Vector2(FRAME_LT, FRAME_LT),
			board.size - Vector2(FRAME_LT + FRAME_R, FRAME_LT + FRAME_B))

	# 天空投影（原版底边那圈蓝色阴影）
	draw_rect(Rect2(board.position + Vector2(2, 4), board.size), COLOR_SKY_SHADOW)

	# 木框底色
	draw_rect(board, COLOR_FRAME_MID)
	# 上/左细边：2px 高光 + 1px 深描边
	draw_rect(Rect2(board.position, Vector2(board.size.x, FRAME_LT)), COLOR_FRAME_HI)
	draw_rect(Rect2(board.position, Vector2(FRAME_LT, board.size.y)), COLOR_FRAME_HI)
	draw_rect(Rect2(board.position, Vector2(board.size.x, 1)), COLOR_FRAME_DARK)
	draw_rect(Rect2(board.position, Vector2(1, board.size.y)), COLOR_FRAME_DARK)

	# 地面
	draw_rect(ground, COLOR_GROUND)

	# 地面边缘的草齿（原版 8px 一个、4px 宽的小方块）
	var tooth := 8.0
	var gx := ground.position.x
	while gx < ground.end.x:
		var w := minf(tooth * 0.5, ground.end.x - gx)
		draw_rect(Rect2(gx, ground.position.y, w, 3), COLOR_GROUND_EDGE)
		draw_rect(Rect2(gx, ground.end.y - 4, w, 4), COLOR_GROUND_EDGE)
		gx += tooth
	var gy := ground.position.y
	while gy < ground.end.y:
		var h := minf(tooth * 0.5, ground.end.y - gy)
		draw_rect(Rect2(ground.position.x, gy, 3, h), COLOR_GROUND_EDGE)
		draw_rect(Rect2(ground.end.x - 4, gy, 4, h), COLOR_GROUND_EDGE)
		gy += tooth

	# 下边框：草齿条 → 高光 → 木身(带 2px 竖槽) → 最深 → 天空
	var by := ground.end.y
	draw_rect(Rect2(board.position.x, by, board.size.x, 3), COLOR_FRAME_HI)
	draw_rect(Rect2(board.position.x, by + 3, board.size.x, 4), COLOR_FRAME_MID)
	var gx2 := ground.position.x
	while gx2 < ground.end.x:
		draw_rect(Rect2(gx2, by + 3, 2, 4), COLOR_FRAME_DEEP)
		gx2 += 8
	draw_rect(Rect2(board.position.x, board.end.y - 5, board.size.x, 5), COLOR_FRAME_DARK)

	# 右边框：窄一点，2px 高光 + 4px 齿状木身 + 1px 最深（原版右边只有 6–7px）
	var bx := ground.end.x
	draw_rect(Rect2(bx, ground.position.y, 2, ground.size.y), COLOR_FRAME_HI)
	draw_rect(Rect2(bx + 2, ground.position.y, 4, ground.size.y), COLOR_FRAME_MID)
	var gy2 := ground.position.y
	while gy2 < ground.end.y - 2:
		draw_rect(Rect2(bx + 2, gy2, 4, 2), COLOR_FRAME_DEEP)
		gy2 += 4
	draw_rect(Rect2(board.end.x - 1, board.position.y, 1, board.size.y), COLOR_FRAME_DARK)

	# 最外描边
	draw_rect(board, COLOR_FRAME_DARK, false, 1)


func _draw_decor() -> void:
	for mark in decor:
		draw_texture_rect(mark["tex"], mark["rect"], false)


## 实心块默认不画（原版这些格子"实心但完全画不出来"，见 docs/code-notes.md），
## 按 F1 / `--show-walls` 可以画出来看布局，方便判断哪一步会撞死。
## 画法用木框同款配色做砖块，端帽（CAP_L/CAP_R）收边，免得整条看起来像一块长板。
func _draw_solid_cells() -> void:
	if not _show_walls:
		return
	for y in range(1, rows - 1):
		for x in range(1, cols - 1):
			if not _is_solid(x, y):
				continue
			var value := int(grid[y][x])
			var p := board_origin + Vector2(x * cell, y * cell)
			var r := Rect2(p, Vector2(cell, cell))
			# 端帽往里收 2px，做出一段"有头有尾"的感觉
			if value == MapData.Cell.CAP_L:
				r.position.x += 2.0
				r.size.x -= 2.0
			elif value == MapData.Cell.CAP_R:
				r.size.x -= 2.0
			draw_rect(r, COLOR_FRAME_MID)
			# 一段墙整体是一块：只在"段"的左右两端收边，格与格之间只留 1px 暗缝
			var left_open := not _is_solid(x - 1, y)
			var right_open := not _is_solid(x + 1, y)
			# 砖缝：一道横缝 + 上下错开的两道竖缝（上排缝在 1/2，下排缝在 1/4、3/4）
			var mid_y := r.position.y + floorf(r.size.y * 0.5)
			draw_rect(Rect2(r.position.x, mid_y, r.size.x, 1), COLOR_FRAME_DEEP)
			var q := r.size.x * 0.25
			draw_rect(Rect2(r.position.x + q, r.position.y + 2, 1, mid_y - r.position.y - 2), COLOR_FRAME_DEEP)
			draw_rect(Rect2(r.position.x + q * 3, r.position.y + 2, 1, mid_y - r.position.y - 2), COLOR_FRAME_DEEP)
			draw_rect(Rect2(r.position.x + r.size.x * 0.5, mid_y + 1, 1, r.end.y - mid_y - 3), COLOR_FRAME_DEEP)
			# 立体：整段的上沿高光 / 下沿暗边，两端各自收口
			draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), COLOR_FRAME_HI)
			draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), COLOR_FRAME_DARK)
			if left_open:
				draw_rect(Rect2(r.position, Vector2(2, r.size.y)), COLOR_FRAME_HI)
			else:
				draw_rect(Rect2(r.position, Vector2(1, r.size.y)), COLOR_FRAME_DEEP)
			if right_open:
				draw_rect(Rect2(r.end.x - 2, r.position.y, 2, r.size.y), COLOR_FRAME_DARK)
			# 顶端再压一条 1px 深描边，免得和地面糊在一起
			draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), COLOR_FRAME_DARK)


func _draw_items() -> void:
	for cell_pos in items:
		var entry: Dictionary = items[cell_pos]
		var kind := int(entry["kind"])
		var center: Vector2 = board_origin + Vector2(cell_pos.x * cell, cell_pos.y * cell) + Vector2(cell, cell) * 0.5
		# 快消失时闪一下（原版每个道具带倒计时，到点自己撤）
		var alpha := 1.0
		var ttl := float(entry["ttl"])
		if ttl > 0.0 and ttl < ITEM_BLINK and int((_anim + float(entry["phase"])) * 5.0) % 2 == 0:
			alpha = 0.4
		if kind == ItemDefs.Kind.LETTER:
			_draw_letter(center, int(entry["letter"]), alpha)
			continue
		var frames: Array = ItemDefs.def(kind).get("frames", [])
		if frames.is_empty():
			continue
		var frame := int((_anim + float(entry["phase"])) * ANIM_FPS)
		var tex: Texture2D = frames[frame % frames.size()]
		var size: Vector2 = tex.get_size() * 2.0
		draw_texture_rect(tex, Rect2(center - size * 0.5, size), false, Color(1, 1, 1, alpha))


## 字母格：原版 DINGOO 字母是字模直接画在棋盘上的（导出包里 letter_* 是 DINGOO 长条美术字，
## 不是单字母瓦片），这里用工程字体画一个带描边的字母格，保证一眼能认出是"该吃哪个字母"
func _draw_letter(center: Vector2, idx: int, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var letter: String = LETTERS[clampi(idx, 0, LETTERS.size() - 1)]
	var half := Vector2(cell, cell) * 0.5
	var box := Rect2(center - half, Vector2(cell, cell))
	draw_rect(box, Color(0.16, 0.08, 0.02, 0.62 * alpha))
	draw_rect(box, Color(1.0, 0.86, 0.25, 0.9 * alpha), false, 1.0)
	var fs := int(cell * 1.1)
	var text_w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var baseline := center + Vector2(-text_w * 0.5, fs * 0.36)
	draw_string(font, baseline, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.35, 0.16, 0.0, alpha))
	draw_string(font, baseline - Vector2(1, 1), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.93, 0.35, alpha))
