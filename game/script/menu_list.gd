extends Control

## 单列滚动菜单（复刻原版主菜单的列表行为）
##
## 特点：同时只显示 rows_visible 行（原版是 3 行），选中项套一个绿色圆角框，
## 上下各有一个三角箭头提示「上面/下面还有」。上下键改变选中，确认键发 activated。
##
## 用法：把 items 塞进来，接 activated / selection_changed 信号。
## 这个控件自己吃 ui_up / ui_down / confirm / ui_accept，页面脚本不用再处理方向键。

signal activated(index: int)
signal selection_changed(index: int)

const COLOR_TEXT := Color8(231, 227, 82)
const COLOR_FRAME := Color8(115, 211, 82)
const COLOR_ARROW := Color8(66, 142, 148)

@export var rows_visible := 3
@export var row_height := 38.0
@export var font_size := 22
@export var frame_padding := 24.0
@export var frame_height := 32.0
@export var arrow_size := Vector2(18.0, 9.0)
@export var show_arrows := true
## 选关页那种「Map」青色 + 数字黄色的双色文字：填了前缀就按前缀切段上色
@export var prefix_text := ""
## 选中框动画：换项时框从旧行滑到新行，外加一点点呼吸亮度；关掉就是原版那种硬跳
@export var frame_anim := true
@export var slide_speed := 22.0
@export var pulse_speed := 1.2
@export_range(0.0, 1.0) var pulse_depth := 0.25

var items: Array = []
var selected := 0
var window_start := 0

var _font: Font
var _frame_box: StyleBoxFlat
var _frame_rect := Rect2()
var _frame_ready := false
var _pulse := 0.0


func _ready() -> void:
	_font = load("res://font/ui_theme.tres").default_font
	_frame_box = StyleBoxFlat.new()
	_frame_box.bg_color = Color(0, 0, 0, 0)
	_frame_box.border_color = COLOR_FRAME
	_frame_box.set_border_width_all(2)
	_frame_box.set_corner_radius_all(8)
	_frame_box.anti_aliasing = false
	_ensure_window()
	if frame_anim:
		# 进场：整块列表从透明淡入，避免一转场就「啪」地出现
		modulate = Color(1, 1, 1, 0)
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE)


func set_items(list: Array) -> void:
	items = list.duplicate()
	var changed := selected != _clamp_index(selected)
	selected = _clamp_index(selected)
	_ensure_window()
	# 文案变了框的宽度也会变，直接重摆，不做滑动
	_frame_ready = false
	queue_redraw()
	if changed:
		selection_changed.emit(selected)


func set_selected(index: int) -> void:
	selected = _clamp_index(index)
	_ensure_window()
	queue_redraw()
	selection_changed.emit(selected)


func get_selected() -> int:
	return selected


func _clamp_index(index: int) -> int:
	if items.is_empty():
		return 0
	return clampi(index, 0, items.size() - 1)


func _ensure_window() -> void:
	var max_start: int = maxi(0, items.size() - rows_visible)
	window_start = clampi(selected - (rows_visible - 1) / 2, 0, max_start)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or items.is_empty():
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_UP or key == KEY_W:
		_move(-1)
		get_viewport().set_input_as_handled()
	elif key == KEY_DOWN or key == KEY_S:
		_move(1)
		get_viewport().set_input_as_handled()
	elif key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER:
		activated.emit(selected)
		get_viewport().set_input_as_handled()


func _move(delta: int) -> void:
	if items.size() < 2:
		return
	# 原版是循环列表：到头继续按会绕回去
	selected = (selected + delta + items.size()) % items.size()
	_ensure_window()
	queue_redraw()
	selection_changed.emit(selected)


func _draw() -> void:
	if items.is_empty():
		return
	var rows: int = mini(rows_visible, items.size())
	var total_h: float = rows * row_height
	var top: float = (size.y - total_h) * 0.5
	var center_x: float = size.x * 0.5

	# 选框先画，免得盖住文字笔画
	if _frame_ready:
		draw_style_box(_frame_box, _frame_rect)

	for row in range(rows):
		var index: int = window_start + row
		if index >= items.size():
			break
		var text := String(items[index])
		var y: float = top + row * row_height + row_height * 0.5
		var text_size: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var left: float = center_x - text_size.x * 0.5
		var baseline := Vector2(left, y + font_size * 0.34)
		var prefix := String(prefix_text)
		if not prefix.is_empty() and text.begins_with(prefix):
			var prefix_size: Vector2 = _font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			draw_string(_font, baseline, prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_ARROW)
			draw_string(_font, baseline + Vector2(prefix_size.x, 0.0), text.substr(prefix.length()),
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_TEXT)
		else:
			draw_string(_font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_TEXT)

	# 原版是循环列表：上下箭头表示「还能上下翻」，三项以上两头都画
	if show_arrows and items.size() > rows_visible:
		_draw_arrow(Vector2(center_x, top - row_height * 0.5), true)
		_draw_arrow(Vector2(center_x, top + total_h + row_height * 0.5), false)


func _process(delta: float) -> void:
	if items.is_empty() or not is_visible_in_tree():
		return
	var target := _target_frame()
	if not _frame_ready:
		_frame_rect = target
		_frame_ready = true
		queue_redraw()
		return
	if not frame_anim:
		_frame_rect = target
		return
	# 换项时框从旧行滑到新行，再叠一层很轻的呼吸亮度
	var k: float = 1.0 - exp(-slide_speed * delta)
	_frame_rect.position += (target.position - _frame_rect.position) * k
	_frame_rect.size += (target.size - _frame_rect.size) * k
	_pulse += delta
	var a: float = 1.0 - pulse_depth * (0.5 + 0.5 * sin(_pulse * TAU * pulse_speed))
	_frame_box.border_color = Color(COLOR_FRAME.r, COLOR_FRAME.g, COLOR_FRAME.b, a)
	queue_redraw()


## 选中项现在应该在的位置和大小（文字宽度决定框宽）
func _target_frame() -> Rect2:
	var rows: int = mini(rows_visible, items.size())
	var total_h: float = rows * row_height
	var top: float = (size.y - total_h) * 0.5
	var center_x: float = size.x * 0.5
	var row: int = selected - window_start
	var target_text := String(items[selected])
	var text_size: Vector2 = _font.get_string_size(target_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var box_w: float = text_size.x + frame_padding * 2.0
	var center_y: float = top + row * row_height + row_height * 0.5
	return Rect2(
		Vector2(center_x - box_w * 0.5, center_y - frame_height * 0.5),
		Vector2(box_w, frame_height))


func _draw_arrow(center: Vector2, up: bool) -> void:
	var half := arrow_size * 0.5
	var points: PackedVector2Array
	if up:
		points = PackedVector2Array([
			center + Vector2(0, -half.y),
			center + Vector2(half.x, half.y),
			center + Vector2(-half.x, half.y),
		])
	else:
		points = PackedVector2Array([
			center + Vector2(-half.x, -half.y),
			center + Vector2(half.x, -half.y),
			center + Vector2(0, half.y),
		])
	draw_colored_polygon(points, COLOR_ARROW)
