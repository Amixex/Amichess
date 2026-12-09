extends RefCounted
## Шахматная позиция и правила движения фигур.
## Клетки: индекс = ряд * 8 + колонка, a1 = 0, h1 = 7, a8 = 56, h8 = 63.
## В board знак числа — цвет (белые > 0, чёрные < 0), модуль — тип фигуры.
## Ход — целое число, собирается через make_move().

const EMPTY := 0
const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6

const WHITE := 1
const BLACK := -1

# Особые типы хода
const F_NORMAL := 0
const F_DOUBLE := 1
const F_EP := 2
const F_CASTLE_K := 3
const F_CASTLE_Q := 4

# Права на рокировку (битовая маска)
const CR_WK := 1
const CR_WQ := 2
const CR_BK := 4
const CR_BQ := 8

const START_FEN := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

# Смещения вида [колонка, ряд]
const KNIGHT_D := [[1, 2], [2, 1], [2, -1], [1, -2], [-1, -2], [-2, -1], [-2, 1], [-1, 2]]
const KING_D := [[1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1], [0, -1], [1, -1]]
const BISHOP_D := [[1, 1], [1, -1], [-1, 1], [-1, -1]]
const ROOK_D := [[1, 0], [-1, 0], [0, 1], [0, -1]]

var board: PackedInt32Array = PackedInt32Array()
var turn: int = WHITE
var castling: int = 0
var ep: int = -1  # клетка, на которую можно взять на проходе, или -1
var halfmove: int = 0
var fullmove: int = 1


func _init() -> void:
	board.resize(64)
	board.fill(0)


# ---------- Ходы как числа ----------

static func make_move(from_sq: int, to_sq: int, promo: int = 0, flag: int = 0) -> int:
	return from_sq | (to_sq << 6) | (promo << 12) | (flag << 15)


static func move_from(m: int) -> int:
	return m & 63


static func move_to(m: int) -> int:
	return (m >> 6) & 63


static func move_promo(m: int) -> int:
	return (m >> 12) & 7


static func move_flag(m: int) -> int:
	return (m >> 15) & 7


static func square_name(sq: int) -> String:
	return char(97 + (sq & 7)) + str((sq >> 3) + 1)


static func name_to_square(s: String) -> int:
	if s.length() != 2:
		return -1
	var file: int = s.unicode_at(0) - 97
	var rank: int = s.unicode_at(1) - 49
	if file < 0 or file > 7 or rank < 0 or rank > 7:
		return -1
	return rank * 8 + file


static func move_to_uci(m: int) -> String:
	var s: String = square_name(move_from(m)) + square_name(move_to(m))
	var p: int = move_promo(m)
	if p != 0:
		s += "nbrq".substr(p - 2, 1)
	return s


# ---------- FEN ----------

func load_fen(fen: String) -> bool:
	var parts: PackedStringArray = fen.strip_edges().split(" ", false)
	if parts.size() < 4:
		return false
	var rows: PackedStringArray = parts[0].split("/")
	if rows.size() != 8:
		return false
	board.fill(0)
	for i in range(8):
		var rank: int = 7 - i
		var file: int = 0
		for ch in rows[i]:
			if ch.is_valid_int():
				file += int(ch)
			else:
				var t: int = _piece_from_char(ch)
				if t == 0 or file > 7:
					return false
				board[rank * 8 + file] = t
				file += 1
		if file != 8:
			return false
	if parts[1] == "w":
		turn = WHITE
	elif parts[1] == "b":
		turn = BLACK
	else:
		return false
	castling = 0
	for ch in parts[2]:
		if ch == "K":
			castling |= CR_WK
		elif ch == "Q":
			castling |= CR_WQ
		elif ch == "k":
			castling |= CR_BK
		elif ch == "q":
			castling |= CR_BQ
	ep = -1 if parts[3] == "-" else name_to_square(parts[3])
	halfmove = int(parts[4]) if parts.size() > 4 else 0
	fullmove = int(parts[5]) if parts.size() > 5 else 1
	return true


