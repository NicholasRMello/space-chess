# galaxy_controller.gd
# Modo Galáxia: sobrevivência infinita.
# Jogador começa com Rei + 3 Peões + 2 Bispos + 2 Cavalos (dispersos até fileira 3).
# Inimigos surgem progressivamente e perseguem o Rei.
# Peças aliadas e power-ups aparecem no tabuleiro para o jogador coletar movendo uma peça até eles.

class_name GalaxyController
extends Node

const C = preload("res://scripts/engine/constants.gd")

# ── Sinais ────────────────────────────────────────────────────────────────────
signal move_made(from: Vector2i, to: Vector2i, promotion: int)
signal game_over(result: String)
signal score_changed(score: int)
signal combo_changed(combo: int)
signal combo_decayed()
signal ai_thinking(is_thinking: bool)
signal piece_shielded(pos: Vector2i)
signal piece_respawned(pos: Vector2i)
signal capture_earned(pos: Vector2i, points: int)
signal difficulty_changed(level: int)             # 0=Recruta 1=Soldado 2=Comandante 3=Almirante
signal stage_changed(stage_in_level: int)         # 0-2 dentro do nível atual
signal game_started()                             # Novo jogo — reset visual completo
signal board_synced()                   # Peça adicionada mid-game — resync visual
signal enemy_spawned(pos: Vector2i)
signal rescue_spawned(pos: Vector2i, piece_type: int)
signal rescue_collected(pos: Vector2i, piece_type: int)
signal powerup_spawned(pos: Vector2i, power_name: String)
signal powerup_collected(pos: Vector2i, power_name: String)
signal enemy_powers_disabled(turns: int)  # Mantido para compatibilidade com HUD

# ── Posição inicial do jogador (WHITE) ────────────────────────────────────────
# Rei(6) em e1, Cavalos(2) em b1/g1, Bispos(3) em c2/f2, Peões(1) em a3/d3/g3
const PLAYER_START: Array = [
	[0, 2, 0, 0, 6, 0, 2, 0],   # row 0
	[0, 0, 3, 0, 0, 3, 0, 0],   # row 1
	[1, 0, 0, 1, 0, 0, 1, 0],   # row 2
]

# ── Escalamento de dificuldade ────────────────────────────────────────────────
# 10 estágios internos antes de atingir o topo.
# Cada estágio requer matar KILLS_PER_STAGE inimigos.
# A cada STAGES_PER_LEVEL estágios, avança um nível de dificuldade.
#
#  Estágios 0-2  → Recruta    (30 kills para sair)
#  Estágios 3-5  → Soldado    (mais 30 kills)
#  Estágios 6-8  → Comandante (mais 30 kills)
#  Estágio  9+   → Almirante  (nunca termina)
const KILLS_PER_STAGE  = 10   # Inimigos necessários para avançar um estágio
const STAGES_PER_LEVEL = 3    # Estágios por nível de dificuldade
const DIFFICULTY_NAMES = ["recruta", "soldado", "comandante", "almirante"]

# Turnos entre cada evento de spawn por nível de dificuldade
const ENEMY_SPAWN_EVERY   = [5, 4, 3, 2]
const RESCUE_SPAWN_EVERY  = [8, 7, 6, 5]
const POWERUP_SPAWN_EVERY = [22, 18, 15, 12]   # Mais raro — maior valor estratégico

# Pool de peças inimigas por nível (tipo absoluto; serão negativas no tabuleiro)
const ENEMY_POOL = [
	[1, 1, 2, 2, 3],     # recruta:    2× Peão, 2× Cavalo, Bispo
	[1, 2, 2, 3, 3],     # soldado:    Peão, 2× Cavalo, 2× Bispo
	[1, 2, 3, 4, 4],     # comandante: Peão, Cavalo, Bispo, 2× Torre
	[2, 3, 4, 4, 5],     # almirante:  Cavalo, Bispo, 2× Torre, Rainha
]

