# galaxy_controller.gd
# Orquestra o Modo Galáxia: ondas, poderes, score e integração com o engine de xadrez.
# Herda Node — gerencia GameController, ScoreManager e PowerManager como filhos.

class_name GalaxyController
extends Node

const C = preload("res://scripts/engine/constants.gd")

signal move_made(from: Vector2i, to: Vector2i, promotion: int)
signal game_over(result: String)         # "player_win", "player_lose"
signal wave_started(wave: int)
signal wave_cleared()
signal score_changed(score: int)
signal combo_changed(combo: int)
signal combo_decayed()
signal ai_thinking(is_thinking: bool)
signal power_used(power_name: String)
signal piece_shielded(pos: Vector2i)     # Escudo absorveu captura
signal piece_respawned(pos: Vector2i)    # Regeneração
signal capture_earned(pos: Vector2i, points: int)  # Para exibir combo text

# Profundidade da IA por faixa de ondas
const WAVE_DIFFICULTY = [
	[1, 3,  2],   # ondas 1-3:  depth 2
	[4, 6,  3],   # ondas 4-6:  depth 3
	[7, 9,  5],   # ondas 7-9:  depth 5
	[10, 99, 7],  # ondas 10+:  depth 7
]

# Intensidade de tags inimigos por onda (0..1)
func _wave_tag_intensity(wave: int) -> float:
	return clampf((wave - 1) * 0.08, 0.0, 0.75)

var current_wave: int = 1
var player_color: int = C.WHITE
var _game_active: bool = false

# Histórico de estados para Salto Temporal (máximo 5 entradas)
var _state_history: Array = []

var score_manager: ScoreManager
var power_manager: PowerManager
var _state: BoardState = null
var _ai_thread: Thread = null


func _ready() -> void:
	score_manager = ScoreManager.new()
	score_manager.score_changed.connect(func(s): score_changed.emit(s))
	score_manager.combo_changed.connect(func(c): combo_changed.emit(c))
	score_manager.combo_decayed.connect(func(): combo_decayed.emit())
	add_child(score_manager)

	power_manager = PowerManager.new()
	power_manager.power_used.connect(func(p): power_used.emit(p))
	power_manager.enemy_powers_disabled.connect(_on_enemy_powers_disabled)
	add_child(power_manager)


# Inicia uma nova partida no Modo Galáxia.
func new_galaxy_game(p_player_color: int = C.WHITE) -> void:
	player_color = p_player_color
	current_wave = 1
	_game_active = true
	score_manager.total_score = 0
	score_manager.reset_combo()
	_start_wave()


# ── Controle de Ondas ──────────────────────────────────────────────────────

func _start_wave() -> void:
	_state = BoardState.new()
	_state.piece_tags.clear()
	_state_history.clear()
	power_manager.link_state(_state)
	power_manager.assign_enemy_tags(_wave_tag_intensity(current_wave))
	power_manager.update_unlocks(score_manager.total_score)
	wave_started.emit(current_wave)

	if _state.turn != player_color:
		_trigger_ai_move()


func _get_ai_depth() -> int:
	for range_def in WAVE_DIFFICULTY:
		if current_wave >= range_def[0] and current_wave <= range_def[1]:
			return range_def[2]
	return 7


# ── Input do Jogador ───────────────────────────────────────────────────────

func player_move(from: Vector2i, to: Vector2i, promotion: int = C.QUEEN) -> bool:
	if not _game_active or _state.turn != player_color:
		return false

	var legal = MoveGenerator.get_legal_moves(_state)
	var move = _find_move(legal, from, to, promotion)
	if move.is_empty():
		return false

	_save_state_snapshot()

	var captured_piece = _state.board[to.x][to.y]
	var is_capture = captured_piece != C.EMPTY

	# Verifica escudo na peça capturada
	if is_capture and power_manager.check_shield(to):
		piece_shielded.emit(to)
		_state.apply_move(move)
		move_made.emit(from, to, promotion)
		_check_wave_clear()
		_trigger_ai_move()
		return true

	_apply_player_move(move, captured_piece)
	return true


func _apply_player_move(move: Dictionary, captured_piece: int) -> void:
	var to = move["to"]
	var is_capture = captured_piece != C.EMPTY

	_state.apply_move(move)
	move_made.emit(move["from"], to, move.get("promotion", 0))

	if is_capture:
		var piece_type = abs(captured_piece)
		var earned = score_manager.register_capture(piece_type, current_wave)
		capture_earned.emit(to, earned)
		AudioManager.play_sfx("capture")
		if score_manager.combo >= 2:
			AudioManager.play_sfx("combo")

	power_manager.update_unlocks(score_manager.total_score)

	if _check_wave_clear():
		return

	var result = MoveGenerator.get_game_result(_state)
	if result == "draw":
		_on_draw()
		return

	_trigger_ai_move()


func _check_wave_clear() -> bool:
	# Onda limpa se o Rei inimigo não tiver movimentos (xeque-mate) ou não existir mais peças
	var enemy_has_pieces = false
	for r in range(8):
		for c in range(8):
			if _state.board[r][c] < 0:
				enemy_has_pieces = true
				break

	if not enemy_has_pieces or MoveGenerator.is_checkmate(_state, -player_color):
		wave_cleared.emit()
		current_wave += 1
		power_manager.update_unlocks(score_manager.total_score)
		get_tree().create_timer(1.5).timeout.connect(_start_wave)
		return true
	return false