func _piece_from_char(ch: String) -> int:
	var t: int = 0
	var lower: String = ch.to_lower()
	if lower == "p":
		t = PAWN
	elif lower == "n":
		t = KNIGHT
	elif lower == "b":
		t = BISHOP
	elif lower == "r":
		t = ROOK
	elif lower == "q":
		t = QUEEN
	elif lower == "k":
		t = KING
	else:
		return 0
	return t if ch != lower else -t


func _char_for(p: int) -> String:
	var ch: String = "pnbrqk".substr(absi(p) - 1, 1)
	return ch.to_upper() if p > 0 else ch


func to_fen() -> String:
	var rows := PackedStringArray()
	for rank in range(7, -1, -1):
		var row: String = ""
		var empty: int = 0
		for file in range(8):
			var p: int = board[rank * 8 + file]
			if p == 0:
				empty += 1
			else:
				if empty > 0:
					row += str(empty)
					empty = 0
				row += _char_for(p)
		if empty > 0:
			row += str(empty)
		rows.append(row)
	var cr: String = ""
	if (castling & CR_WK) != 0:
		cr += "K"
	if (castling & CR_WQ) != 0:
		cr += "Q"
	if (castling & CR_BK) != 0:
		cr += "k"
	if (castling & CR_BQ) != 0:
		cr += "q"
	if cr == "":
		cr = "-"
	var ep_s: String = "-" if ep < 0 else square_name(ep)
	return "%s %s %s %s %d %d" % ["/".join(rows), "w" if turn == WHITE else "b", cr, ep_s, halfmove, fullmove]


func copy():
	var c = get_script().new()
	c.board = board.duplicate()
	c.turn = turn
	c.castling = castling
	c.ep = ep
	c.halfmove = halfmove
	c.fullmove = fullmove
	return c


# ---------- Атаки и шах ----------

func king_square(color: int) -> int:
	var target: int = KING * color
	for sq in range(64):
		if board[sq] == target:
			return sq
	return -1


func is_attacked(sq: int, by: int) -> bool:
	var f: int = sq & 7
	var r: int = sq >> 3
	# пешки: пешка цвета by, атакующая клетку, стоит на ряд «позади» неё
	var pr: int = r - by
	if pr >= 0 and pr < 8:
		for df in [-1, 1]:
			var pf: int = f + df
			if pf >= 0 and pf < 8 and board[pr * 8 + pf] == PAWN * by:
				return true
	for d in KNIGHT_D:
		var kf: int = f + d[0]
		var kr: int = r + d[1]
		if kf >= 0 and kf < 8 and kr >= 0 and kr < 8 and board[kr * 8 + kf] == KNIGHT * by:
			return true
	for d in KING_D:
		var gf: int = f + d[0]
		var gr: int = r + d[1]
		if gf >= 0 and gf < 8 and gr >= 0 and gr < 8 and board[gr * 8 + gf] == KING * by:
			return true
	for d in BISHOP_D:
		var bf: int = f + d[0]
		var br: int = r + d[1]
		while bf >= 0 and bf < 8 and br >= 0 and br < 8:
			var bp: int = board[br * 8 + bf]
			if bp != 0:
				if bp == BISHOP * by or bp == QUEEN * by:
					return true
				break
			bf += d[0]
			br += d[1]
	for d in ROOK_D:
		var rf: int = f + d[0]
		var rr: int = r + d[1]
		while rf >= 0 and rf < 8 and rr >= 0 and rr < 8:
			var rp: int = board[rr * 8 + rf]
			if rp != 0:
				if rp == ROOK * by or rp == QUEEN * by:
					return true
				break
			rf += d[0]
			rr += d[1]
	return false


func in_check() -> bool:
	var ksq: int = king_square(turn)
	if ksq < 0:
		return false
	return is_attacked(ksq, -turn)


# ---------- Генерация ходов ----------

