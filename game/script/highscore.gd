extends Control

## 高分榜页（对应原版 MainUI 第 8 页：播 higsc 音效 + 5 条记录）
##
## 数据来自 HigScore 单例（读写 user://HigScore.bin，布局沿用原版两列结构）。
## 记录为空时显示一行提示，不留假数据。
## 键盘：Esc 或 B 回标题页。

const MAIN_SCENE := "res://scene/main.tscn"
const COL_RANK := 0
const COL_SCORE := 1
const COL_LEVEL := 2

@onready var title_label: Label = $Center/Panel/Title
@onready var grid: GridContainer = $Center/Panel/Grid
@onready var empty_label: Label = $Center/Panel/Empty
@onready var hint_label: Label = $Center/Panel/Hint


func _ready() -> void:
	I18n.language_changed.connect(_on_language_changed)
	_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ESCAPE or key == KEY_B:
			_go_back()
			get_viewport().set_input_as_handled()


func _on_language_changed(_lang: String) -> void:
	_rebuild()


func _go_back() -> void:
	if Transition.is_busy():
		return
	Transition.change_scene(MAIN_SCENE)


func _rebuild() -> void:
	title_label.text = I18n.t("highscore.title")
	hint_label.text = I18n.t("highscore.back")
	empty_label.visible = not HigScore.has_entries()
	empty_label.text = I18n.t("highscore.none") if not HigScore.has_entries() else ""

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	_add_cell(I18n.t("highscore.col_rank"), 0, Color(0.55, 0.62, 0.58), 15)
	_add_cell(I18n.t("highscore.col_score"), 1, Color(0.55, 0.62, 0.58), 15)
	_add_cell(I18n.t("highscore.col_level"), 2, Color(0.55, 0.62, 0.58), 15)

	for i in HigScore.MAX_ENTRIES:
		var score: int = HigScore.scores[i]
		var level: int = HigScore.levels[i]
		var is_new: bool = (i == HigScore.last_rank)

		if score == HigScore.EMPTY:
			_add_cell("%d" % (i + 1), 0, Color(0.38, 0.45, 0.42), 18)
			_add_cell(I18n.t("highscore.empty"), 1, Color(0.32, 0.38, 0.35), 18)
			_add_cell(I18n.t("highscore.empty"), 2, Color(0.32, 0.38, 0.35), 18)
		else:
			var color := Color(0.86, 0.7, 0.34) if is_new else Color(0.86, 0.92, 0.86)
			var rank_text := "%d" % (i + 1)
			if is_new:
				rank_text = "%d %s" % [i + 1, I18n.t("highscore.new_record")]
			_add_cell(rank_text, 0, color, 18)
			_add_cell("%d" % score, 1, color, 18)
			_add_cell("%d" % level, 2, color, 18)


func _add_cell(text: String, column: int, color: Color, font_size: int) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	if column == COL_SCORE:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.custom_minimum_size = Vector2(96, 0)
	elif column == COL_RANK:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.custom_minimum_size = Vector2(110, 0)
	else:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size = Vector2(70, 0)
	grid.add_child(label)
