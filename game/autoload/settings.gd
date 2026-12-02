extends Node

## 全局设置（音量/开关；语言归 I18n 单例管，别在这里再存一份）

var sfx_enabled := true
var music_enabled := true


func toggle_sfx() -> bool:
	sfx_enabled = not sfx_enabled
	return sfx_enabled


func toggle_music() -> bool:
	music_enabled = not music_enabled
	return music_enabled
