extends Control

## 「关于」页：原版整屏只有一行「深圳华芯飞科技」，按任意键返回主菜单
##
## 这行字是公司名，原版英文包里也照样是中文（不随语言变），所以这里写死，
## 不走 I18n；只有底部的返回提示跟着语言走。

const MAIN_SCENE := "res://scene/main.tscn"
const COMPANY := "深圳华芯飞科技"

@onready var company_label: Label = $Company
@onready var hint_label: Label = $Hint


func _ready() -> void:
	I18n.language_changed.connect(_on_language_changed)
	_apply_texts()


func _apply_texts() -> void:
	company_label.text = COMPANY
	hint_label.text = I18n.t("about.hint")


func _on_language_changed(_lang: String) -> void:
	_apply_texts()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if Transition.is_busy():
			return
		Transition.change_scene(MAIN_SCENE)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if Transition.is_busy():
			return
		Transition.change_scene(MAIN_SCENE)
		get_viewport().set_input_as_handled()
