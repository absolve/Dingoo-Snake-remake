extends Node

## 关卡与网格常量
# 网格尺寸来自原版 .map 实测结构：20 列 × 22 行，最外一圈是边框，
# 中间 18×20 为可玩区。详见 docs/binary-analysis.md。

const COLS := 20
const ROWS := 22
## 原版格子是 8 像素，这里 2 倍画在 640×480 上
const CELL := 16

const PLAY_X := 1
const PLAY_Y := 1
const PLAY_W := 18
const PLAY_H := 20

## 单元格取值（原版 .map 的字节编码，不要随意改动顺序）
enum Cell {
	EMPTY = 0,
	ITEM_A = 1,
	ITEM_B = 2,
	ITEM_C = 3,
	WALL = 5,
	EDGE_L = 7,
	CORNER_BR = 9,
	CAP_L = 10,
	CAP_R = 11,
	CORNER_BL = 13,
	EDGE_R = 14,
	EDGE_T = 15,
	CORNER_TL = 16,
	CORNER_TR = 17,
}

## 每格帧数的兜底值：原版 `.map` 头第 2 字节（本项目 5 张图实测 12/11/9/19/12）
const DEFAULT_FRAMES_PER_CELL := 12

## 已加载的关卡（assets/level/mapXX.json，由 tools/map_export.py 导出）
var levels: Array[Dictionary] = []
var current_index := 0


func _ready() -> void:
	_load_levels()


func _load_levels() -> void:
	for i in range(1, 6):
		var path := "res://assets/level/map%02d.json" % i
		if not FileAccess.file_exists(path):
			continue
		var text := FileAccess.get_file_as_string(path)
		var data: Variant = JSON.parse_string(text)
		if data is Dictionary and data.has("grid"):
			levels.append(data)


## 关卡数量（没有资源文件时返回 0，游戏会退化成默认边框地图）
func count() -> int:
	return levels.size()


func level(index: int) -> Dictionary:
	if levels.is_empty():
		return {}
	return levels[clampi(index, 0, levels.size() - 1)]


func next_index(index: int) -> int:
	if levels.is_empty():
		return 0
	return (index + 1) % levels.size()


## 每格帧数（原版 `+0x1C70` 的初值）：取 `.map` 包头第 2 字节。
## 依据：反汇编笔记里「关卡加载写入 `+0x1C70`，可疑字节 0x09/0x0B/0x0C/0x0D/0x13」
## 与本项目 5 张图的 header[1]（12/11/9/19/12）逐个对上。
func frames_per_cell(index: int) -> int:
	var data := level(index)
	if data.is_empty():
		return DEFAULT_FRAMES_PER_CELL
	var header: Array = data.get("header", [])
	if header.size() < 2:
		return DEFAULT_FRAMES_PER_CELL
	var frames := int(header[1])
	return frames if frames > 0 else DEFAULT_FRAMES_PER_CELL
