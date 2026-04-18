# board.gd
# Tabuleiro visual: instancia casas e peças, gerencia input de toque,
# e se comunica com o GameController para validar lances.

extends Node2D

const SQUARE_SIZE = 80
const C = preload("res://scripts/engine/constants.gd")

const SquareScene       = preload("res://scenes/board/square.tscn")
const PieceScene        = preload("res://scenes/board/piece.tscn")
const ExplosionScene    = preload("res://scenes/fx/capture_explosion.tscn")
const ComboTextScene    = preload("res://scenes/fx/combo_text.tscn")
const BackgroundScript  = preload("res://scenes/fx/background.gd")
const PromotionDialogScript = preload("res://scenes/ui/promotion_dialog.gd")

@onready var squares_node: Node2D = $Squares
@onready var pieces_node:  Node2D = $Pieces
@onready var fx_node:      Node2D = $FX
@onready var controller:   GameController = $GameController
@onready var hud = $HUD

# Temporização de partida
var _match_start_ticks: int = 0

# Estado de seleção
var _selected_row: int = -1
var _selected_col: int = -1
var _highlighted: Array = []      # Array de Vector2i com casas em destaque
var _piece_nodes: Dictionary = {} # Vector2i → Piece node
var _tooltip: Label = null
var _promotion_dialog: CanvasLayer = null


func _ready() -> void:
	_center_board()
	$NebulaBackground.visible = false
	_setup_background()
	_build_board()
	_create_tooltip()
	_create_promotion_dialog()
	controller.move_made.connect(_on_move_made)
	controller.game_over.connect(_on_game_over)
	controller.ai_thinking.connect(_on_ai_thinking)

	AudioManager.play_match_music()
	_match_start_ticks = Time.get_ticks_msec()

	if GameSettings.resume and controller.resume_game():
		pass
	else:
		controller.new_game(GameSettings.difficulty, C.WHITE, GameSettings.two_player)
		AudioManager.play_sfx("game_start")

	_sync_pieces()


func _setup_background() -> void:
	var bg = BackgroundScript.new()
	add_child(bg)
	move_child(bg, 0)
	bg.set_random_match_texture()


func _center_board() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	var board_px := float(SQUARE_SIZE * 8)
	var offset := Vector2((vp_size.x - board_px) / 2.0, (vp_size.y - board_px) / 2.0)
	squares_node.position = offset
	pieces_node.position  = offset
	fx_node.position      = offset


# Cria as 64 casas visuais.
func _build_board() -> void:
	for r in range(8):
		for c in range(8):
			var sq = SquareScene.instantiate()
			squares_node.add_child(sq)
			sq.setup(r, c)
			sq.clicked.connect(_on_square_clicked)
			sq.long_pressed.connect(_on_square_long_pressed)
			sq.long_press_released.connect(_on_square_long_press_released)


# Sincroniza os nós de peça com o estado atual do engine.
func _sync_pieces() -> void:
	for child in pieces_node.get_children():
		child.queue_free()
	_piece_nodes.clear()

	for r in range(8):
		for c in range(8):
			var piece = controller.state.board[r][c]
			if piece == C.EMPTY:
				continue
			_spawn_piece(piece, r, c)

	_update_check_visuals()


func _spawn_piece(piece: int, row: int, col: int) -> void:
	var p_type  = abs(piece)
	var p_color = C.WHITE if piece > 0 else C.BLACK
	var node = PieceScene.instantiate()
	pieces_node.add_child(node)
	node.setup(p_type, p_color, row, col)
	_piece_nodes[Vector2i(row, col)] = node


