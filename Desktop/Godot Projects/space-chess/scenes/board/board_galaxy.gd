# board_galaxy.gd
# Tabuleiro do Modo Galáxia: renderiza peças, marcadores de resgate e power-ups.

extends Node2D

const SQUARE_SIZE = 80
const C = preload("res://scripts/engine/constants.gd")

const SquareScene       = preload("res://scenes/board/square.tscn")
const PieceScene        = preload("res://scenes/board/piece.tscn")
const ExplosionScene    = preload("res://scenes/fx/capture_explosion.tscn")
const BackgroundScript  = preload("res://scenes/fx/background.gd")
const PromotionDialogScript = preload("res://scenes/ui/promotion_dialog.gd")

# Nomes dos power-ups para exibição
const POWERUP_LABELS = {
	"shield": "🛡",
	"ghost":  "👻",
	"regen":  "♻",
}

# Nomes das peças para label de resgate
const PIECE_NAMES = {1: "P", 2: "N", 3: "B", 4: "R", 5: "Q"}

@onready var squares_node: Node2D           = $Squares
@onready var pieces_node:  Node2D           = $Pieces
@onready var fx_node:      Node2D           = $FX
@onready var markers_node: Node2D           = $Markers
@onready var galaxy:       GalaxyController = $GalaxyController
@onready var hud                            = $HUD

var _match_start_ticks: int  = 0
var _selected_row: int       = -1
var _selected_col: int       = -1
var _highlighted: Array      = []
var _piece_nodes: Dictionary = {}
var _tag_indicators: Dictionary  = {}   # Vector2i → Label
var _marker_nodes:   Dictionary  = {}   # Vector2i → Node2D (rescue/powerup)
var _tooltip:        Label       = null
var _promotion_dialog: CanvasLayer = null


func _ready() -> void:
	_center_board()
	$NebulaBackground.visible = false
	_setup_background()
	_build_board()
	_create_tooltip()
	_create_promotion_dialog()

	galaxy.move_made.connect(_on_move_made)
	galaxy.game_over.connect(_on_game_over)
	galaxy.game_started.connect(_on_game_started)
	galaxy.board_synced.connect(_on_board_synced)
	galaxy.ai_thinking.connect(_on_ai_thinking)
	galaxy.piece_shielded.connect(_on_piece_shielded)
	galaxy.piece_respawned.connect(_on_piece_respawned)
	galaxy.enemy_spawned.connect(_on_enemy_spawned)
	galaxy.rescue_spawned.connect(_on_rescue_spawned)
	galaxy.rescue_collected.connect(_on_rescue_collected)
	galaxy.powerup_spawned.connect(_on_powerup_spawned)
	galaxy.powerup_collected.connect(_on_powerup_collected)

	hud.link_controller(galaxy)
	galaxy.new_galaxy_game(C.WHITE)
	AudioManager.play_match_music()
	AudioManager.play_sfx("game_start")
	_match_start_ticks = Time.get_ticks_msec()


func _setup_background() -> void:
	var bg = BackgroundScript.new()
	add_child(bg)
	move_child(bg, 0)
	bg.set_random_match_texture()


func _center_board() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	var board_px         := float(SQUARE_SIZE * 8)
	var offset           := Vector2((vp_size.x - board_px) / 2.0, (vp_size.y - board_px) / 2.0)
	squares_node.position = offset
	pieces_node.position  = offset
	fx_node.position      = offset
	markers_node.position = offset


func _build_board() -> void:
	for r in range(8):
		for c in range(8):
			var sq = SquareScene.instantiate()
			squares_node.add_child(sq)
			sq.setup(r, c)
			sq.clicked.connect(_on_square_clicked)
			sq.long_pressed.connect(_on_square_long_pressed)
			sq.long_press_released.connect(_on_square_long_press_released)


# ── Sync de peças ──────────────────────────────────────────────────────────────

func _sync_pieces() -> void:
	for child in pieces_node.get_children():
		child.queue_free()
	_piece_nodes.clear()

	for child in _tag_indicators.values():
		child.queue_free()
	_tag_indicators.clear()

	for r in range(8):
		for c in range(8):
			var piece = galaxy._state.board[r][c]
			if piece == C.EMPTY:
				continue
			_spawn_piece(piece, r, c)
			_update_tag_indicator(Vector2i(r, c))

	_update_check_visuals()