func pseudo_moves() -> Array:
	var moves: Array = []
	var us: int = turn
	for sq in range(64):
		var p: int = board[sq]
		if p == 0 or (p > 0) != (us > 0):
			continue
		var t: int = absi(p)
		var f: int = sq & 7
		var r: int = sq >> 3
		if t == PAWN:
			_gen_pawn(moves, sq, f, r, us)
		elif t == KNIGHT:
			_gen_step(moves, sq, f, r, us, KNIGHT_D)
		elif t == KING:
			_gen_step(moves, sq, f, r, us, KING_D)
		elif t == BISHOP:
			_gen_slide(moves, sq, f, r, us, BISHOP_D)
		elif t == ROOK:
			_gen_slide(moves, sq, f, r, us, ROOK_D)
		elif t == QUEEN:
			_gen_slide(moves, sq, f, r, us, BISHOP_D)
			_gen_slide(moves, sq, f, r, us, ROOK_D)
	_gen_castling(moves, us)
	return moves


func _add_promos(moves: Array, from_sq: int, to_sq: int) -> void:
	for p in [QUEEN, ROOK, BISHOP, KNIGHT]:
		moves.append(make_move(from_sq, to_sq, p))


func _gen_pawn(moves: Array, sq: int, f: int, r: int, us: int) -> void:
	var promo_rank: int = 7 if us == WHITE else 0
	var start_rank: int = 1 if us == WHITE else 6
	var nr: int = r + us
	if nr < 0 or nr > 7:
		return
	var fwd: int = nr * 8 + f
	if board[fwd] == 0:
		if nr == promo_rank:
			_add_promos(moves, sq, fwd)
		else:
			moves.append(make_move(sq, fwd))
			if r == start_rank:
				var fwd2: int = (r + 2 * us) * 8 + f
				if board[fwd2] == 0:
					moves.append(make_move(sq, fwd2, 0, F_DOUBLE))
	for df in [-1, 1]:
		var nf: int = f + df
		if nf < 0 or nf > 7:
			continue
		var to_sq: int = nr * 8 + nf
		var target: int = board[to_sq]
		if target != 0 and (target > 0) != (us > 0):
			if nr == promo_rank:
				_add_promos(moves, sq, to_sq)
			else:
				moves.append(make_move(sq, to_sq))
		elif target == 0 and to_sq == ep:
			moves.append(make_move(sq, to_sq, 0, F_EP))


func _gen_step(moves: Array, sq: int, f: int, r: int, us: int, deltas: Array) -> void:
	for d in deltas:
		var nf: int = f + d[0]
		var nr: int = r + d[1]
		if nf < 0 or nf > 7 or nr < 0 or nr > 7:
			continue
		var target: int = board[nr * 8 + nf]
		if target == 0 or (target > 0) != (us > 0):
			moves.append(make_move(sq, nr * 8 + nf))


func _gen_slide(moves: Array, sq: int, f: int, r: int, us: int, dirs: Array) -> void:
	for d in dirs:
		var nf: int = f + d[0]
		var nr: int = r + d[1]
		while nf >= 0 and nf < 8 and nr >= 0 and nr < 8:
			var to_sq: int = nr * 8 + nf
			var target: int = board[to_sq]
			if target == 0:
				moves.append(make_move(sq, to_sq))
			else:
				if (target > 0) != (us > 0):
					moves.append(make_move(sq, to_sq))
				break
			nf += d[0]
			nr += d[1]


func _gen_castling(moves: Array, us: int) -> void:
	var base: int = 0 if us == WHITE else 56
	var k_right: int = CR_WK if us == WHITE else CR_BK
	var q_right: int = CR_WQ if us == WHITE else CR_BQ
	if (castling & (k_right | q_right)) == 0:
		return
	if board[base + 4] != KING * us:
		return
	if is_attacked(base + 4, -us):
		return
	var rook_p: int = ROOK * us
	if (castling & k_right) != 0 and board[base + 5] == 0 and board[base + 6] == 0 and board[base + 7] == rook_p:
		if not is_attacked(base + 5, -us) and not is_attacked(base + 6, -us):
			moves.append(make_move(base + 4, base + 6, 0, F_CASTLE_K))
	if (castling & q_right) != 0 and board[base + 1] == 0 and board[base + 2] == 0 and board[base + 3] == 0 and board[base] == rook_p:
		if not is_attacked(base + 3, -us) and not is_attacked(base + 2, -us):
			moves.append(make_move(base + 4, base + 2, 0, F_CASTLE_Q))


