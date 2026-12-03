extends Control

## 「关于」页：整屏一行公司名 + 底部返回提示，两者都跟随 `I18n` 当前语言。
##
## 原版这一页是中文一行「深圳华芯飞科技」，重制版按语言分别给出中英文文案，
## 避免同一页出现中文公司名 + 英文提示的混排。

const MAIN_SCENE := "res://scene/main.tscn"

@onready var company_label: Label = $Company
@onready var hint_label: Label = $Hint


func _ready() -> void:
	I18n.language_changed.connect(_on_language_changed)
	_apply_texts()


func _apply_texts() -> void:
	company_label.text = I18n.t("about.company")
	hint_label.text = I18n.t("about.hint")


func _on_language_changed(_lang: String) -> void:
	_apply_texts()


func _input(event: InputEvent) -> void:
	if Transition.is_busy():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		Transition.change_scene(MAIN_SCENE)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		Transition.change_scene(MAIN_SCENE)
		get_viewport().set_input_as_handled()