# Raridade das peças de resgate [tipo, peso]
const RESCUE_RARITY = [
	[1, 50],  # Peão      — comum
	[2, 20],  # Cavalo    — incomum
	[3, 20],  # Bispo     — incomum
	[4,  8],  # Torre     — raro
	[5,  2],  # Rainha    — rarísssima
]

# Power-ups disponíveis no tabuleiro
const POWERUP_POOL = ["shield", "ghost", "regen"]

# ── Estado ────────────────────────────────────────────────────────────────────
var player_color: int    = C.WHITE
var _game_active: bool   = false
var _state: BoardState   = null
var _ai_thread: Thread   = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _player_turn_count: int = 0
var _difficulty_level:  int = 0
var _current_stage:     int = 0   # 0-9+ (estágio absoluto)
var _total_kills:       int = 0   # Total de inimigos eliminados

var _enemy_counter:   int = 0
var _rescue_counter:  int = 0
var _powerup_counter: int = 0

# Marcadores no tabuleiro (não estão no board_state.board)
var _rescue_squares:  Dictionary = {}   # Vector2i → int (piece_type)
var _powerup_squares: Dictionary = {}   # Vector2i → String (power_name)

var score_manager: ScoreManager = null
var power_manager: PowerManager = null


func _ready() -> void:
	_rng.randomize()

	score_manager = ScoreManager.new()
	score_manager.score_changed.connect(func(s): score_changed.emit(s))
	score_manager.combo_changed.connect(func(c): combo_changed.emit(c))
	score_manager.combo_decayed.connect(func():   combo_decayed.emit())
	add_child(score_manager)

	power_manager = PowerManager.new()
	power_manager.enemy_powers_disabled.connect(func(t): enemy_powers_disabled.emit(t))
	add_child(power_manager)


# ── Início de jogo ─────────────────────────────────────────────────────────────

func new_galaxy_game(p_player_color: int = C.WHITE) -> void:
	player_color        = p_player_color
	_player_turn_count  = 0
	_difficulty_level   = 0
	_current_stage      = 0
	_total_kills        = 0
	_enemy_counter      = 0
	_rescue_counter     = 0
	_powerup_counter    = 0
	_rescue_squares.clear()
	_powerup_squares.clear()
	_game_active = true

	score_manager.total_score = 0
	score_manager.reset_combo()

	_state = _build_start_state()
	power_manager.link_state(_state)

	game_started.emit()
	difficulty_changed.emit(_difficulty_level)

	# Spawn dois inimigos iniciais para começar a pressão
	_try_spawn_enemy()
	_try_spawn_enemy()
	board_synced.emit()


func _build_start_state() -> BoardState:
	var s = BoardState.new()
	for r in range(8):
		for c in range(8):
			s.board[r][c] = C.EMPTY
	s.castling_rights   = {"K": false, "Q": false, "k": false, "q": false}
	s.en_passant_target = null
	s.halfmove_clock    = 0
	s.fullmove_number   = 1
	s.piece_tags.clear()
	s.turn = C.WHITE

	for r in range(PLAYER_START.size()):
		for c in range(8):
			var val = PLAYER_START[r][c]
			if val != 0:
				s.board[r][c] = val  # positivo = branco
	return s


# ── Turno do jogador ───────────────────────────────────────────────────────────

