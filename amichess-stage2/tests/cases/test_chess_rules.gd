extends "res://tests/test_case.gd"

const ChessState = preload("res://scripts/chess/chess_state.gd")
const ChessGame = preload("res://scripts/chess/chess_game.gd")


func _uci_list(game) -> Array:
	var res: Array = []
	for m in game.legal:
		res.append(ChessState.move_to_uci(m))
	return res


func _play_all(game, moves: Array) -> bool:
	for m in moves:
		if not game.play_uci(m):
			return false
	return true


func test_fen_roundtrip() -> void:
	var st = ChessState.new()
	check(st.load_fen(ChessState.START_FEN), "FEN читается")
	check_eq(st.to_fen(), ChessState.START_FEN, "FEN записывается обратно")
	var kiwi := "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"
	st.load_fen(kiwi)
	check_eq(st.to_fen(), kiwi, "FEN kiwipete")
	check(not st.load_fen("мусор"), "Неверный FEN отвергается")


func test_uci_roundtrip() -> void:
	var m: int = ChessState.make_move(ChessState.name_to_square("e7"), ChessState.name_to_square("e8"), ChessState.QUEEN)
	check_eq(ChessState.move_to_uci(m), "e7e8q", "Превращение в ферзя записывается как e7e8q")
	check_eq(ChessState.square_name(0), "a1", "a1")
	check_eq(ChessState.square_name(63), "h8", "h8")


func test_start_moves_and_knight_jump() -> void:
	var g = ChessGame.new()
	check_eq(g.legal.size(), 20, "20 ходов в начале")
	var knight_moves: Array = []
	for u in _uci_list(g):
		if u.begins_with("b1"):
			knight_moves.append(u)
	knight_moves.sort()
	check_eq(knight_moves, ["b1a3", "b1c3"], "Конь прыгает через свои пешки")


func test_illegal_move_rejected() -> void:
	var g = ChessGame.new()
	check(not g.play_uci("e2e5"), "e2e5 запрещён")
	check(not g.play_uci("e7e5"), "Нельзя ходить за чёрных при ходе белых")
	check_eq(g.state.turn, ChessState.WHITE, "Очередь хода не передана")
	check(g.play_uci("e2e4"), "e2e4 разрешён")
	check_eq(g.state.turn, ChessState.BLACK, "Очередь перешла к чёрным")


func test_fools_mate() -> void:
	var g = ChessGame.new()
	check(_play_all(g, ["f2f3", "e7e5", "g2g4", "d8h4"]), "Ходы дурацкого мата сыграны")
	check_eq(g.outcome, ChessGame.CHECKMATE, "Мат")
	check_eq(g.winner, ChessState.BLACK, "Победили чёрные")
	check(not g.play_uci("a2a3"), "После мата ходы запрещены")


func test_back_rank_mate_white() -> void:
	var g = ChessGame.new("6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1")
	check(g.play_uci("a1a8"), "Ладья на a8")
	check_eq(g.outcome, ChessGame.CHECKMATE, "Мат по последней горизонтали")
	check_eq(g.winner, ChessState.WHITE, "Победили белые")


func test_stalemate() -> void:
	var g = ChessGame.new("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")
	check_eq(g.outcome, ChessGame.STALEMATE, "Пат")
	check_eq(g.winner, 0, "При пате нет победителя")


func test_check_status() -> void:
	var g = ChessGame.new()
	check(_play_all(g, ["e2e4", "f7f6", "d1h5"]), "Ходы сыграны")
	check(g.state.in_check(), "Чёрным шах")
	check(g.status_text().begins_with("Шах"), "Статус начинается со слова «Шах»")
	check_eq(g.outcome, ChessGame.ONGOING, "Это не мат: можно ответить g6")


