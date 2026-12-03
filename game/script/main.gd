extends Control

## 欢迎界面（复刻原版主菜单）
##
## 版式（参照 320×240 实机，全部按 2 倍放到 640×480）：
##   Bg      —— 紫蓝底 + 斜向滚动的 DINGOO 水印（shaders/dingoo_bg.gdshader）
##   Title   —— titel.png（英文切 en/titel.png），2 倍整数放大，顶部居中
##   Menu    —— 单列 3 行滚动列表，选中项绿色圆角框，上下三角箭头
##   Credit  —— 底部居中 © 2008 Dingoo Games
##
## 菜单顺序照原版：退出游戏 → 开始游戏 → 关于 → 帮助 → 声音 → 排行榜（循环滚动）。
## 原版没有「语言」项，这里保留 L 键切换中英文（原作者是分语言包发的，重制版合成一个包）。

const INTRO_SCENE := "res://scene/intro.tscn"
const SELECT_SCENE := "res://scene/select.tscn"
const ABOUT_SCENE := "res://scene/about.tscn"
const HELP_SCENE := "res://scene/help.tscn"
const HIGHSCORE_SCENE := "res://scene/highscore.tscn"
const TITLE_MUSIC := "res://assets/sound/titelmusic.wav"

## 标题美术由 UiUtil 统一处理：按语言换图 + 2 倍整数放大
const TITLE_TOP := 76.0

## 菜单项：id 用来决定按下后干什么，文案走 I18n
const ITEM_IDS := ["exit", "start", "about", "help", "sound", "ranking"]

@onready var title_rect: TextureRect = $Title
@onready var menu: Control = $Menu
@onready var credit_label: Label = $Credit
@onready var hint_label: Label = $Hint

var _music: AudioStreamPlayer = null


func _ready() -> void:
	I18n.language_changed.connect(_on_language_changed)
	_apply_texts()
	# 原版默认停在「开始游戏」上（先摆好选中项再接信号，避免开机就响一声选择音）
	menu.set_selected(ITEM_IDS.find("start"))
	menu.activated.connect(_on_menu_activated)
	menu.selection_changed.connect(_on_menu_selection_changed)
	_setup_title_music()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_L:
			I18n.toggle_lang()
			get_viewport().set_input_as_handled()
		elif key == KEY_ESCAPE:
			get_tree().quit()
			get_viewport().set_input_as_handled()


func _apply_texts() -> void:
	_apply_title_art()
	menu.set_items(_build_items())
	credit_label.text = I18n.t("footer.copyright")
	hint_label.text = I18n.t("menu.hint")


func _build_items() -> Array:
	var list: Array = []
	for id in ITEM_IDS:
		match id:
			"sound":
				list.append(I18n.t("menu.sound_on" if Settings.sfx_enabled else "menu.sound_off"))
			_:
				list.append(I18n.t("menu." + String(id)))
	return list


func _apply_title_art() -> void:
	UiUtil.apply_title(title_rect, get_viewport_rect().size.x, TITLE_TOP)


func _on_language_changed(_lang: String) -> void:
	_apply_texts()


func _on_menu_selection_changed(_index: int) -> void:
	if Settings.sfx_enabled:
		SfxManage.play("feed_01")


func _on_menu_activated(index: int) -> void:
	if Transition.is_busy():
		return
	var id := String(ITEM_IDS[index]) if index < ITEM_IDS.size() else ""
	match id:
		"exit":
			_stop_title_music()
			get_tree().quit()
		"start":
			SfxManage.play("start")
			_stop_title_music()
			Transition.change_scene(SELECT_SCENE)
		"about":
			SfxManage.play("start")
			_stop_title_music()
			Transition.change_scene(ABOUT_SCENE)
		"help":
			SfxManage.play("start")
			_stop_title_music()
			Transition.change_scene(HELP_SCENE)
		"sound":
			_toggle_sound()
		"ranking":
			SfxManage.play("higsc")
			_stop_title_music()
			Transition.change_scene(HIGHSCORE_SCENE)


func _toggle_sound() -> void:
	# 主菜单这一项是「音效 + 音乐一起开关」，改完立刻落盘（settings.cfg 的 [audio] 段）
	var want: bool = not Settings.sfx_enabled
	Settings.set_sfx(want)
	Settings.set_music(want)
	if Settings.sfx_enabled:
		SfxManage.play("feed_02")
		_start_title_music()
	else:
		_stop_title_music()
	# 只有「声音」这一项的文字会变，其他项保持不变
	var idx: int = menu.get_selected()
	if idx >= 0 and idx < ITEM_IDS.size():
		var items := _build_items()
		# 逐项回填，避免整体 set_items 把选中项重置到边界
		for i in range(items.size()):
			menu.items[i] = items[i]
		menu.queue_redraw()


func _setup_title_music() -> void:
	if not Settings.music_enabled:
		return
	_start_title_music()


func _start_title_music() -> void:
	if _music != null:
		if not _music.playing:
			_music.play()
		return
	if not ResourceLoader.exists(TITLE_MUSIC):
		return
	var stream: AudioStream = load(TITLE_MUSIC)
	if stream == null:
		return
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = -6.0
	add_child(_music)
	_music.finished.connect(_loop_title_music)
	_music.play()


func _loop_title_music() -> void:
	if _music != null and Settings.music_enabled:
		_music.play()


func _stop_title_music() -> void:
	if _music != null:
		_music.stop()
