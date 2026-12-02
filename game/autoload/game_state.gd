extends Node

## 全局游戏状态：分数、生命、状态机

signal score_changed(value: int)
signal lives_changed(value: int)

enum State { READY, PLAYING, PAUSED, GAME_OVER }

const START_LIVES := 3

var score := 0
var best := 0
var lives := START_LIVES
var state := State.READY
## 选关页选中的关卡（0 起，对应原版 Map 1–5）；游戏场景从这里读入口关卡
var level_index := 0


func reset() -> void:
	score = 0
	lives = START_LIVES
	state = State.READY
	score_changed.emit(score)
	lives_changed.emit(lives)


func add_score(amount: int) -> void:
	score += amount
	best = maxi(best, score)
	score_changed.emit(score)


func lose_life() -> void:
	lives = maxi(0, lives - 1)
	lives_changed.emit(lives)