func test_pinned_piece_cannot_move() -> void:
	var g = ChessGame.new("4r1k1/8/8/8/8/8/4N3/4K3 w - - 0 1")
	for u in _uci_list(g):
		check(not u.begins_with("e2"), "Связанный конь не ходит: %s" % u)
	check_eq(g.legal.size(), 4, "Остаются только 4 хода короля")


func test_castling_both_sides() -> void:
	var g = ChessGame.new("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1")
	var ms: Array = _uci_list(g)
	check(ms.has("e1g1"), "Короткая рокировка доступна")
	check(ms.has("e1c1"), "Длинная рокировка доступна")
	check(g.play_uci("e1g1"), "Рокировка сыграна")
	check_eq(g.state.board[ChessState.name_to_square("g1")], ChessState.KING, "Король на g1")
	check_eq(g.state.board[ChessState.name_to_square("f1")], ChessState.ROOK, "Ладья на f1")
	check_eq(g.state.board[ChessState.name_to_square("h1")], 0, "h1 свободна")


func test_castling_queenside_moves_rook() -> void:
	var g = ChessGame.new("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1")
	check(g.play_uci("e1c1"), "Длинная рокировка сыграна")
	check_eq(g.state.board[ChessState.name_to_square("c1")], ChessState.KING, "Король на c1")
	check_eq(g.state.board[ChessState.name_to_square("d1")], ChessState.ROOK, "Ладья на d1")
	check_eq(g.state.board[ChessState.name_to_square("a1")], 0, "a1 свободна")


func test_castling_blocked_by_attack() -> void:
	var g = ChessGame.new("4kr2/8/8/8/8/8/8/R3K2R w KQ - 0 1")
	var ms: Array = _uci_list(g)
	check(not ms.has("e1g1"), "Нельзя рокироваться через битое поле f1")
	check(ms.has("e1c1"), "Длинная рокировка при этом возможна")


func test_no_castling_out_of_check() -> void:
	var g = ChessGame.new("4r1k1/8/8/8/8/8/8/R3K2R w KQ - 0 1")
	var ms: Array = _uci_list(g)
	check(not ms.has("e1g1") and not ms.has("e1c1"), "Под шахом рокировка запрещена")


