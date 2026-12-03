extends Node

## 全局游戏状态：分数、状态机
##
## 原版没有「命」的概念：撞一次（边框、墙、自己）直接「游戏结束」，
## 弹出「重新开始 / 退出游戏」两项，因此这里也不再维护 lives。

signal score_changed(value: int)

enum State { READY, PLAYING, PAUSED, GAME_OVER }

var score := 0
var best := 0
var state := State.READY
## 选关页选中的关卡（0 起，对应原版 Map 1–5）；游戏场景从这里读入口关卡
var level_index := 0


func reset() -> void:
	score = 0
	state = State.READY
	score_changed.emit(score)


func add_score(amount: int) -> void:
	score += amount
	best = maxi(best, score)
	score_changed.emit(score)
