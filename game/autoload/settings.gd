extends Node

## 全局设置（先占位，后续接音量滑条和语言切换）

var sfx_enabled := true
var music_enabled := true
var language := "zh"


func toggle_sfx() -> bool:
	sfx_enabled = not sfx_enabled
	return sfx_enabled


func toggle_music() -> bool:
	music_enabled = not music_enabled
	return music_enabled
