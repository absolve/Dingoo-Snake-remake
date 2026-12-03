extends Node

## 全局设置：音效 / 音乐开关（语言归 I18n 单例管，别在这里再存一份）
##
## 落盘到 `user://settings.cfg` 的 `[audio]` 段——和 `I18n` 共用同一个文件的不同段，
## 谁保存前都先 `load()` 一遍，免得互相把对方的段覆盖掉。

const CONFIG_PATH := "user://settings.cfg"
const SECTION := "audio"

var sfx_enabled := true
var music_enabled := true


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		sfx_enabled = bool(cfg.get_value(SECTION, "sfx", true))
		music_enabled = bool(cfg.get_value(SECTION, "music", true))


func toggle_sfx() -> bool:
	sfx_enabled = not sfx_enabled
	_save()
	return sfx_enabled


func toggle_music() -> bool:
	music_enabled = not music_enabled
	_save()
	return music_enabled


## 直接置位（暂停菜单的「音乐：开/关」用，语义比 toggle 更直白）
func set_music(on: bool) -> void:
	if music_enabled == on:
		return
	music_enabled = on
	_save()


func set_sfx(on: bool) -> void:
	if sfx_enabled == on:
		return
	sfx_enabled = on
	_save()


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)  # 先读回来，保住 i18n 段
	cfg.set_value(SECTION, "sfx", sfx_enabled)
	cfg.set_value(SECTION, "music", music_enabled)
	var err := cfg.save(CONFIG_PATH)
	if err != OK:
		push_warning("settings: 保存 %s 失败 err=%d" % [CONFIG_PATH, err])