func player_move(from: Vector2i, to: Vector2i, promotion: int = C.QUEEN) -> bool:
	if not _game_active or _state.turn != player_color:
		return false

	var legal = MoveGenerator.get_legal_moves(_state)
	var move  = _find_move(legal, from, to, promotion)
	if move.is_empty():
		return false

	var captured    = _state.board[to.x][to.y]
	var is_capture  = captured != C.EMPTY and captured < 0  # só captura inimigos

	# Verifica escudo na peça inimiga capturada
	if is_capture and power_manager.check_shield(to):
		piece_shielded.emit(to)
		_state.apply_move(move)
		move_made.emit(from, to, move.get("promotion", 0))
		_post_player_move(to)
		return true

	# Registra Regeneração da peça capturada antes de remover do board
	if is_capture:
		power_manager.check_regen(to, captured)

	_state.apply_move(move)
	move_made.emit(from, to, move.get("promotion", 0))

	if is_capture:
		_register_kill()
		var earned = score_manager.register_capture(abs(captured), _difficulty_level + 1)
		capture_earned.emit(to, earned)
		AudioManager.play_sfx("capture")
		if score_manager.combo >= 2:
			AudioManager.play_sfx("combo")
		# Reforços serão gerenciados em _on_ai_move_ready quando a IA não tiver lances

	_post_player_move(to)
	return true


func _post_player_move(landing_pos: Vector2i) -> void:
	_check_collectibles(landing_pos)
	_player_turn_count += 1
	# Spawn acontece APÓS a IA jogar — inimigos recém-nascidos não atacam no mesmo turno
	_trigger_ai_move()


# ── Spawning ───────────────────────────────────────────────────────────────────

func _process_spawn_counters() -> void:
	_enemy_counter   += 1
	_rescue_counter  += 1
	_powerup_counter += 1

	if _enemy_counter >= ENEMY_SPAWN_EVERY[_difficulty_level]:
		_enemy_counter = 0
		_try_spawn_enemy()

	if _rescue_counter >= RESCUE_SPAWN_EVERY[_difficulty_level]:
		_rescue_counter = 0
		_try_spawn_rescue()

	if _powerup_counter >= POWERUP_SPAWN_EVERY[_difficulty_level]:
		_powerup_counter = 0
		_try_spawn_powerup()


func _try_spawn_enemy() -> void:
	var pool       = ENEMY_POOL[_difficulty_level]
	var piece_type = pool[_rng.randi() % pool.size()]
	var candidates = _empty_squares_in_rows(5, 7)

	if candidates.is_empty():
		return

	# Evita spawn que dá xeque imediato ao Rei do jogador
	var king_pos  = _state.find_king(player_color)
	var safe_list = candidates.filter(
		func(p): return not _gives_immediate_check(p, piece_type, king_pos)
	)
	if not safe_list.is_empty():
		candidates = safe_list

	var pos: Vector2i = candidates[_rng.randi() % candidates.size()]
	_state.board[pos.x][pos.y] = -piece_type

	# Chance de tag por dificuldade
	var tag_chance = 0.1 * _difficulty_level
	if _difficulty_level >= 1 and _rng.randf() < tag_chance:
		var tags = [PowerManager.TAG_SHIELD, PowerManager.TAG_GHOST,
					PowerManager.TAG_REGEN,  PowerManager.TAG_OVERLOAD]
		var tag  = tags[_rng.randi() % tags.size()]
		if not _state.piece_tags.has(pos):
			_state.piece_tags[pos] = {}
		_state.piece_tags[pos][tag] = (1 if tag == PowerManager.TAG_SHIELD else true)

	enemy_spawned.emit(pos)


func _gives_immediate_check(spawn_pos: Vector2i, piece_type: int, king_pos: Vector2i) -> bool:
	if king_pos.x == -1:
		return false
	_state.board[spawn_pos.x][spawn_pos.y] = -piece_type
	var in_check = _state.is_in_check(player_color)
	_state.board[spawn_pos.x][spawn_pos.y] = C.EMPTY
	return in_check


func _try_spawn_rescue() -> void:
	var piece_type = _weighted_rescue()
	var candidates: Array = []
	for r in range(0, 3):
		for c in range(8):
			var pos = Vector2i(r, c)
			if _state.board[r][c] == C.EMPTY \
			and not _rescue_squares.has(pos) \
			and not _powerup_squares.has(pos):
				candidates.append(pos)
	if candidates.is_empty():
		return
	var pos: Vector2i = candidates[_rng.randi() % candidates.size()]
	_rescue_squares[pos] = piece_type
	rescue_spawned.emit(pos, piece_type)


