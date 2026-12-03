class_name Snake
extends Node2D

## 蛇：自动前进、转向队列、身体增长
# 只负责自身状态与绘制，碰撞判定和计分放在 game.gd 里。
# 绘制用原版贴图：toubu（头）/ shenti1（身）/ shewei（尾），
# 四向命名（按贴图窄端/眼睛朝向实测）：s=上 x=下 y=右 z=左。

const HEAD_TEX := {
	"s": preload("res://assets/sprite/toubu normal_s.png"),
	"x": preload("res://assets/sprite/toubu normal_x.png"),
	"y": preload("res://assets/sprite/toubu normal_y.png"),
	"z": preload("res://assets/sprite/toubu normal_z.png"),
}

const BODY_TEX := {
	"s": preload("res://assets/sprite/shenti1 normal_s.png"),
	"x": preload("res://assets/sprite/shenti1 normal_x.png"),
	"y": preload("res://assets/sprite/shenti1 normal_y.png"),
	"z": preload("res://assets/sprite/shenti1 normal_z.png"),
}

## 拐角件（连通的两条边，无向）：s=上+右，x=下+左，y=上+左，z=下+右
const CORNER_TEX := {
	"s": preload("res://assets/sprite/shenti1 turn_s.png"),
	"x": preload("res://assets/sprite/shenti1 turn_x.png"),
	"y": preload("res://assets/sprite/shenti1 turn_y.png"),
	"z": preload("res://assets/sprite/shenti1 turn_z.png"),
}

const TAIL_TEX := {
	"s": preload("res://assets/sprite/shewei normal_s.png"),
	"x": preload("res://assets/sprite/shewei normal_x.png"),
	"y": preload("res://assets/sprite/shewei normal_y.png"),
	"z": preload("res://assets/sprite/shewei normal_z.png"),
}

const DIR_LETTER := {
	Vector2i(0, -1): "s",
	Vector2i(0, 1): "x",
	Vector2i(1, 0): "y",
	Vector2i(-1, 0): "z",
}

## 转弯头：原版在「头已经落在格子上、身体还压在来向那一侧」时用 45° 斜头过渡，
## 多出来的 2px 朝来向伸出（盖住脖子和拐角件的接缝）。
## key = 来向字母 + ">" + 去向字母；来向 = body[1] - body[0]（身体在头哪一边）。
## 8 张按「多出 2px 停在哪条边」分成 4 组 × 2，再由眼睛对（45° 斜排）定左右转，实测如下。
const HEAD_TURN := {
	"x>z": preload("res://assets/sprite/toubu_turn_1.png"),  # 身体在下、向左转
	"x>y": preload("res://assets/sprite/toubu_turn_5.png"),  # 身体在下、向右转
	"s>z": preload("res://assets/sprite/toubu_turn_2.png"),  # 身体在上、向左转
	"s>y": preload("res://assets/sprite/toubu_turn_6.png"),  # 身体在上、向右转
	"z>s": preload("res://assets/sprite/toubu_turn_4.png"),  # 身体在左、向上转
	"z>x": preload("res://assets/sprite/toubu_turn_8.png"),  # 身体在左、向下转
	"y>s": preload("res://assets/sprite/toubu_turn_3.png"),  # 身体在右、向上转
	"y>x": preload("res://assets/sprite/toubu_turn_7.png"),  # 身体在右、向下转
}

var cell_size := 16
var body: Array[Vector2i] = []
## 上一步的 body，用来在两步之间做像素插值（原版是连续移动，不是一格一格跳）
var prev_body: Array[Vector2i] = []
## 当前步的插值进度 0..1，由 game.gd 每帧推进
var step_t := 0.0
var dir := Vector2i(0, -1)
var pending: Array[Vector2i] = []
var grow_pending := 0
## 冲刺（按住与当前方向一致的键）：原版另有 1/2/3 三套同形状不同配色的蛇身贴图，
## 这里当作跑动闪烁的三帧轮播。贴图懒加载，没冲刺时一张都不读
var dash := false
var dash_time := 0.0
var _tex_cache := {}

## 冲刺贴图的三套前缀（`1toubu normal_x` / `2shenti1 turn_s` / `3shewei normal_y` 这一族）
const DASH_SETS := ["1", "2", "3"]
## 三帧轮播速度：0.083s/帧，肉眼是「闪一下」而不是频闪
const DASH_FPS := 12.0


