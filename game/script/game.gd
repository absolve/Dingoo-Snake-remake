extends Node2D

## 游戏主逻辑：网格绘制、道具、计分、碰撞、关卡切换
# 关卡数据来自 assets/level/mapXX.json（tools/map_export.py 从原版 .map 导出）

const ITEM_COLORS := {
	1: Color(0.86, 0.31, 0.31),
	2: Color(0.94, 0.78, 0.24),
	3: Color(0.35, 0.78, 0.47),
}

const COLOR_BORDER := Color(0.15, 0.17, 0.23)
const COLOR_FLOOR := Color(0.11, 0.14, 0.12)
const COLOR_WALL := Color(0.40, 0.46, 0.60)
const COLOR_CAP := Color(0.52, 0.40, 0.30)
const COLOR_TERRAIN := Color(0.30, 0.55, 0.50)

## 不可通行的格子值：边框一圈 + 墙块 + 端帽 + 未知地形（4/6/8/12 疑似管道）
const SOLID_VALUES := [4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17]
## 只出现在第 2、4 关，语义还没确认，先当作实心障碍
const TERRAIN_VALUES := [4, 6, 8, 12]

var cols := 0
var rows := 0
var cell := 0
var grid: Array = []
var board_origin := Vector2.ZERO
var move_interval := 0.16
var level_index := 0

var _accum := 0.0
var _hint_key := ""
var _hint_args: Array = []

@onready var snake: Snake = $Snake
@onready var score_label: Label = $HUD/Root/Score
@onready var lives_label: Label = $HUD/Root/Lives
@onready var hint_label: Label = $HUD/Root/Hint


func _ready() -> void:
	cols = MapData.COLS
	rows = MapData.ROWS
	cell = MapData.CELL

	var view := get_viewport_rect().size
	board_origin = Vector2(
		floor((view.x - cols * cell) * 0.5),
		floor((view.y - rows * cell) * 0.5))

	GameState.score_changed.connect(_on_score_changed)
	GameState.lives_changed.connect(_on_lives_changed)
	I18n.language_changed.connect(_on_language_changed)
	GameState.reset()

	load_level(GameState.level_index)
	_enter_ready()
	_on_score_changed(GameState.score)
	_on_lives_changed(GameState.lives)


## 统一收口 HUD 提示文案，切换语言时能按 key 重新取一次
func _set_hint(key: String, args: Array = []) -> void:
	_hint_key = key
	_hint_args = args
	hint_label.text = "" if key == "" else I18n.t(key, args)


func _on_language_changed(_lang: String) -> void:
	_set_hint(_hint_key, _hint_args)
	_on_score_changed(GameState.score)
	_on_lives_changed(GameState.lives)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		_toggle_pause()

	if Input.is_action_just_pressed("restart"):
		_restart_match()
		return

	if Input.is_action_just_pressed("confirm"):
		if GameState.state == GameState.State.READY:
			_start_round()
			return
		if GameState.state == GameState.State.GAME_OVER:
			_restart_match()
			return

	if GameState.state != GameState.State.PLAYING:
		return

	var turn := Vector2i.ZERO
	if Input.is_action_just_pressed("move_up"):
		turn = Vector2i(0, -1)
	elif Input.is_action_just_pressed("move_down"):
		turn = Vector2i(0, 1)
	elif Input.is_action_just_pressed("move_left"):
		turn = Vector2i(-1, 0)
	elif Input.is_action_just_pressed("move_right"):
		turn = Vector2i(1, 0)
	if turn != Vector2i.ZERO:
		snake.request_turn(turn)

	_accum += delta
	while _accum >= move_interval:
		_accum -= move_interval
		_step()


## 载入第 index 张关卡；没有关卡文件时用默认边框地图兜底
func load_level(index: int) -> void:
	level_index = index
	var data := MapData.level(index)
	if data.is_empty():
		grid = _default_grid()
	else:
		var raw: Array = data["grid"]
		grid = _copy_grid(raw)
	queue_redraw()


func _copy_grid(src: Array) -> Array:
	var out: Array = []
	for row in src:
		var line: Array = []
		for value in row:
			line.append(int(value))
		out.append(line)
	return out


func _default_grid() -> Array:
	var out: Array = []
	for y in range(rows):
		var line: Array = []
		for x in range(cols):
			var value: int = MapData.Cell.EMPTY
			if y == 0:
				value = MapData.Cell.EDGE_T
			elif y == rows - 1:
				value = MapData.Cell.WALL
			elif x == 0:
				value = MapData.Cell.EDGE_L
			elif x == cols - 1:
				value = MapData.Cell.EDGE_R
			line.append(value)
		out.append(line)
	return out