func _try_spawn_powerup() -> void:
	var power      = POWERUP_POOL[_rng.randi() % POWERUP_POOL.size()]
	var candidates: Array = []
	for r in range(2, 6):
		for c in range(8):
			var pos = Vector2i(r, c)
			if _state.board[r][c] == C.EMPTY \
			and not _rescue_squares.has(pos) \
			and not _powerup_squares.has(pos):
				candidates.append(pos)
	if candidates.is_empty():
		return
	var pos: Vector2i = candidates[_rng.randi() % candidates.size()]
	_powerup_squares[pos] = power
	powerup_spawned.emit(pos, power)


func _weighted_rescue() -> int:
	var total = 0
	for entry in RESCUE_RARITY:
		total += entry[1]
	var r   = _rng.randi() % total
	var acc = 0
	for entry in RESCUE_RARITY:
		acc += entry[1]
		if r < acc:
			return entry[0]
	return 1


# ── Coleta de itens ────────────────────────────────────────────────────────────

func _check_collectibles(pos: Vector2i) -> void:
	if _rescue_squares.has(pos):
		var piece_type = _rescue_squares[pos]
		_rescue_squares.erase(pos)
		# Limpa o marcador ANTES de sincronizar o tabuleiro
		rescue_collected.emit(pos, piece_type)
		_place_rescue_piece(piece_type)   # Emite board_synced após limpeza do marcador
		AudioManager.play_sfx("powerup")

	if _powerup_squares.has(pos):
		var power = _powerup_squares[pos]
		_powerup_squares.erase(pos)
		# Aplica tag à peça que coletou
		if not _state.piece_tags.has(pos):
			_state.piece_tags[pos] = {}
		_state.piece_tags[pos][power] = (1 if power == "shield" else true)
		powerup_collected.emit(pos, power)
		AudioManager.play_sfx("powerup")


func _place_rescue_piece(piece_type: int) -> void:
	var candidates: Array = []
	for r in range(0, 3):
		for c in range(8):
			var pos = Vector2i(r, c)
			if _state.board[r][c] == C.EMPTY and not _rescue_squares.has(pos):
				candidates.append(pos)
	if candidates.is_empty():
		return
	var pos: Vector2i = candidates[_rng.randi() % candidates.size()]
	_state.board[pos.x][pos.y] = piece_type
	board_synced.emit()


# ── IA ─────────────────────────────────────────────────────────────────────────

func _trigger_ai_move() -> void:
	if not _game_active:
		return
	ai_thinking.emit(true)
	_ai_thread = Thread.new()
	_ai_thread.start(_ai_worker.bind(_state.clone(), DIFFICULTY_NAMES[_difficulty_level]))


func _ai_worker(state_copy: BoardState, difficulty: String) -> void:
	var move = AIMinimax.get_best_move(state_copy, difficulty)
	call_deferred("_on_ai_move_ready", move)


func _on_ai_move_ready(move: Dictionary) -> void:
	if _ai_thread != null:
		_ai_thread.wait_to_finish()
		_ai_thread = null

	ai_thinking.emit(false)

	if not _game_active:
		return

	if move.is_empty():
		# Sem lances: spawna inimigos e devolve turno ao jogador.
		# Inimigos nascidos aqui só agem no próximo turno da IA.
		_process_spawn_counters()
		if not _has_enemies():
			_spawn_reinforcements()
		if _state.turn != player_color:
			_state.turn = player_color
		return

	var from     = move["from"]
	var to       = move["to"]
	var captured = _state.board[to.x][to.y]

	# Escudo de peça do jogador sendo capturada
	if captured > 0 and power_manager.consume_player_shield(to):
		piece_shielded.emit(to)
		_state.apply_move(move)
		move_made.emit(from, to, move.get("promotion", 0))
		power_manager.on_turn_end()
		power_manager.link_state(_state)
		_process_spawn_counters()
		_check_game_over_after_ai()
		return

	# Inimigo capturou uma peça do jogador → combo quebra
	if captured > 0:
		score_manager.reset_combo()
		power_manager.check_overload(from, score_manager)

	_state.apply_move(move)
	move_made.emit(from, to, move.get("promotion", 0))
	power_manager.on_turn_end()
	power_manager.link_state(_state)
	# Spawn após IA jogar: inimigos recém-nascidos só agem no próximo turno
	_process_spawn_counters()
	_check_game_over_after_ai()