## 重置到起点。size 是格子像素尺寸，length 是开局长度（含头）。
## 多出来的身/尾按 start_dir 反方向排在头后面。
func setup(start: Vector2i, start_dir: Vector2i, size: int, length: int = 1) -> void:
	cell_size = size
	dir = start_dir
	body.clear()
	body.append(start)
	for k in range(1, length):
		body.append(start - start_dir * k)
	prev_body = body.duplicate()
	step_t = 0.0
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
	prev_body = body.duplicate()
	var new_head: Vector2i = body[0] + dir
	body.insert(0, new_head)
	if grow_pending > 0:
		grow_pending -= 1
	else:
		body.pop_back()
	# 先按当前方向推进，再换方向：转向只发生在"头已经落在格子上"的时刻。
	# 顺序反过来的话，头会先沿旧方向冲出格子，等换向时再瞬移一格（实测跳 (20,17) px）。
	if not pending.is_empty():
		dir = pending.pop_front()
	step_t = 0.0
	queue_redraw()
	return new_head


## 每帧由 game.gd 喂进来的步内进度（0 = 刚跨到新格，1 = 快要跨下一格）
func set_progress(t: float) -> void:
	var nt := clampf(t, 0.0, 1.0)
	if is_equal_approx(nt, step_t):
		return
	step_t = nt
	queue_redraw()


func grow(amount: int) -> void:
	grow_pending += amount


## 冲刺状态每帧喂进来（game.gd 判定「按住与当前方向一致的键」）
## 开关切换时把轮播计时清零，冲刺永远从第一套贴图开始，看起来才是"起步"
func update_dash(on: bool, delta: float) -> void:
	if on != dash:
		dash = on
		dash_time = 0.0
		queue_redraw()
	elif dash:
		dash_time += delta
		queue_redraw()  # 轮播需要每帧重画


## 当前该用哪套贴图："" = 常态（const 里那套 preload），"1"/"2"/"3" = 冲刺轮播
func _dash_set() -> String:
	if not dash:
		return ""
	return DASH_SETS[int(dash_time * DASH_FPS) % DASH_SETS.size()]


## 取贴图：part = head / body / corner / tail，key = s / x / y / z
## 常态直接用文件头 preload 的 const 表；冲刺时按 `1toubu normal_s.png` 这种命名懒加载并缓存
func _tex(part: String, key: String) -> Texture2D:
	var set_name := _dash_set()
	if set_name == "":
		match part:
			"head":
				return HEAD_TEX[key]
			"body":
				return BODY_TEX[key]
			"corner":
				return CORNER_TEX[key]
			_:
				return TAIL_TEX[key]
	var cache_key := "%s:%s:%s" % [set_name, part, key]
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	var file := ""
	match part:
		"head":
			file = "%stoubu normal_%s.png" % [set_name, key]
		"body":
			file = "%sshenti1 normal_%s.png" % [set_name, key]
		"corner":
			file = "%sshenti1 turn_%s.png" % [set_name, key]
		_:
			file = "%sshewei normal_%s.png" % [set_name, key]
	var tex: Texture2D = load("res://assets/sprite/dash/" + file)
	if tex == null:
		# 万一以后有哪套缺图，退回常态那套，别把蛇画成空白
		push_warning("snake: 缺贴图 %s，用常态替代" % file)
		tex = HEAD_TEX["s"] if part == "head" else (BODY_TEX["s"] if part == "body" else (CORNER_TEX["s"] if part == "corner" else TAIL_TEX["s"]))
	_tex_cache[cache_key] = tex
	return tex


## 缩短：直接从尾部砍掉（原版「压缩机 / 彩蛋惩罚」要减少身长）。
## 最短保留 3 格（头 + 身 + 尾），再短就看不出蛇了
func shrink(amount: int) -> void:
	for _i in range(maxi(0, amount)):
		if body.size() <= 3:
			break
		body.pop_back()
	prev_body = body.duplicate()
	queue_redraw()


func head() -> Vector2i:
	return body[0]


## 反转星：整条蛇头尾对调、立刻反向行进（help_dis03「头尾对调反向移动」）。
## prev_body 要取反转后的 body，否则本步会从旧位置补一段横穿全屏的插值。
## 转向队列清空，避免反转瞬间把旧方向又拐回去。
func reverse() -> void:
	if body.size() < 2:
		return
	body.reverse()
	prev_body = body.duplicate()
	dir = body[0] - body[1]
	pending.clear()
	step_t = 0.0
	queue_redraw()


func occupied() -> Array[Vector2i]:
	return body


