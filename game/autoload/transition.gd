extends CanvasLayer

## 场景切换的淡入淡出（对应原版 MainUI 0/1/2 三页的转场节奏）
##
## 原版三个转场页（ui0/ui1/ui2）结构完全一样：计数器初始 8，每帧减一，
## 减到 <1 时切到下一页、计数器重置成 8，并调 FUN_80a2f238(fade, 0, 8, 0) 重启一次淡变。
## 也就是说每段转场是 8 帧（60fps 下约 0.13 秒），三段连起来不到半秒。
##
## 重制版按同样节奏走：淡出 8 帧 → 全黑停 8 帧 → 换场景 → 淡入 8 帧。
## 全黑那 8 帧对应原版中间那一页，这样切场景时不会看到上一帧残留。
##
## 用法（不要 await，切换过程中调用方自己会被释放）：
##   Transition.change_scene("res://scene/game.tscn")
##   if Transition.is_busy(): return   # 防连点

const FRAMES_PER_STAGE := 8
const FRAME_TIME := 1.0 / 60.0

var _rect: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 1)
	_rect.modulate = Color(1, 1, 1, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func is_busy() -> bool:
	return _busy


## 单段时长（8 帧）
func stage_time() -> float:
	return FRAMES_PER_STAGE * FRAME_TIME


func fade_out() -> void:
	await _set_alpha(1.0)


func fade_in() -> void:
	await _set_alpha(0.0)


func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true

	await _set_alpha(1.0)
	# 全黑停留一段，对应原版中间的转场页
	await get_tree().create_timer(stage_time()).timeout

	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await _set_alpha(0.0)

	_busy = false


## 过渡期间挡住鼠标，避免玩家在黑屏时点到按钮
func _set_alpha(target: float) -> void:
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_rect, "modulate:a", target, stage_time()).set_trans(Tween.TRANS_SINE)
	await tween.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