func _spawn_piece(piece: int, row: int, col: int) -> void:
	var p_type  = abs(piece)
	var p_color = C.WHITE if piece > 0 else C.BLACK
	var node    = PieceScene.instantiate()
	pieces_node.add_child(node)
	node.setup(p_type, p_color, row, col)
	_piece_nodes[Vector2i(row, col)] = node


# ── Marcadores de resgate e power-up ──────────────────────────────────────────

func _spawn_rescue_marker(pos: Vector2i, piece_type: int) -> void:
	_clear_marker(pos)

	var container = Node2D.new()
	markers_node.add_child(container)
	# Container alinhado com o canto superior-esquerdo da casa
	container.position = _board_to_world(pos) - Vector2(SQUARE_SIZE / 2.0, SQUARE_SIZE / 2.0)

	# Fundo verde suave — IGNORE para não bloquear cliques no tabuleiro
	var bg = ColorRect.new()
	bg.color        = Color(0.0, 1.0, 0.4, 0.18)
	bg.size         = Vector2(SQUARE_SIZE, SQUARE_SIZE)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(bg)

	# Sprite real da peça semitransparente
	# setup() posiciona por row/col; sobrescrevemos para o centro da casa
	var piece_node = PieceScene.instantiate()
	container.add_child(piece_node)
	piece_node.setup(piece_type, C.WHITE, 0, 0)
	piece_node.position   = Vector2(SQUARE_SIZE / 2.0, SQUARE_SIZE / 2.0)
	piece_node.modulate   = Color(0.4, 1.0, 0.6, 0.55)   # Verde translúcido

	# Pulsação suave no fundo
	var tween = container.create_tween().set_loops()
	tween.tween_property(bg, "color:a", 0.38, 0.55)
	tween.tween_property(bg, "color:a", 0.08, 0.55)

	_marker_nodes[pos] = container


func _spawn_powerup_marker(pos: Vector2i, power_name: String) -> void:
	_clear_marker(pos)

	var container = Node2D.new()
	markers_node.add_child(container)
	container.position = _board_to_world(pos) - Vector2(SQUARE_SIZE / 2.0, SQUARE_SIZE / 2.0)

	# Fundo pulsante ciano — mouse_filter IGNORE para não bloquear cliques
	var bg = ColorRect.new()
	bg.color        = Color(0.0, 0.898, 1.0, 0.3)
	bg.size         = Vector2(SQUARE_SIZE, SQUARE_SIZE)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(bg)

	# Ícone do power-up
	var lbl = Label.new()
	lbl.text         = POWERUP_LABELS.get(power_name, "★")
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.position = Vector2(SQUARE_SIZE / 2.0 - 14, SQUARE_SIZE / 2.0 - 16)
	container.add_child(lbl)

	# Pulsação
	var tween = container.create_tween().set_loops()
	tween.tween_property(bg, "color:a", 0.6, 0.6)
	tween.tween_property(bg, "color:a", 0.15, 0.6)

	_marker_nodes[pos] = container


func _clear_marker(pos: Vector2i) -> void:
	if _marker_nodes.has(pos):
		_marker_nodes[pos].queue_free()
		_marker_nodes.erase(pos)


func _clear_all_markers() -> void:
	for node in _marker_nodes.values():
		node.queue_free()
	_marker_nodes.clear()


# ── Input ──────────────────────────────────────────────────────────────────────

func _on_square_clicked(row: int, col: int) -> void:
	if galaxy._state == null:
		return

	if galaxy._state.turn != galaxy.player_color:
		return

	var clicked = Vector2i(row, col)

	if _selected_row >= 0:
		var from = Vector2i(_selected_row, _selected_col)

		if _is_highlighted(clicked):
			_execute_move(from, clicked)
			return

		var piece = galaxy._state.board[row][col]
		if piece != C.EMPTY and (C.WHITE if piece > 0 else C.BLACK) == galaxy.player_color:
			_clear_highlights()
			_select(row, col)
			return

		_clear_highlights()
		return

	var piece = galaxy._state.board[row][col]
	if piece == C.EMPTY:
		return
	if (C.WHITE if piece > 0 else C.BLACK) != galaxy.player_color:
		return
	_select(row, col)


