extends Node

## 高分存档（对应原版 HigScore.bin 的两列结构）
##
## 原版结构：5 条记录，两条并行的 int 数组——
##   engine+0x35F0  分数（从高到低）
##   engine+0x3604  第二列（写入时取 engine+0x3C，语义还没确认，见 docs/code-notes.md）
## 读写都是 fwrite(ptr, 4, 1) 连做 5 次，没有文件头、没有校验，插入用标准插入排序。
##
## 重制版沿用同样的布局：5 个 int32 分数 + 5 个 int32 第二列，共 40 字节，小端。
## 第二列这里存"打到第几关"，将来若确认原版那列是别的东西再改。
## 空位用 -1，能和 0 分区分开。

const SAVE_PATH := "user://HigScore.bin"
const MAX_ENTRIES := 5
const EMPTY := -1

var scores: Array[int] = []
var levels: Array[int] = []
## 最近一次提交落在第几名（0 起），-1 表示没进榜；高分榜界面拿它高亮"新"
var last_rank := -1


func _ready() -> void:
	_reset_arrays()
	load_scores()


func _reset_arrays() -> void:
	scores.clear()
	levels.clear()
	for i in MAX_ENTRIES:
		scores.append(EMPTY)
		levels.append(EMPTY)


func load_scores() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return  # 第一次玩还没有存档，保留空表
	if file.get_length() < MAX_ENTRIES * 8:
		file.close()
		return
	_reset_arrays()
	for i in MAX_ENTRIES:
		scores[i] = file.get_32()
	for i in MAX_ENTRIES:
		levels[i] = file.get_32()
	file.close()


func save_scores() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("HigScore: 写不了 %s" % SAVE_PATH)
		return
	for i in MAX_ENTRIES:
		file.store_32(scores[i])
	for i in MAX_ENTRIES:
		file.store_32(levels[i])
	file.close()


## 提交一条成绩，返回名次（0 起），没进榜返回 -1
func submit(score: int, level: int) -> int:
	if score <= 0:
		return -1

	var pos := -1
	for i in MAX_ENTRIES:
		if scores[i] == EMPTY or score > scores[i]:
			pos = i
			break
	if pos < 0:
		return -1  # 5 条都满了且都比它高

	var i := MAX_ENTRIES - 1
	while i > pos:
		scores[i] = scores[i - 1]
		levels[i] = levels[i - 1]
		i -= 1
	scores[pos] = score
	levels[pos] = level

	last_rank = pos
	save_scores()
	return pos


func has_entries() -> bool:
	for i in MAX_ENTRIES:
		if scores[i] != EMPTY:
			return true
	return false


func best_score() -> int:
	return maxi(0, scores[0]) if scores[0] != EMPTY else 0