# Chamado quando o jogador clica em uma casa.
func _on_square_clicked(row: int, col: int) -> void:
	if controller.state == null:
		return

	# Cor ativa: em 2P é quem está no turno; em 1P é a cor do jogador humano
	var active_color := controller.state.turn if GameSettings.two_player \
						else controller.player_color

	# Em 1P bloqueia cliques quando é vez da IA
	if not GameSettings.two_player and controller.state.turn != controller.player_color:
		return

	var clicked = Vector2i(row, col)

	# --- Já tem uma peça selecionada ---
	if _selected_row >= 0:
		var from = Vector2i(_selected_row, _selected_col)

		if _is_highlighted(clicked):
			_execute_move(from, clicked)
			return

		var piece_at_click = controller.state.board[row][col]
		if piece_at_click != C.EMPTY and (C.WHITE if piece_at_click > 0 else C.BLACK) == active_color:
			_clear_highlights()
			_select(row, col)
			return

		_clear_highlights()
		return

	# --- Nenhuma peça selecionada: tenta selecionar ---
	var piece = controller.state.board[row][col]
	if piece == C.EMPTY:
		return
	if (C.WHITE if piece > 0 else C.BLACK) != active_color:
		return

	_select(row, col)


func _select(row: int, col: int) -> void:
	_selected_row = row
	_selected_col = col

	if _piece_nodes.has(Vector2i(row, col)):
		_piece_nodes[Vector2i(row, col)].set_selected(true)

	var moves = controller.get_legal_moves_for(row, col)
	for m in moves:
		var dest: Vector2i = m["to"]
		_highlighted.append(dest)
		_get_square(dest.x, dest.y).set_highlight(true)


func _clear_highlights() -> void:
	for pos in _highlighted:
		_get_square(pos.x, pos.y).set_highlight(false)
	_highlighted.clear()

	if _selected_row >= 0 and _piece_nodes.has(Vector2i(_selected_row, _selected_col)):
		_piece_nodes[Vector2i(_selected_row, _selected_col)].set_selected(false)

	_selected_row = -1
	_selected_col = -1


func _execute_move(from: Vector2i, to: Vector2i) -> void:
	_clear_highlights()

	var promotion = C.QUEEN
	var piece_at_from = controller.state.board[from.x][from.y]
	if abs(piece_at_from) == C.PAWN:
		var piece_color = C.WHITE if piece_at_from > 0 else C.BLACK
		var promo_row = C.WHITE_PROMOTION_ROW if piece_color == C.WHITE else C.BLACK_PROMOTION_ROW
		if to.x == promo_row:
			promotion = await _promotion_dialog.ask()

	controller.player_move(from, to, promotion)


func _create_promotion_dialog() -> void:
	_promotion_dialog = PromotionDialogScript.new()
	add_child(_promotion_dialog)


# Chamado pelo GameController após qualquer lance (jogador ou IA).
func _on_move_made(from: Vector2i, to: Vector2i, promotion: int) -> void:
	var had_capture = _piece_nodes.has(to)

	if _piece_nodes.has(from):
		var moving = _piece_nodes[from]
		_piece_nodes.erase(from)

		# Captura normal: explosão + remove nó
		if _piece_nodes.has(to):
			_spawn_explosion(_board_to_world(to))
			_piece_nodes[to].queue_free()
			_piece_nodes.erase(to)
			AudioManager.play_sfx("capture")
		else:
			AudioManager.play_sfx("move")

		moving.move_to(to.x, to.y)
		_piece_nodes[to] = moving

		if promotion != 0:
			moving.setup(promotion, moving.color, to.x, to.y)

	_handle_castling_visual(from, to)
	_handle_en_passant_visual(from, to, had_capture)
	_update_check_visuals()

	if GameSettings.two_player:
		hud.update_turn_label(controller.state.turn)

	# Som de xeque após atualizar os visuais
	if controller.state.is_in_check(controller.state.turn):
		AudioManager.play_sfx("check")


func _handle_castling_visual(from: Vector2i, to: Vector2i) -> void:
	var piece_now = controller.state.board[to.x][to.y]
	if abs(piece_now) != C.KING:
		return
	var col_diff = to.y - from.y
	if abs(col_diff) != 2:
		return

	var rook_from_col = 7 if col_diff > 0 else 0
	var rook_to_col   = 5 if col_diff > 0 else 3
	var rook_from = Vector2i(from.x, rook_from_col)
	var rook_to   = Vector2i(from.x, rook_to_col)

	if _piece_nodes.has(rook_from):
		var rook_node = _piece_nodes[rook_from]
		_piece_nodes.erase(rook_from)
		rook_node.move_to(rook_to.x, rook_to.y)
		_piece_nodes[rook_to] = rook_node