func test_castling_rights_lost() -> void:
	var g = ChessGame.new("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
	check(g.play_uci("h1h2"), "Ладья h1 пошла")
	check(g.state.to_fen().contains(" Qkq "), "Права белых на короткую рокировку потеряны: %s" % g.state.to_fen())
	check(g.play_uci("e8e7"), "Король чёрных пошёл")
	check(g.state.to_fen().contains(" Q- ") or g.state.to_fen().contains(" Q "), "Права чёрных потеряны: %s" % g.state.to_fen())


func test_en_passant() -> void:
	var g = ChessGame.new()
	check(_play_all(g, ["e2e4", "a7a6", "e4e5", "d7d5"]), "Подготовка")
	check(_uci_list(g).has("e5d6"), "Взятие на проходе доступно")
	check(g.is_en_passant(ChessState.name_to_square("e5"), ChessState.name_to_square("d6")), "e5d6 — взятие на проходе")
	check(g.play_uci("e5d6"), "Взятие сыграно")
	check_eq(g.state.board[ChessState.name_to_square("d5")], 0, "Пешка d5 снята с доски")
	check_eq(g.last_captured, ChessState.PAWN, "Записано, что взята пешка")


func test_en_passant_expires() -> void:
	var g = ChessGame.new()
	check(_play_all(g, ["e2e4", "a7a6", "e4e5", "d7d5", "h2h3", "a6a5"]), "Подготовка")
	check(not _uci_list(g).has("e5d6"), "Через ход взятие на проходе уже недоступно")


func test_en_passant_pinned_is_illegal() -> void:
	var g = ChessGame.new("8/8/8/KPp4r/8/8/8/7k w - c6 0 1")
	check(not _uci_list(g).has("b5c6"), "Взятие на проходе, открывающее шах королю, запрещено")


func test_promotion_choices() -> void:
	var g = ChessGame.new("8/P6k/8/8/8/8/8/K7 w - - 0 1")
	var from_a7: Array = []
	for u in _uci_list(g):
		if u.begins_with("a7"):
			from_a7.append(u)
	from_a7.sort()
	check_eq(from_a7, ["a7a8b", "a7a8n", "a7a8q", "a7a8r"], "Четыре варианта превращения")
	check(not g.play_uci("a7a8"), "Без указания фигуры превращение не играется")
	check(g.play_uci("a7a8n"), "Превращение в коня")
	check_eq(g.state.board[ChessState.name_to_square("a8")], ChessState.KNIGHT, "На a8 белый конь")


func test_promotion_by_capture() -> void:
	var g = ChessGame.new("1r5k/P7/8/8/8/8/8/K7 w - - 0 1")
	check(g.play_uci("a7b8q"), "Взятие с превращением")
	check_eq(g.state.board[ChessState.name_to_square("b8")], ChessState.QUEEN, "На b8 белый ферзь")
	check_eq(g.last_captured, ChessState.ROOK, "Взята ладья")


func test_insufficient_material() -> void:
	var cases := {
		"8/8/8/4k3/8/8/8/4K3 w - - 0 1": true,
		"8/8/8/4k3/8/8/8/3BK3 w - - 0 1": true,
		"8/8/8/4k3/8/8/8/3NK3 w - - 0 1": true,
		"5b1k/8/8/8/8/8/8/2B1K3 w - - 0 1": true,
		"5b1k/8/8/8/8/8/8/3BK3 w - - 0 1": false,
		"8/8/8/4k3/8/8/8/2NNK3 w - - 0 1": false,
		"8/8/8/4k3/8/8/4P3/4K3 w - - 0 1": false,
		"8/8/8/4k3/8/8/8/3RK3 w - - 0 1": false,
	}
	for fen in cases:
		var st = ChessState.new()
		st.load_fen(fen)
		check_eq(st.insufficient_material(), cases[fen], "Недостаток материала: %s" % fen)
	var g = ChessGame.new("8/8/8/4k3/8/8/8/4K3 w - - 0 1")
	check_eq(g.outcome, ChessGame.DRAW_MATERIAL, "Ничья по материалу объявляется сразу")


func test_threefold_repetition() -> void:
	var g = ChessGame.new()
	check(_play_all(g, ["g1f3", "g8f6", "f3g1", "f6g8"]), "Первый круг")
	check_eq(g.outcome, ChessGame.ONGOING, "Позиция встретилась второй раз, игра идёт")
	check(_play_all(g, ["g1f3", "g8f6", "f3g1", "f6g8"]), "Второй круг")
	check_eq(g.outcome, ChessGame.DRAW_REPETITION, "Троекратное повторение — ничья")


func test_fifty_move_rule() -> void:
	var g = ChessGame.new("4k3/8/8/8/8/8/8/R3K3 w - - 99 80")
	check_eq(g.outcome, ChessGame.ONGOING, "99 полуходов — игра идёт")
	check(g.play_uci("a1a2"), "Ход ладьёй")
	check_eq(g.outcome, ChessGame.DRAW_FIFTY, "100 полуходов без взятий и пешек — ничья")


func test_fifty_move_counter_resets() -> void:
	var g = ChessGame.new("4k3/8/8/8/8/8/P7/R3K3 w - - 50 80")
	check(g.play_uci("a2a3"), "Ход пешкой")
	check_eq(g.state.halfmove, 0, "Ход пешкой сбрасывает счётчик")


func test_mate_beats_fifty_move() -> void:
	var g = ChessGame.new("6k1/5ppp/8/8/8/8/8/R3K3 w - - 99 80")
	check(g.play_uci("a1a8"), "Мат на 100-м полуходе")
	check_eq(g.outcome, ChessGame.CHECKMATE, "Мат важнее ничьей по 50 ходам")