func legal_moves() -> Array:
	var res: Array = []
	var us: int = turn
	for m in pseudo_moves():
		var c = copy()
		c.apply(m)
		var ksq: int = c.king_square(us)
		if ksq < 0 or not c.is_attacked(ksq, -us):
			res.append(m)
	return res


# ---------- Выполнение хода ----------

func _castle_mask(sq: int) -> int:
	if sq == 0:
		return ~CR_WQ
	if sq == 7:
		return ~CR_WK
	if sq == 4:
		return ~(CR_WK | CR_WQ)
	if sq == 56:
		return ~CR_BQ
	if sq == 63:
		return ~CR_BK
	if sq == 60:
		return ~(CR_BK | CR_BQ)
	return -1


## Выполняет ход на этой позиции. Ход должен быть как минимум псевдолегальным.
func apply(m: int) -> void:
	var from_sq: int = move_from(m)
	var to_sq: int = move_to(m)
	var flag: int = move_flag(m)
	var promo: int = move_promo(m)
	var piece: int = board[from_sq]
	var color: int = turn
	var captured: int = board[to_sq]

	halfmove += 1
	if absi(piece) == PAWN or captured != 0:
		halfmove = 0

	board[to_sq] = piece
	board[from_sq] = 0
	var new_ep: int = -1
	if flag == F_EP:
		board[to_sq - 8 * color] = 0
		halfmove = 0
	elif flag == F_DOUBLE:
		new_ep = (from_sq + to_sq) >> 1
	elif flag == F_CASTLE_K:
		board[to_sq - 1] = board[to_sq + 1]
		board[to_sq + 1] = 0
	elif flag == F_CASTLE_Q:
		board[to_sq + 1] = board[to_sq - 2]
		board[to_sq - 2] = 0
	if promo != 0:
		board[to_sq] = promo * color

	castling &= _castle_mask(from_sq) & _castle_mask(to_sq)
	ep = new_ep
	if color == BLACK:
		fullmove += 1
	turn = -color


# ---------- Ключ позиции и материал ----------

func _ep_capture_possible() -> bool:
	for m in legal_moves():
		if move_flag(m) == F_EP:
			return true
	return false


## Ключ для подсчёта повторений: расстановка, очередь хода, рокировки, реальная возможность взятия на проходе.
func position_key() -> String:
	var ep_part: int = -1
	if ep >= 0 and _ep_capture_possible():
		ep_part = ep
	return "%s|%d|%d|%d" % [board.to_byte_array().hex_encode(), turn, castling, ep_part]


func insufficient_material() -> bool:
	var minors: Array = []
	for sq in range(64):
		var p: int = board[sq]
		if p == 0:
			continue
		var t: int = absi(p)
		if t == KING:
			continue
		if t == PAWN or t == ROOK or t == QUEEN:
			return false
		minors.append([t, ((sq >> 3) + (sq & 7)) & 1])
	if minors.size() <= 1:
		return true
	# остались только слоны, и все стоят на полях одного цвета
	var first_color: int = minors[0][1]
	for mn in minors:
		if mn[0] != BISHOP or mn[1] != first_color:
			return false
	return true


# ---------- Perft (для тестов) ----------

func perft(depth: int) -> int:
	if depth == 0:
		return 1
	var moves: Array = legal_moves()
	if depth == 1:
		return moves.size()
	var total: int = 0
	for m in moves:
		var c = copy()
		c.apply(m)
		total += c.perft(depth - 1)
	return total