func _check_game_over_after_ai() -> void:
	# Rei capturado diretamente
	if _state.find_king(player_color).x == -1:
		_on_player_defeat()
		return
	# Xeque-mate ou afogamento — em modo survival, qualquer fim de jogo é derrota
	var result = MoveGenerator.get_game_result(_state)
	if result != "" and result != ("white" if player_color == C.WHITE else "black"):
		_on_player_defeat()


func _on_player_defeat() -> void:
	_game_active = false
	score_manager.reset_combo()
	game_over.emit("player_lose")


# ── Sistema de estágios e dificuldade ─────────────────────────────────────────

func _register_kill() -> void:
	_total_kills += 1
	var new_stage = _total_kills / KILLS_PER_STAGE
	if new_stage != _current_stage:
		_current_stage = new_stage
		_on_stage_advanced()


func _on_stage_advanced() -> void:
	# Calcula o nível de dificuldade pelo estágio atual
	var new_level = clampi(_current_stage / STAGES_PER_LEVEL, 0, 3)
	var stage_in_level = _current_stage % STAGES_PER_LEVEL

	stage_changed.emit(stage_in_level)

	if new_level != _difficulty_level:
		_difficulty_level = new_level
		difficulty_changed.emit(_difficulty_level)


func get_stage_in_level() -> int:
	if _difficulty_level >= 3:
		return -1   # Almirante não tem estágio máximo
	return _current_stage % STAGES_PER_LEVEL


# ── Helpers ────────────────────────────────────────────────────────────────────

func get_legal_moves_for(row: int, col: int) -> Array:
	if _state == null:
		return []
	var all_moves = MoveGenerator.get_legal_moves(_state)
	var result    = []
	for m in all_moves:
		if m["from"] == Vector2i(row, col):
			result.append(m)
	return result


func get_rescue_squares() -> Dictionary:
	return _rescue_squares


func get_powerup_squares() -> Dictionary:
	return _powerup_squares


func _empty_squares_in_rows(row_from: int, row_to: int) -> Array:
	var result: Array = []
	for r in range(row_from, row_to + 1):
		for c in range(8):
			var pos = Vector2i(r, c)
			if _state.board[r][c] == C.EMPTY \
			and not _rescue_squares.has(pos) \
			and not _powerup_squares.has(pos):
				result.append(pos)
	return result


func _has_enemies() -> bool:
	for r in range(8):
		for c in range(8):
			if _state.board[r][c] < 0:
				return true
	return false


func _spawn_reinforcements() -> void:
	# Quantidade cresce com a dificuldade: 2 no recruta até 4 no almirante
	var count = 2 + _difficulty_level
	for i in range(count):
		_try_spawn_enemy()
	board_synced.emit()


func _find_move(legal: Array, from: Vector2i, to: Vector2i, promotion: int) -> Dictionary:
	for m in legal:
		if m["from"] == from and m["to"] == to:
			if m.has("promotion"):
				if m["promotion"] == promotion:
					return m
			else:
				return m
	return {}


# Mantido para compatibilidade com HUD (poderes via botão desabilitados no novo modo)
func use_power(_power_name: String) -> bool:
	return false


func use_quantum_shield_on(_pos: Vector2i) -> void:
	pass
