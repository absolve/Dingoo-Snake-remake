extends Control

## 开场序列：复刻原版 MainUI 的第 0 / 1 / 2 三页（点「开始游戏」后先播这个，再进游戏）
##
## 原版行为（反编译依据见 docs/code-notes.md 第 12 节）：
##   · 每页维护一个计数器，从 8 递减到 <1 就切下一页，切完把计数器重置成 8；
##   · 同时调 FUN_80a2f238(fade, 1, 8, 0) 重新配置 8 帧的淡变，所以每页都是「先黑、8 帧淡入」；
##   · 第 3 页（index 2）的绘制函数 ui2_draw 画的是 param_1[4]，也就是 ui_init 里 load 的 logo3.s3dtex。
##
## 于是原版整段约 24 帧（8×3），60fps 下 0.4 秒，厂标几乎一闪而过；
## 重制版保留「每页 8 帧淡变」的节奏，但每页再多停 HOLD_FRAMES 帧，三页约 1 秒。
## 三页依次是：
##   0  dingoo.png     —— © 2008 Dingoo Games 版权行
##   1  dingoo02.png   —— DINGOO 字标
##   2  logo3.png      —— DINGOO GAMES 爪印 + 字标
## 播完直接切 game.tscn（由 Transition 负责全黑停 8 帧 + 淡入 8 帧）。
##
## 前两页的贴图对象（param_1[2] / param_1[3]，偏移 +0x08 / +0x0C）在 ui_init 里没有加载点，
## 是引擎启动阶段塞进去的，素材归属未 100% 确认；这里按「版权行 → 字标 → 完整厂标」的品牌顺序排。

const PAGES := [
	{"path": "res://assets/sprite/dingoo.png", "scale": 2},
	{"path": "res://assets/sprite/dingoo02.png", "scale": 2},
	{"path": "res://assets/sprite/logo3.png", "scale": 2},
]
## 原版是 8 帧淡变一档；这里保留 8 帧淡入，再停 12 帧让画面看得清
const FADE_FRAMES := 8
const HOLD_FRAMES := 12
const GAME_SCENE := "res://scene/game.tscn"

var _page := 0
var _phase_frame := 0
var _finished := false

@onready var art: TextureRect = $Center/Art
@onready var black: ColorRect = $Black


func _ready() -> void:
	_show_page(0)


func _process(_delta: float) -> void:
	if _finished:
		return

	_phase_frame += 1
	# 每页进来先用黑幕盖住，8 帧里淡出黑幕 —— 对应原版每页重配 8 帧淡变；
	# 之后停 HOLD_FRAMES 帧让厂标看得清（原版同样帧数下几乎是一闪而过）
	if _phase_frame <= FADE_FRAMES:
		black.modulate.a = maxf(1.0 - float(_phase_frame) / float(FADE_FRAMES), 0.0)
	else:
		black.modulate.a = 0.0

	if _phase_frame >= FADE_FRAMES + HOLD_FRAMES:
		_phase_frame = 0
		_page += 1
		if _page >= PAGES.size():
			_finish()
		else:
			_show_page(_page)


func _show_page(index: int) -> void:
	var page: Dictionary = PAGES[index]
	var tex: Texture2D = load(String(page.get("path", "")))
	if tex == null:
		push_warning("intro: 贴图缺失 %s" % page.get("path", ""))
		return
	var scale_factor := int(page.get("scale", 1))
	art.texture = tex
	art.custom_minimum_size = Vector2(tex.get_width() * scale_factor, tex.get_height() * scale_factor)
	black.modulate.a = 1.0


func _finish() -> void:
	if _finished:
		return
	_finished = true
	set_process(false)
	black.modulate.a = 1.0
	Transition.change_scene(GAME_SCENE)