func _select(row: int, col: int) -> void:
	_selected_row = row
	_selected_col = col
	if _piece_nodes.has(Vector2i(row, col)):
		_piece_nodes[Vector2i(row, col)].set_selected(true)
	var moves = galaxy.get_legal_moves_for(row, col)
	for m in moves:
		var dest: Vector2i = m["to"]
		_highlighted.append(dest)
		_get_square(dest.x, dest.y).set_highlight(true)


func _clear_highlights() -> void:
	for p in _highlighted:
		_get_square(p.x, p.y).set_highlight(false)
	_highlighted.clear()
	if _selected_row >= 0 and _piece_nodes.has(Vector2i(_selected_row, _selected_col)):
		_piece_nodes[Vector2i(_selected_row, _selected_col)].set_selected(false)
	_selected_row = -1
	_selected_col = -1


func _execute_move(from: Vector2i, to: Vector2i) -> void:
	_clear_highlights()
	var promotion = C.QUEEN
	var piece_at  = galaxy._state.board[from.x][from.y]
	if abs(piece_at) == C.PAWN:
		var piece_color = C.WHITE if piece_at > 0 else C.BLACK
		var promo_row = C.WHITE_PROMOTION_ROW if piece_color == C.WHITE else C.BLACK_PROMOTION_ROW
		if to.x == promo_row:
			promotion = await _promotion_dialog.ask()
	galaxy.player_move(from, to, promotion)


func _create_promotion_dialog() -> void:
	_promotion_dialog = PromotionDialogScript.new()
	add_child(_promotion_dialog)


# ── Callbacks de sinais ────────────────────────────────────────────────────────

func _on_game_started() -> void:
	_clear_highlights()
	_clear_all_markers()
	_sync_pieces()


func _on_board_synced() -> void:
	_sync_pieces()


func _on_enemy_spawned(pos: Vector2i) -> void:
	if galaxy._state == null:
		return
	var piece = galaxy._state.board[pos.x][pos.y]
	if piece == C.EMPTY:
		return
	_spawn_piece(piece, pos.x, pos.y)
	_update_tag_indicator(pos)
	_spawn_explosion(_board_to_world(pos))


func _on_rescue_spawned(pos: Vector2i, piece_type: int) -> void:
	_spawn_rescue_marker(pos, piece_type)


func _on_rescue_collected(pos: Vector2i, _piece_type: int) -> void:
	_clear_marker(pos)
	# A peça resgatada é colocada via board_synced


func _on_powerup_spawned(pos: Vector2i, power_name: String) -> void:
	_spawn_powerup_marker(pos, power_name)


func _on_powerup_collected(pos: Vector2i, _power_name: String) -> void:
	_clear_marker(pos)
	_update_tag_indicator(pos)


func _on_move_made(from: Vector2i, to: Vector2i, promotion: int) -> void:
	var had_capture = _piece_nodes.has(to)

	if _piece_nodes.has(from):
		var moving = _piece_nodes[from]
		_piece_nodes.erase(from)

		if _piece_nodes.has(to):
			_spawn_explosion(_board_to_world(to))
			_piece_nodes[to].queue_free()
			_piece_nodes.erase(to)

		moving.move_to(to.x, to.y)
		_piece_nodes[to] = moving

		if promotion != 0:
			moving.setup(promotion, moving.color, to.x, to.y)

	_handle_castling_visual(from, to)
	_handle_en_passant_visual(from, to, had_capture)

	_update_tag_indicator(from)
	_update_tag_indicator(to)
	_update_check_visuals()


func _on_ai_thinking(is_thinking: bool) -> void:
	hud.set_thinking_indicator(is_thinking)


func _on_piece_shielded(pos: Vector2i) -> void:
	if _piece_nodes.has(pos):
		var node  = _piece_nodes[pos]
		var tween = create_tween()
		tween.tween_property(node, "modulate", Color(2.0, 2.0, 2.0), 0.1)
		tween.tween_property(node, "modulate", Color(1.0, 1.0, 1.0), 0.3)
	_update_tag_indicator(pos)


func _on_piece_respawned(pos: Vector2i) -> void:
	if galaxy._state == null:
		return
	var piece = galaxy._state.board[pos.x][pos.y]
	if piece != C.EMPTY:
		_spawn_piece(piece, pos.x, pos.y)
		_update_tag_indicator(pos)
		_spawn_explosion(_board_to_world(pos))


