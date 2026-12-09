extends RefCounted
## Партия: позиция + история повторений + итог (мат, пат, ничьи).
## Повторение, правило 50 ходов и нехватка материала применяются автоматически.

const ChessState = preload("res://scripts/chess/chess_state.gd")

const ONGOING := 0
const CHECKMATE := 1
const STALEMATE := 2
const DRAW_REPETITION := 3
const DRAW_FIFTY := 4
const DRAW_MATERIAL := 5

var state = null
var outcome: int = ONGOING
var winner: int = 0  # ChessState.WHITE / BLACK при мате, иначе 0
var legal: Array = []
var last_move: int = -1
var last_captured: int = 0  # тип взятой фигурой (1..6) или 0
var _counts: Dictionary = {}


func _init(fen: String = "") -> void:
	setup(fen)


func setup(fen: String = "") -> void:
	state = ChessState.new()
	var ok: bool = state.load_fen(fen if fen != "" else ChessState.START_FEN)
	if not ok:
		push_error("Неверный FEN: %s" % fen)
		state.load_fen(ChessState.START_FEN)
	outcome = ONGOING
	winner = 0
	last_move = -1
	last_captured = 0
	_counts = {}
	_evaluate()


func _evaluate() -> void:
	legal = state.legal_moves()
	var key: String = state.position_key()
	_counts[key] = int(_counts.get(key, 0)) + 1
	if legal.is_empty():
		if state.in_check():
			outcome = CHECKMATE
			winner = -state.turn
		else:
			outcome = STALEMATE
	elif state.insufficient_material():
		outcome = DRAW_MATERIAL
	elif int(_counts[key]) >= 3:
		outcome = DRAW_REPETITION
	elif state.halfmove >= 100:
		outcome = DRAW_FIFTY
	else:
		outcome = ONGOING


func is_over() -> bool:
	return outcome != ONGOING


func _captured_by(move: int) -> int:
	if ChessState.move_flag(move) == ChessState.F_EP:
		return ChessState.PAWN
	return absi(state.board[ChessState.move_to(move)])


## Играет ход, только если он разрешён правилами. Возвращает true при успехе.
func play(move: int) -> bool:
	if outcome != ONGOING or not legal.has(move):
		return false
	var captured: int = _captured_by(move)
	state.apply(move)
	last_move = move
	last_captured = captured
	_evaluate()
	return true


func find_moves(from_sq: int, to_sq: int) -> Array:
	var res: Array = []
	for m in legal:
		if ChessState.move_from(m) == from_sq and ChessState.move_to(m) == to_sq:
			res.append(m)
	return res


## Клетки, куда может пойти фигура с клетки from_sq (без дублей при превращении).
func targets_from(from_sq: int) -> Array:
	var res: Array = []
	for m in legal:
		if ChessState.move_from(m) == from_sq:
			var t: int = ChessState.move_to(m)
			if not res.has(t):
				res.append(t)
	return res


## true, если ход с from_sq на to_sq — взятие на проходе.
func is_en_passant(from_sq: int, to_sq: int) -> bool:
	for m in find_moves(from_sq, to_sq):
		if ChessState.move_flag(m) == ChessState.F_EP:
			return true
	return false


## Ход в формате "e2e4", "e7e8q".
func play_uci(s: String) -> bool:
	if s.length() < 4:
		return false
	var from_sq: int = ChessState.name_to_square(s.substr(0, 2))
	var to_sq: int = ChessState.name_to_square(s.substr(2, 2))
	if from_sq < 0 or to_sq < 0:
		return false
	var promo: int = 0
	if s.length() > 4:
		var idx: int = "nbrq".find(s.substr(4, 1))
		if idx < 0:
			return false
		promo = idx + 2
	for m in find_moves(from_sq, to_sq):
		if ChessState.move_promo(m) == promo:
			return play(m)
	return false


static func color_genitive(color: int) -> String:
	return "белых" if color == ChessState.WHITE else "чёрных"


static func color_nominative(color: int) -> String:
	return "белые" if color == ChessState.WHITE else "чёрные"


func status_text() -> String:
	if outcome == CHECKMATE:
		return "Мат! Победили %s." % color_nominative(winner)
	if outcome == STALEMATE:
		return "Пат. Ничья."
	if outcome == DRAW_REPETITION:
		return "Ничья: троекратное повторение позиции."
	if outcome == DRAW_FIFTY:
		return "Ничья: 50 ходов без взятий и ходов пешками."
	if outcome == DRAW_MATERIAL:
		return "Ничья: недостаточно материала для мата."
	if state.in_check():
		return "Шах! Ход %s." % color_genitive(state.turn)
	return "Ход %s." % color_genitive(state.turn)