func _draw() -> void:
	var n := body.size()
	var size := Vector2(cell_size, cell_size)
	# 原版是「管子不动、头和尾在滑」：逻辑按格推进，绘制做步内插值。
	# 中段按格对齐（路径固定，拐角件出现在哪一格由格坐标决定，不会跳）；
	# 头从本格往前探一格、尾巴从最后一格往后收一格，视觉长度始终等于逻辑长度。
	for i in range(0, n - 1):
		var tex: Texture2D
		if i == 0:
			# 头所在格：后面接 body[1]（来向）、前面接头要去的新方向 dir。
			# 刚转过向时这两条边是垂直的 —— 这里就是拐角，头滑开之后露出来的正好是拐角件。
			var back := body[1] - body[0] if n > 1 else -dir
			if back == -dir:
				tex = _tex("body", "s") if dir.x == 0 else _tex("body", "z")
			else:
				tex = _corner_tex(back, dir)
		else:
			tex = _texture_at(i)
		draw_texture_rect(tex, Rect2(Vector2(body[i]) * cell_size, size), false)

	# 尾部：本步没长身体时才往后收；长了就钉在原地（新长出来的那节）
	if n >= 3:
		var grew := body.size() > prev_body.size()
		var tp := Vector2(body[n - 1])
		if not grew:
			tp = tp.lerp(Vector2(body[n - 2]), step_t)
		draw_texture_rect(_texture_at(n - 1), Rect2(tp * cell_size, size), false)
	elif n == 2:
		draw_texture_rect(_texture_at(1), Rect2(Vector2(body[1]) * cell_size, size), false)

	# 头：从本格往前滑出一格，盖在管子上面。方向用 dir（这一步开始时刚换过的那个），
	# 所以转向永远发生在"头落在格子上"的瞬间，位置连续、不会瞬移。
	var hp := Vector2(body[0])
	if step_t > 0.0:
		hp = hp.lerp(Vector2(body[0] + dir), step_t)
	var back: Vector2i = body[1] - body[0] if n > 1 else -dir
	if back != -dir and HEAD_TURN.has(_turn_key(back, dir)):
		_draw_turn_head(hp, back, dir)
	else:
		draw_texture_rect(_tex("head", DIR_LETTER.get(dir, "s")), Rect2(hp * cell_size, size), false)


## 拐角件：两条连通边（都必须是「从本格指出去」的方向）
func _corner_tex(a: Vector2i, b: Vector2i) -> Texture2D:
	var pair := [a, b]
	if _pair_is(pair, Vector2i.UP, Vector2i.RIGHT):
		return _tex("corner", "s")
	if _pair_is(pair, Vector2i.DOWN, Vector2i.LEFT):
		return _tex("corner", "x")
	if _pair_is(pair, Vector2i.UP, Vector2i.LEFT):
		return _tex("corner", "y")
	return _tex("corner", "z")


func _turn_key(back: Vector2i, d: Vector2i) -> String:
	return "%s>%s" % [DIR_LETTER.get(back, "s"), DIR_LETTER.get(d, "s")]


## 45° 转弯头：8×10 / 10×8 的贴图，多出来的 2px 在"来向"那条边，要往那边偏出去，
## 才不会让脖子和拐角件之间露出缝。
func _draw_turn_head(pos: Vector2, back: Vector2i, d: Vector2i) -> void:
	var tex: Texture2D = HEAD_TURN[_turn_key(back, d)]
	var box := Vector2(cell_size, cell_size)
	var off := Vector2.ZERO
	var over := cell_size * 0.25
	if back.y != 0:
		box.y += over
		if back.y < 0:
			off.y = -over
	else:
		box.x += over
		if back.x < 0:
			off.x = -over
	draw_texture_rect(tex, Rect2(pos * cell_size + off, box), false)


func _texture_at(i: int) -> Texture2D:
	var count := body.size()
	if i == 0:
		var head_dir: Vector2i = body[0] - body[1] if count > 1 else dir
		return _tex("head", DIR_LETTER.get(head_dir, "s"))
	if i == count - 1:
		var tail_dir: Vector2i = body[count - 2] - body[count - 1] if count > 1 else dir
		return _tex("tail", DIR_LETTER.get(tail_dir, "s"))

	# 拐角判定：两个方向都必须是「从本格指向相邻格」，也就是贴图连通的那两条边。
	# （早期版本写成 body[i]-body[i-1] 导致方向镜像，拐角件会选成对角那个）
	var to_head: Vector2i = body[i - 1] - body[i]
	var to_tail: Vector2i = body[i + 1] - body[i]
	if to_head == -to_tail:
		# 直身：竖着用 s，横着用 z
		return _tex("body", "s") if to_head.x == 0 else _tex("body", "z")

	var pair := [to_head, to_tail]
	if _pair_is(pair, Vector2i.UP, Vector2i.RIGHT):
		return _tex("corner", "s")
	if _pair_is(pair, Vector2i.DOWN, Vector2i.LEFT):
		return _tex("corner", "x")
	if _pair_is(pair, Vector2i.UP, Vector2i.LEFT):
		return _tex("corner", "y")
	return _tex("corner", "z")


func _pair_is(pair: Array, a: Vector2i, b: Vector2i) -> bool:
	return (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a)