func _handle_en_passant_visual(from: Vector2i, to: Vector2i, had_normal_capture: bool) -> void:
	if had_normal_capture:
		return
	var piece = controller.state.board[to.x][to.y]
	if abs(piece) != C.PAWN:
		return
	if from.y == to.y:
		return
	# Peão capturado fica na linha de origem, coluna de destino
	var captured_pos = Vector2i(from.x, to.y)
	if _piece_nodes.has(captured_pos):
		_spawn_explosion(_board_to_world(captured_pos))
		_piece_nodes[captured_pos].queue_free()
		_piece_nodes.erase(captured_pos)


# Atualiza o shader de xeque no Rei da cor que está na vez.
func _update_check_visuals() -> void:
	for color in [C.WHITE, C.BLACK]:
		var king_pos = controller.state.find_king(color)
		if king_pos.x == -1:
			continue
		if _piece_nodes.has(king_pos):
			var in_check = controller.state.is_in_check(color)
			_piece_nodes[king_pos].set_in_check(in_check)


func _spawn_explosion(world_pos: Vector2) -> void:
	var fx = ExplosionScene.instantiate()
	fx_node.add_child(fx)
	fx.play(world_pos)


# Converte coordenada do tabuleiro para posição no mundo (centro da casa).
func _board_to_world(pos: Vector2i) -> Vector2:
	return Vector2(pos.y * SQUARE_SIZE + SQUARE_SIZE / 2.0,
				   (7 - pos.x) * SQUARE_SIZE + SQUARE_SIZE / 2.0)


func _on_game_over(result: String) -> void:
	var duration_sec: int = (Time.get_ticks_msec() - _match_start_ticks) / 1000
	var mode := "2player" if GameSettings.two_player else "classic"
	var color_str := ""
	var result_str := result
	if not GameSettings.two_player:
		color_str = "white" if controller.player_color == C.WHITE else "black"
		if result == "draw":
			result_str = "draw"
		elif result == color_str:
			result_str = "win"
		else:
			result_str = "loss"

	var date_str := Time.get_datetime_string_from_system(false, true).substr(0, 16)
	controller.save_manager.save_match({
		"date":       date_str,
		"mode":       mode,
		"difficulty": GameSettings.difficulty if not GameSettings.two_player else "",
		"color":      color_str,
		"result":     result_str,
		"moves":      controller.state.fullmove_number,
		"duration":   duration_sec,
		"score":      0,
		"wave":       0,
	})

	if result != "draw":
		AudioManager.play_sfx("checkmate")
	hud.show_game_over(result_str, controller.state.fullmove_number, duration_sec)


func _on_ai_thinking(is_thinking: bool) -> void:
	hud.set_thinking_indicator(is_thinking)


func _create_tooltip() -> void:
	_tooltip = Label.new()
	_tooltip.add_theme_color_override("font_color", Color("#00E5FF"))
	_tooltip.add_theme_color_override("font_outline_color", Color("#0A0F2C"))
	_tooltip.add_theme_constant_override("outline_size", 6)
	_tooltip.add_theme_font_size_override("font_size", 22)
	_tooltip.visible = false
	_tooltip.z_index = 100
	add_child(_tooltip)


func _on_square_long_pressed(row: int, col: int) -> void:
	if controller.state == null:
		return
	var piece: int = controller.state.board[row][col]
	if piece == C.EMPTY:
		return
	_show_piece_tooltip(row, col, C.get_piece_name(piece))


func _on_square_long_press_released(_row: int, _col: int) -> void:
	if _tooltip:
		_tooltip.visible = false


func _show_piece_tooltip(row: int, col: int, piece_name: String) -> void:
	if piece_name == "":
		return
	_tooltip.text = piece_name
	_tooltip.reset_size()
	var world := pieces_node.position + _board_to_world(Vector2i(row, col))
	_tooltip.position = Vector2(
		world.x - _tooltip.size.x / 2.0,
		world.y - SQUARE_SIZE / 2.0 - _tooltip.size.y - 8
	)
	_tooltip.visible = true


func _is_highlighted(pos: Vector2i) -> bool:
	return pos in _highlighted


func _get_square(row: int, col: int) -> Node2D:
	return squares_node.get_child(row * 8 + col)
