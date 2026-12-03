extends Node2D

## 游戏内背景：蓝天 + 缓慢左移的云 + 左右藤蔓边框
# 对应原版的三层背景（`scene_update` 里每层横向偏移 +1、越界回卷），
# 这里简化成「天空一块 + 云若干 + 藤蔓两条」。
# 尺寸按原版 320×240 量好后 2 倍放大到 640×480，贴图仍是像素原尺寸 ×2。

const SKY := Color("#18a6ff")
const SKY_SHADOW := Color("#2b7ab5")
const SCALE := 2

const VINE_TEX := preload("res://assets/sprite/beijin.png")
const CLOUD_TEX := preload("res://assets/sprite/yun.png")

## 云朵初始位置，单位是原版 320×240 坐标
const CLOUDS: Array[Vector2] = [
	Vector2(246, 4),
	Vector2(150, 16),
	Vector2(18, 34),
	Vector2(-30, 118),
	Vector2(232, 122),
	# 原版这朵在 (96,176)，底边会从棋盘下沿探出一条 2px 白边，往上挪两格让它藏进棋盘后面
	Vector2(96, 158),
]

const CLOUD_SPEED := 9.0
const CLOUD_SCALE := 1.0

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), SKY)

	var cloud_size := CLOUD_TEX.get_size() * SCALE * CLOUD_SCALE
	var wrap := view.x + cloud_size.x
	for base in CLOUDS:
		var x := fmod(base.x * SCALE - _time * CLOUD_SPEED, wrap)
		if x < -cloud_size.x:
			x += wrap
		draw_texture_rect(CLOUD_TEX, Rect2(Vector2(x, base.y * SCALE), cloud_size), false)

	var vine_size := VINE_TEX.get_size() * SCALE
	draw_texture_rect(VINE_TEX, Rect2(Vector2.ZERO, vine_size), false)

	# 右侧藤蔓水平镜像
	draw_set_transform(Vector2(view.x, 0), 0.0, Vector2(-1, 1))
	draw_texture_rect(VINE_TEX, Rect2(Vector2.ZERO, vine_size), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
