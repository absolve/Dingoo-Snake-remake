extends Node

## 音效播放
# 固定几个 AudioStreamPlayer 轮转播放；没有音频资源时静默返回，不报错。
# 把导出的 wav 放到 assets/sound/ 下即可自动生效（文件名就是这里的 key）。

const POOL_SIZE := 4
const SOUND_DIR := "res://assets/sound/"

var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func play(sound_name: String, volume_db: float = 0.0) -> void:
	if not Settings.sfx_enabled:
		return
	var path := SOUND_DIR + sound_name + ".wav"
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	var player := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	player.stream = stream
	player.volume_db = volume_db
	player.play()
