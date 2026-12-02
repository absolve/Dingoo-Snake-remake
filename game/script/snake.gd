class_name Snake
extends Node2D

## 蛇：自动前进、转向队列、身体增长
# 只负责自身状态与绘制，碰撞判定和计分放在 game.gd 里。

var cell_size := 20
var body: Array[Vector2i] = []
var dir := Vector2i(0, -1)
var pending: Array[Vector2i] = []
var grow_pending := 0


## 重置到起点。size 是格子像素尺寸。
func setup(start: Vector2i, start_dir: Vector2i, size: int) -> void:
	cell_size = size
	dir = start_dir
	body.clear()
	body.append(start)
	pending.clear()
	grow_pending = 0
	visible = true
	queue_redraw()


## 转向请求会排队，避免一帧内按两次导致原地掉头
func request_turn(target: Vector2i) -> void:
	if target == Vector2i.ZERO:
		return
	if target.x == -dir.x and target.y == -dir.y:
		return
	var last: Vector2i = pending[-1] if not pending.is_empty() else dir
	if target == last:
		return
	if pending.size() >= 2:
		return
	pending.append(target)


## 前进一步，返回新的头部格子
func advance() -> Vector2i:
	if not pending.is_empty():
		dir = pending.pop_front()
	var new_head: Vector2i = body[0] + dir
	body.insert(0, new_head)
	if grow_pending > 0:
		grow_pending -= 1
	else:
		body.pop_back()
	queue_redraw()
	return new_head


func grow(amount: int) -> void:
	grow_pending += amount


func head() -> Vector2i:
	return body[0]


func occupied() -> Array[Vector2i]:
	return body


func _draw() -> void:
	var size := cell_size
	for i in range(body.size()):
		var color: Color = Color(0.36, 0.78, 0.38) if i == 0 else Color(0.24, 0.58, 0.30)
		var rect := Rect2(
			Vector2(body[i].x * size + 1, body[i].y * size + 1),
			Vector2(size - 2, size - 2))
		draw_rect(rect, color)
