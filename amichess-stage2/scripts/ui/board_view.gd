extends Control
## Доска 2D: рисует клетки, подсветки и фигуры (всё процедурно, без внешних картинок).

signal square_tapped(square: int)

const ChessState = preload("res://scripts/chess/chess_state.gd")

const LIGHT := Color(0.93, 0.85, 0.71)
const DARK := Color(0.71, 0.53, 0.39)
const C_LAST := Color(1.0, 0.9, 0.2, 0.35)
const C_SELECTED := Color(0.2, 0.8, 0.3, 0.5)
const C_CHECK := Color(0.9, 0.1, 0.1, 0.55)
const C_HINT := Color(0.1, 0.5, 0.2, 0.55)

var game = null
var selected: int = -1
var targets: Array = []
var flipped: bool = false
var show_hints: bool = true

var _polys: Dictionary = {}
var _circles: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(400, 400)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shapes()
	resized.connect(queue_redraw)


func set_game(g) -> void:
	game = g
	selected = -1
	targets = []
	queue_redraw()


# ---------- Геометрия ----------

func _cell() -> float:
	return minf(size.x, size.y) / 8.0


func _origin(cell: float) -> Vector2:
	return Vector2((size.x - 8.0 * cell) / 2.0, (size.y - 8.0 * cell) / 2.0)


func _square_pos(sq: int, origin: Vector2, cell: float) -> Vector2:
	var f: int = sq & 7
	var r: int = sq >> 3
	var col: int = f if not flipped else 7 - f
	var row: int = 7 - r if not flipped else r
	return origin + Vector2(col, row) * cell


func _pos_to_square(p: Vector2) -> int:
	var cell: float = _cell()
	var local: Vector2 = (p - _origin(cell)) / cell
	var col: int = floori(local.x)
	var row: int = floori(local.y)
	if col < 0 or col > 7 or row < 0 or row > 7:
		return -1
	var f: int = col if not flipped else 7 - col
	var r: int = 7 - row if not flipped else row
	return r * 8 + f


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var sq: int = _pos_to_square(event.position)
		if sq >= 0:
			accept_event()
			square_tapped.emit(sq)


# ---------- Рисование ----------

func _draw() -> void:
	var cell: float = _cell()
	var origin: Vector2 = _origin(cell)
	var font: Font = ThemeDB.fallback_font
	var fs: int = int(cell * 0.2)

	for sq in range(64):
		var f: int = sq & 7
		var r: int = sq >> 3
		var pos: Vector2 = _square_pos(sq, origin, cell)
		var rect := Rect2(pos, Vector2(cell, cell))
		var light: bool = ((f + r) & 1) == 1
		draw_rect(rect, LIGHT if light else DARK)
		var label_col: Color = DARK if light else LIGHT
		var bottom_row: bool = (r == 0) if not flipped else (r == 7)
		var left_col: bool = (f == 0) if not flipped else (f == 7)
		if bottom_row:
			draw_string(font, pos + Vector2(cell * 0.8, cell * 0.94), char(97 + f), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, label_col)
		if left_col:
			draw_string(font, pos + Vector2(cell * 0.05, cell * 0.22), str(r + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, label_col)

	if game == null:
		return

	if game.last_move >= 0:
		for sq in [ChessState.move_from(game.last_move), ChessState.move_to(game.last_move)]:
			draw_rect(Rect2(_square_pos(sq, origin, cell), Vector2(cell, cell)), C_LAST)
	if game.state.in_check():
		var ksq: int = game.state.king_square(game.state.turn)
		if ksq >= 0:
			draw_rect(Rect2(_square_pos(ksq, origin, cell), Vector2(cell, cell)), C_CHECK)
	if selected >= 0:
		draw_rect(Rect2(_square_pos(selected, origin, cell), Vector2(cell, cell)), C_SELECTED)

	for sq in range(64):
		var p: int = game.state.board[sq]
		if p != 0:
			_draw_piece(absi(p), p > 0, _square_pos(sq, origin, cell), cell)

	if show_hints and selected >= 0:
		for sq in targets:
			var center: Vector2 = _square_pos(sq, origin, cell) + Vector2(cell, cell) * 0.5
			var is_capture: bool = game.state.board[sq] != 0 or game.is_en_passant(selected, sq)
			if is_capture:
				draw_arc(center, cell * 0.42, 0.0, TAU, 32, C_HINT, cell * 0.07, true)
			else:
				draw_circle(center, cell * 0.15, C_HINT)


func _draw_piece(type: int, is_white: bool, origin: Vector2, cell: float) -> void:
	var fill: Color = Color(0.97, 0.94, 0.85) if is_white else Color(0.16, 0.16, 0.18)
	var line: Color = Color(0.12, 0.1, 0.08) if is_white else Color(0.85, 0.8, 0.7)
	var width: float = maxf(1.5, cell * 0.02)
	for poly in _polys[type]:
		var pts := PackedVector2Array()
		for p in poly:
			pts.append(origin + p * cell)
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, line, width, true)
	for c in _circles[type]:
		var center: Vector2 = origin + Vector2(c[0], c[1]) * cell
		draw_circle(center, c[2] * cell, fill)
		draw_arc(center, c[2] * cell, 0.0, TAU, 24, line, width, true)


