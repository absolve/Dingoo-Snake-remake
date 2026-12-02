extends Control

## 选关页（原版「开始游戏」后的 Map 1–5 列表）
##
## 版式跟主菜单一致：同一张滚动水印背景 + 标题图 + 单列列表 + 底部版权。
## 确认后把关卡号写进 GameState.level_index 再进游戏。

const MAIN_SCENE := "res://scene/main.tscn"
const GAME_SCENE := "res://scene/game.tscn"
const LEVEL_COUNT := 5
const TITLE_TOP := 76.0

@onready var title_rect: TextureRect = $Title
@onready var menu: Control = $Menu
@onready var credit_label: Label = $Credit
@onready var hint_label: Label = $Hint


func _ready() -> void:
	I18n.language_changed.connect(_on_language_changed)
	UiUtil.apply_title(title_rect, get_viewport_rect().size.x, TITLE_TOP)
	_apply_texts()
	# 先摆好选中项再接信号，进页面不会先响一声
	menu.set_selected(GameState.level_index)
	menu.activated.connect(_on_activated)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_B or key == KEY_ESCAPE:
			if Transition.is_busy():
				return
			Transition.change_scene(MAIN_SCENE)
			get_viewport().set_input_as_handled()


func _apply_texts() -> void:
	var list: Array = []
	for i in range(LEVEL_COUNT):
		list.append(I18n.t("select.level", [i + 1]))
	menu.set_items(list)
	credit_label.text = I18n.t("footer.copyright")
	hint_label.text = I18n.t("select.hint")


func _on_language_changed(_lang: String) -> void:
	UiUtil.apply_title(title_rect, get_viewport_rect().size.x, TITLE_TOP)
	_apply_texts()


func _on_activated(index: int) -> void:
	if Transition.is_busy():
		return
	GameState.level_index = clampi(index, 0, LEVEL_COUNT - 1)
	SfxManage.play("start")
	Transition.change_scene(GAME_SCENE)
