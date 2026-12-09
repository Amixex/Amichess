extends Control
## Экран партии «вдвоём на одном телефоне»: доска 2D, статус, превращение пешки.

const ChessGame = preload("res://scripts/chess/chess_game.gd")
const ChessState = preload("res://scripts/chess/chess_state.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")

const MENU_SCENE := "res://scenes/main_menu.tscn"

var game = null
var board_view = null
var status_label: Label = null
var promo_overlay: Control = null
var _promo_from: int = -1
var _promo_to: int = -1


func _ready() -> void:
	_build_ui()
	_new_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_to_menu()


# ---------- Построение интерфейса ----------

func _make_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(callback)
	return b


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.105, 0.165, 0.255)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	margin.add_child(row)

	board_view = BoardView.new()
	board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.square_tapped.connect(_on_square_tapped)
	row.add_child(board_view)

	var side_panel := VBoxContainer.new()
	side_panel.custom_minimum_size = Vector2(300, 0)
	side_panel.add_theme_constant_override("separation", 12)
	row.add_child(side_panel)

	var title := Label.new()
	title.text = "Вдвоём на одном телефоне"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.957, 0.914, 0.804))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_panel.add_child(title)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 30)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_panel.add_child(status_label)

	var hint := Label.new()
	hint.text = "Нажмите на фигуру, затем на клетку, куда хотите пойти."
	hint.add_theme_font_size_override("font_size", 18)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_panel.add_child(hint)

	side_panel.add_child(_make_button("Новая партия", _new_game))
	side_panel.add_child(_make_button("Повернуть доску", _flip_board))
	side_panel.add_child(_make_button("В меню", _to_menu))

	_build_promo_overlay()


func _build_promo_overlay() -> void:
	promo_overlay = Control.new()
	promo_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	promo_overlay.visible = false
	add_child(promo_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	promo_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	promo_overlay.add_child(center)

	var panel := PanelContainer.new()
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	var label := Label.new()
	label.text = "Во что превратить пешку?"
	label.add_theme_font_size_override("font_size", 28)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	for pair in [["Ферзь", ChessState.QUEEN], ["Ладья", ChessState.ROOK], ["Слон", ChessState.BISHOP], ["Конь", ChessState.KNIGHT]]:
		var b := _make_button(pair[0], _on_promo_chosen.bind(pair[1]))
		b.custom_minimum_size = Vector2(130, 64)
		buttons.add_child(b)


# ---------- Логика экрана ----------

func _new_game() -> void:
	game = ChessGame.new()
	promo_overlay.visible = false
	board_view.set_game(game)
	_refresh()


func _flip_board() -> void:
	board_view.flipped = not board_view.flipped
	board_view.queue_redraw()


func _to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _refresh() -> void:
	status_label.text = game.status_text()
	if game.is_over():
		status_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	else:
		status_label.remove_theme_color_override("font_color")
	board_view.queue_redraw()


func _on_square_tapped(sq: int) -> void:
	if game.is_over() or promo_overlay.visible:
		return
	if board_view.selected >= 0 and board_view.targets.has(sq):
		_try_move(board_view.selected, sq)
		return
	var p: int = game.state.board[sq]
	if p != 0 and (p > 0) == (game.state.turn > 0):
		board_view.selected = sq
		board_view.targets = game.targets_from(sq)
	else:
		board_view.selected = -1
		board_view.targets = []
	board_view.queue_redraw()


func _try_move(from_sq: int, to_sq: int) -> void:
	var options: Array = game.find_moves(from_sq, to_sq)
	if options.is_empty():
		return
	if ChessState.move_promo(options[0]) != 0:
		_promo_from = from_sq
		_promo_to = to_sq
		promo_overlay.visible = true
		return
	_play(options[0])


func _on_promo_chosen(piece_type: int) -> void:
	promo_overlay.visible = false
	for m in game.find_moves(_promo_from, _promo_to):
		if ChessState.move_promo(m) == piece_type:
			_play(m)
			return


func _play(move: int) -> void:
	game.play(move)
	board_view.selected = -1
	board_view.targets = []
	_refresh()