# ---------- Силуэты фигур (в долях клетки, y вниз) ----------

func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


func _poly(coords: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for c in coords:
		pts.append(Vector2(c[0], c[1]))
	return pts


func _build_shapes() -> void:
	var base: PackedVector2Array = _rect(0.20, 0.84, 0.80, 0.92)
	_polys[ChessState.PAWN] = [
		_rect(0.36, 0.38, 0.64, 0.44),
		_poly([[0.44, 0.44], [0.56, 0.44], [0.66, 0.84], [0.34, 0.84]]),
		base,
	]
	_circles[ChessState.PAWN] = [[0.5, 0.28, 0.12]]
	_polys[ChessState.ROOK] = [
		_poly([[0.28, 0.16], [0.38, 0.16], [0.38, 0.24], [0.46, 0.24], [0.46, 0.16], [0.54, 0.16],
			[0.54, 0.24], [0.62, 0.24], [0.62, 0.16], [0.72, 0.16], [0.72, 0.34], [0.64, 0.40],
			[0.66, 0.78], [0.74, 0.84], [0.26, 0.84], [0.34, 0.78], [0.36, 0.40], [0.28, 0.34]]),
		base,
	]
	_circles[ChessState.ROOK] = []
	_polys[ChessState.KNIGHT] = [
		_poly([[0.28, 0.84], [0.30, 0.62], [0.38, 0.48], [0.30, 0.44], [0.28, 0.36], [0.46, 0.18],
			[0.50, 0.10], [0.56, 0.18], [0.68, 0.28], [0.74, 0.50], [0.72, 0.84]]),
		base,
	]
	_circles[ChessState.KNIGHT] = []
	_polys[ChessState.BISHOP] = [
		_poly([[0.50, 0.12], [0.60, 0.24], [0.62, 0.38], [0.56, 0.48], [0.66, 0.80], [0.74, 0.84],
			[0.26, 0.84], [0.34, 0.80], [0.44, 0.48], [0.38, 0.38], [0.40, 0.24]]),
		base,
	]
	_circles[ChessState.BISHOP] = [[0.5, 0.10, 0.04]]
	_polys[ChessState.QUEEN] = [
		_poly([[0.28, 0.84], [0.34, 0.50], [0.20, 0.24], [0.38, 0.40], [0.50, 0.16], [0.62, 0.40],
			[0.80, 0.24], [0.66, 0.50], [0.72, 0.84]]),
		base,
	]
	_circles[ChessState.QUEEN] = [[0.20, 0.22, 0.04], [0.50, 0.13, 0.04], [0.80, 0.22, 0.04]]
	_polys[ChessState.KING] = [
		_poly([[0.30, 0.84], [0.36, 0.46], [0.64, 0.46], [0.70, 0.84]]),
		_rect(0.32, 0.36, 0.68, 0.46),
		_rect(0.46, 0.08, 0.54, 0.36),
		_rect(0.38, 0.15, 0.62, 0.22),
		base,
	]
	_circles[ChessState.KING] = []
