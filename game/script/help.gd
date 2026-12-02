extends Control

## 「帮助」页：原版是 7 张说明图逐页翻（对应 help_dis01..07.png）
##
## 图按 2 倍整数放大贴到 640×480 里；英文版只有 01–05，缺的页回退到中文图。

const MAIN_SCENE := "res://scene/main.tscn"
const PAGE_COUNT := 7      # 中文版 7 页
const PAGE_SCALE := 2
const PAGE_FMT := "res://assets/sprite/help_dis%02d.png"
const EN_PAGE_FMT := "res://assets/sprite/en/help_dis%02d.png"
const EN_PAGE_COUNT := 5   # 英文包只做了 5 页说明图

@onready var page_rect: TextureRect = $Page
@onready var counter_label: Label = $Counter
@onready var hint_label: Label = $Hint

var _page := 0


func _ready() -> void:
	I18n.language_changed.connect(_on_language_changed)
	hint_label.text = I18n.t("help.hint")
	_show_page(0, false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_UP or key == KEY_LEFT:
			_show_page(_page - 1)
			get_viewport().set_input_as_handled()
		elif key == KEY_DOWN or key == KEY_RIGHT or key == KEY_SPACE or key == KEY_ENTER:
			_show_page(_page + 1)
			get_viewport().set_input_as_handled()
		elif key == KEY_B or key == KEY_ESCAPE:
			if Transition.is_busy():
				return
			SfxManage.play("feed_02")
			Transition.change_scene(MAIN_SCENE)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_show_page(_page + 1)
		get_viewport().set_input_as_handled()


func _on_language_changed(_lang: String) -> void:
	hint_label.text = I18n.t("help.hint")
	# 两语言页数不同，切语言后从第 1 页重新摆
	_show_page(0, false)


func _page_count() -> int:
	return EN_PAGE_COUNT if I18n.current_lang == "en" else PAGE_COUNT


func _page_path(index: int) -> String:
	var n := index + 1
	if I18n.current_lang == "en":
		var en_path := EN_PAGE_FMT % n
		if ResourceLoader.exists(en_path):
			return en_path
	return PAGE_FMT % n


func _show_page(index: int, with_sound: bool = true) -> void:
	_page = wrapi(index, 0, _page_count())
	var tex: Texture2D = load(_page_path(_page))
	if tex == null:
		page_rect.texture = null
		return
	page_rect.texture = tex
	var draw_size := Vector2(tex.get_width() * PAGE_SCALE, tex.get_height() * PAGE_SCALE)
	page_rect.size = draw_size
	var view := get_viewport_rect().size
	var pos := Vector2(floor((view.x - draw_size.x) * 0.5), floor((view.y - draw_size.y) * 0.5))
	if pos.y < 0.0:
		pos.y = 0.0
	page_rect.position = pos
	counter_label.text = "%d / %d" % [_page + 1, _page_count()]
	if with_sound and Settings.sfx_enabled:
		SfxManage.play("feed_01")