func _on_game_over(result: String) -> void:
	var duration_sec: int = (Time.get_ticks_msec() - _match_start_ticks) / 1000
	hud.show_game_over_galaxy(result, galaxy.score_manager.total_score, galaxy._player_turn_count, duration_sec)

	var date_str := Time.get_datetime_string_from_system(false, true).substr(0, 16)
	var save_mgr  = SaveManager.new()
	save_mgr.save_match({
		"date":       date_str,
		"mode":       "galaxy",
		"difficulty": GalaxyController.DIFFICULTY_NAMES[galaxy._difficulty_level],
		"color":      "white",
		"result":     result,
		"moves":      galaxy._player_turn_count,
		"duration":   duration_sec,
		"score":      galaxy.score_manager.total_score,
		"wave":       galaxy._player_turn_count,
	})
	save_mgr.free()


# ── Visuais auxiliares ─────────────────────────────────────────────────────────

func _handle_castling_visual(from: Vector2i, to: Vector2i) -> void:
	if galaxy._state == null:
		return
	var piece_now = galaxy._state.board[to.x][to.y]
	if abs(piece_now) != C.KING:
		return
	var col_diff = to.y - from.y
	if abs(col_diff) != 2:
		return
	var rook_from_col = 7 if col_diff > 0 else 0
	var rook_to_col   = 5 if col_diff > 0 else 3
	var rook_from     = Vector2i(from.x, rook_from_col)
	var rook_to       = Vector2i(from.x, rook_to_col)
	if _piece_nodes.has(rook_from):
		var rook_node = _piece_nodes[rook_from]
		_piece_nodes.erase(rook_from)
		rook_node.move_to(rook_to.x, rook_to.y)
		_piece_nodes[rook_to] = rook_node


func _handle_en_passant_visual(from: Vector2i, to: Vector2i, had_normal_capture: bool) -> void:
	if had_normal_capture:
		return
	if galaxy._state == null:
		return
	var piece = galaxy._state.board[to.x][to.y]
	if abs(piece) != C.PAWN or from.y == to.y:
		return
	var captured_pos = Vector2i(from.x, to.y)
	if _piece_nodes.has(captured_pos):
		_spawn_explosion(_board_to_world(captured_pos))
		_piece_nodes[captured_pos].queue_free()
		_piece_nodes.erase(captured_pos)


func _update_check_visuals() -> void:
	for color in [C.WHITE, C.BLACK]:
		if galaxy._state == null:
			return
		var king_pos = galaxy._state.find_king(color)
		if king_pos.x == -1:
			continue
		if _piece_nodes.has(king_pos):
			_piece_nodes[king_pos].set_in_check(galaxy._state.is_in_check(color))


func _update_tag_indicator(pos: Vector2i) -> void:
	if _tag_indicators.has(pos):
		_tag_indicators[pos].queue_free()
		_tag_indicators.erase(pos)

	if galaxy._state == null or not galaxy._state.piece_tags.has(pos):
		return

	var tags = galaxy._state.piece_tags[pos]
	if tags.is_empty():
		return

	var icons = []
	if tags.has(PowerManager.TAG_SHIELD):   icons.append("🛡")
	if tags.has(PowerManager.TAG_GHOST):    icons.append("👻")
	if tags.has(PowerManager.TAG_REGEN):    icons.append("♻")
	if tags.has(PowerManager.TAG_OVERLOAD): icons.append("⚡")
	if icons.is_empty():
		return

	var lbl = Label.new()
	lbl.text = "".join(icons)
	lbl.position = Vector2(pos.y * SQUARE_SIZE, (7 - pos.x) * SQUARE_SIZE)
	lbl.add_theme_font_size_override("font_size", 14)
	pieces_node.add_child(lbl)
	_tag_indicators[pos] = lbl


func _spawn_explosion(world_pos: Vector2) -> void:
	var fx = ExplosionScene.instantiate()
	fx_node.add_child(fx)
	fx.play(world_pos)


func _board_to_world(pos: Vector2i) -> Vector2:
	return Vector2(pos.y * SQUARE_SIZE + SQUARE_SIZE / 2.0,
				   (7 - pos.x) * SQUARE_SIZE + SQUARE_SIZE / 2.0)


func _is_highlighted(pos: Vector2i) -> bool:
	return pos in _highlighted


func _get_square(row: int, col: int) -> Node2D:
	return squares_node.get_child(row * 8 + col)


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
	if galaxy._state == null:
		return
	var piece: int = galaxy._state.board[row][col]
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