func get_legal_moves_for(row: int, col: int) -> Array:
	if _state == null:
		return []
	var all_moves = MoveGenerator.get_legal_moves(_state)
	var result = []
	for m in all_moves:
		if m["from"] == Vector2i(row, col):
			result.append(m)
	return result


# ── IA ────────────────────────────────────────────────────────────────────

func _trigger_ai_move() -> void:
	if not _game_active:
		return
	ai_thinking.emit(true)
	_ai_thread = Thread.new()
	_ai_thread.start(_ai_worker.bind(_state.clone(), _get_ai_depth()))


func _ai_worker(state_copy: BoardState, depth: int) -> void:
	# Usa dificuldade dinâmica baseada na profundidade da onda
	var difficulty = _depth_to_difficulty(depth)
	var move = AIMinimax.get_best_move(state_copy, difficulty)
	call_deferred("_on_ai_move_ready", move)


func _depth_to_difficulty(depth: int) -> String:
	match depth:
		2: return "recruta"
		3: return "soldado"
		5: return "comandante"
		_: return "almirante"


func _on_ai_move_ready(move: Dictionary) -> void:
	if _ai_thread != null:
		_ai_thread.wait_to_finish()
		_ai_thread = null

	ai_thinking.emit(false)

	if move.is_empty() or not _game_active:
		return

	var from = move["from"]
	var to   = move["to"]
	var captured = _state.board[to.x][to.y]

	# Verifica Escudo Quântico do jogador
	if captured != C.EMPTY and power_manager.consume_player_shield(to):
		_state.apply_move(move)
		move_made.emit(from, to, move.get("promotion", 0))
		power_manager.on_turn_end()
		_check_regen_after_ai(from, move)
		return

	# Verifica Sobrecarga inimiga ao capturar peça do jogador
	if captured > 0:
		power_manager.check_overload(from, score_manager)

	_state.apply_move(move)
	move_made.emit(from, to, move.get("promotion", 0))
	power_manager.on_turn_end()
	_check_regen_after_ai(from, move)

	# Verifica se o jogador foi derrotado (xeque-mate ou afogamento)
	var result = MoveGenerator.get_game_result(_state)
	if result != "":
		if result == "draw":
			_on_draw()
		else:
			_on_player_defeat()


func _check_regen_after_ai(_from: Vector2i, _move: Dictionary) -> void:
	# Regeneração já é gerenciada pelo PowerManager via on_turn_end
	# Sincroniza o estado linkado
	power_manager.link_state(_state)


# ── Poderes do Jogador ─────────────────────────────────────────────────────

func use_power(power_name: String) -> bool:
	if not power_manager.available_powers.get(power_name, false):
		return false
	var cost = PowerManager.POWER_COSTS.get(power_name, 9999)
	if score_manager.total_score < cost:
		return false

	score_manager.total_score -= cost
	score_changed.emit(score_manager.total_score)

	match power_name:
		"black_hole":
			var removed = power_manager.use_black_hole()
			if removed != Vector2i(-1, -1):
				move_made.emit(removed, removed, 0)  # Sinal para remover visualmente
		"emp_pulse":
			power_manager.use_emp_pulse()
		"time_jump":
			_do_time_jump()
		"quantum_shield":
			pass  # Jogador seleciona a peça depois via use_quantum_shield_on(pos)

	AudioManager.play_sfx("powerup")
	power_manager.update_unlocks(score_manager.total_score)
	return true


func use_quantum_shield_on(pos: Vector2i) -> void:
	power_manager.use_quantum_shield(pos)


func _do_time_jump() -> void:
	if not power_manager.can_use_time_jump(_state_history.size()):
		return
	# Volta 2 entradas (desfaz o último lance inimigo)
	var target_idx = _state_history.size() - 2
	if target_idx < 0:
		return
	_state = _state_history[target_idx].clone()
	power_manager.link_state(_state)
	_state_history = _state_history.slice(0, target_idx + 1)
	power_manager.use_time_jump()
	# Força re-sincronização visual
	wave_started.emit(current_wave)


func _save_state_snapshot() -> void:
	_state_history.append(_state.clone())
	if _state_history.size() > 5:
		_state_history.pop_front()


# ── Derrota / Empate ──────────────────────────────────────────────────────

func _on_player_defeat() -> void:
	_game_active = false
	score_manager.reset_combo()
	# Na Galáxia: derrota reinicia a onda sem zerar o score
	game_over.emit("player_lose")


func _on_draw() -> void:
	# Empate conta como vitória parcial — avança a onda
	wave_cleared.emit()
	current_wave += 1
	get_tree().create_timer(1.5).timeout.connect(_start_wave)


func _on_enemy_powers_disabled(turns: int) -> void:
	pass  # HUD reage via sinal


func _find_move(legal: Array, from: Vector2i, to: Vector2i, promotion: int) -> Dictionary:
	for m in legal:
		if m["from"] == from and m["to"] == to:
			if m.has("promotion"):
				if m["promotion"] == promotion:
					return m
			else:
				return m
	return {}