func _enter_ready() -> void:
	GameState.state = GameState.State.READY
	_accum = 0.0
	snake.visible = false
	_set_hint("game.hint_start")


func _start_round() -> void:
	var start := _start_cell()
	if start.x >= 0 and start.y >= 0 and start.x < cols and start.y < rows:
		grid[start.y][start.x] = MapData.Cell.EMPTY
		queue_redraw()

	snake.position = board_origin
	snake.setup(start, Vector2i(0, -1), cell)
	GameState.state = GameState.State.PLAYING
	_set_hint("")
	_accum = 0.0


func _start_cell() -> Vector2i:
	# 从底行往上找一段最长的空地当出生点，避免一开局就撞墙
	var bottom := MapData.PLAY_Y + MapData.PLAY_H - 1
	var center_x := MapData.PLAY_X + MapData.PLAY_W / 2.0
	var best_x := MapData.PLAY_X + int(center_x - MapData.PLAY_X)
	var best_run := -1

	for x in range(MapData.PLAY_X, MapData.PLAY_X + MapData.PLAY_W):
		var run := 0
		var y := bottom
		while y >= MapData.PLAY_Y and not _is_solid(x, y):
			run += 1
			y -= 1
		if run > best_run or (run == best_run and absf(x - center_x) < absf(best_x - center_x)):
			best_run = run
			best_x = x

	return Vector2i(best_x, bottom)


func _is_solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return true
	var value: int = int(grid[y][x])
	return SOLID_VALUES.has(value)


func _restart_match() -> void:
	GameState.reset()
	load_level(level_index)
	_start_round()


func _toggle_pause() -> void:
	if GameState.state == GameState.State.PLAYING:
		GameState.state = GameState.State.PAUSED
		_set_hint("game.hint_paused")
	elif GameState.state == GameState.State.PAUSED:
		GameState.state = GameState.State.PLAYING
		_set_hint("")


func _step() -> void:
	var new_head := snake.advance()
	if _is_blocked(new_head):
		_on_crash()
		return

	var value: int = int(grid[new_head.y][new_head.x])
	if value >= 1 and value <= 3:
		grid[new_head.y][new_head.x] = MapData.Cell.EMPTY
		snake.grow(1)
		GameState.add_score(10)
		SfxManage.play("feed_01")
		queue_redraw()


func _is_blocked(check: Vector2i) -> bool:
	if _is_solid(check.x, check.y):
		return true

	# 撞到自己（跳过头部那一格）
	var body := snake.occupied()
	for i in range(1, body.size()):
		if body[i] == check:
			return true
	return false


func _on_crash() -> void:
	if GameState.state != GameState.State.PLAYING:
		return
	GameState.lose_life()

	SfxManage.play("dead")
	snake.visible = false

	if GameState.lives <= 0:
		GameState.state = GameState.State.GAME_OVER
		# 原版在死亡时就判高分（FUN_80a02ec0 插入排序，返回 1 表示进榜）
		var rank := HigScore.submit(GameState.score, level_index + 1)
		if rank >= 0:
			_set_hint("game.new_record", [rank + 1])
		else:
			_set_hint("game.hint_gameover")
		SfxManage.play("dingoofail")
	else:
		GameState.state = GameState.State.READY
		_set_hint("game.hint_continue")


func _on_score_changed(value: int) -> void:
	score_label.text = I18n.t("hud.score", [value])


func _on_lives_changed(value: int) -> void:
	lives_label.text = I18n.t("hud.lives", [value])


func _draw() -> void:
	var board_size := Vector2(cols * cell, rows * cell)
	draw_rect(Rect2(board_origin - Vector2(3, 3), board_size + Vector2(6, 6)), COLOR_BORDER)

	for y in range(rows):
		for x in range(cols):
			var value: int = int(grid[y][x])
			var origin := board_origin + Vector2(x * cell, y * cell)
			var rect := Rect2(origin + Vector2.ONE, Vector2(cell - 2, cell - 2))

			var color: Color = COLOR_FLOOR
			if TERRAIN_VALUES.has(value):
				color = COLOR_TERRAIN
			elif value == MapData.Cell.WALL:
				color = COLOR_WALL
			elif value == MapData.Cell.CAP_L or value == MapData.Cell.CAP_R:
				color = COLOR_CAP
			elif value >= 1 and value <= 3:
				color = ITEM_COLORS[value]
			elif value != MapData.Cell.EMPTY:
				color = COLOR_BORDER

			draw_rect(rect, color)
