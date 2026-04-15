# power_manager.gd
# Gerencia poderes do jogador e tags de poder das peças inimigas.
# Herda Node — orquestrado pelo GalaxyController.

class_name PowerManager
extends Node

signal power_used(power_name: String)
signal enemy_powers_disabled(turns_remaining: int)

const C = preload("res://scripts/engine/constants.gd")

# Custos dos poderes do jogador (em score)
const POWER_COSTS = {
	"black_hole":     500,
	"quantum_shield": 300,
	"time_jump":      400,
	"emp_pulse":      600,
}

# Tags possíveis nas peças inimigas
const TAG_SHIELD    = "shield"     # int: hits restantes (começa em 1)
const TAG_GHOST     = "ghost"      # bool: pode atravessar 1x por turno
const TAG_REGEN     = "regen"      # int: turnos até ressurgir (0 = inativo)
const TAG_OVERLOAD  = "overload"   # bool: reduz combo ao capturar jogador
const TAG_EMP_IMMUNE = "emp_off"   # bool: poderes desativados pelo EMP

# Poderes do jogador disponíveis (desbloqueados por score)
var available_powers: Dictionary = {
	"black_hole":     false,
	"quantum_shield": false,
	"time_jump":      false,
	"emp_pulse":      false,
}

# Escudos quânticos ativos nas peças do jogador: Vector2i → true
var player_shields: Dictionary = {}

# Turnos restantes de EMP ativo
var emp_turns_remaining: int = 0

# Referência ao estado do tabuleiro (atualizada a cada turno)
var _state: BoardState = null
# Peças aguardando regeneração: Array de { piece: int, turns: int }
var _regen_queue: Array = []


func link_state(state: BoardState) -> void:
	_state = state


# Atualiza quais poderes estão desbloqueados conforme o score atual.
func update_unlocks(score: int) -> void:
	for power in POWER_COSTS:
		if score >= POWER_COSTS[power]:
			available_powers[power] = true


# Atribui tags aleatórias às peças inimigas para uma nova onda.
# intensity: 0..1 — quanto mais alta, mais tags e mais difíceis.
func assign_enemy_tags(intensity: float) -> void:
	if _state == null:
		return

	var possible_tags = [TAG_SHIELD, TAG_GHOST, TAG_REGEN, TAG_OVERLOAD]
	var rng = RandomNumberGenerator.new()
	rng.randomize()

	for r in range(8):
		for c in range(8):
			var piece = _state.board[r][c]
			if piece == C.EMPTY or piece > 0:
				continue  # Só peças inimigas (negativas)

			# Probabilidade base de receber uma tag
			if rng.randf() > intensity:
				continue

			var tag = possible_tags[rng.randi() % possible_tags.size()]
			var pos = Vector2i(r, c)
			if not _state.piece_tags.has(pos):
				_state.piece_tags[pos] = {}

			match tag:
				TAG_SHIELD:   _state.piece_tags[pos][TAG_SHIELD]   = 1
				TAG_GHOST:    _state.piece_tags[pos][TAG_GHOST]     = true
				TAG_REGEN:    _state.piece_tags[pos][TAG_REGEN]     = 0
				TAG_OVERLOAD: _state.piece_tags[pos][TAG_OVERLOAD]  = true


# Verifica se uma peça inimiga capturada tem Escudo.
# Retorna true se o escudo absorveu o golpe (captura bloqueada).
func check_shield(pos: Vector2i) -> bool:
	if _state == null or not _state.piece_tags.has(pos):
		return false
	var tags = _state.piece_tags[pos]
	if not tags.has(TAG_SHIELD) or emp_turns_remaining > 0:
		return false
	tags[TAG_SHIELD] -= 1
	if tags[TAG_SHIELD] <= 0:
		tags.erase(TAG_SHIELD)
	return true  # Captura bloqueada


# Verifica se a peça capturada tem Regeneração e agenda o ressurgimento.
func check_regen(pos: Vector2i, piece: int) -> void:
	if _state == null or not _state.piece_tags.has(pos):
		return
	var tags = _state.piece_tags[pos]
	if not tags.has(TAG_REGEN) or emp_turns_remaining > 0:
		return
	_regen_queue.append({"piece": piece, "turns": 2, "tags": tags.duplicate()})


# Verifica se a peça inimiga que capturou uma peça do jogador tem Sobrecarga.
func check_overload(pos: Vector2i, score_mgr: ScoreManager) -> void:
	if _state == null or not _state.piece_tags.has(pos):
		return
	var tags = _state.piece_tags[pos]
	if tags.has(TAG_OVERLOAD) and emp_turns_remaining <= 0:
		score_mgr.apply_overload()


# Chamado ao final de cada turno inimigo para processar regeneração e EMP decay.
func on_turn_end() -> void:
	# Decai o EMP
	if emp_turns_remaining > 0:
		emp_turns_remaining -= 1
		enemy_powers_disabled.emit(emp_turns_remaining)

	# Processa fila de regeneração
	var still_waiting: Array = []
	for entry in _regen_queue:
		entry["turns"] -= 1
		if entry["turns"] <= 0:
			_respawn_piece(entry["piece"], entry["tags"])
		else:
			still_waiting.append(entry)
	_regen_queue = still_waiting


func _respawn_piece(piece: int, tags: Dictionary) -> void:
	if _state == null:
		return
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	# Tenta encontrar uma casa vazia para ressurgir
	var attempts = 0
	while attempts < 30:
		var r = rng.randi_range(4, 7)  # Metade do tabuleiro inimiga
		var c = rng.randi_range(0, 7)
		if _state.board[r][c] == C.EMPTY:
			_state.board[r][c] = piece
			if not tags.is_empty():
				_state.piece_tags[Vector2i(r, c)] = tags.duplicate()
			return
		attempts += 1


# ── Poderes do Jogador ──────────────────────────────────────────────────────

# Buraco Negro: remove uma peça inimiga aleatória.
# Retorna a posição removida ou Vector2i(-1,-1) se falhou.
func use_black_hole() -> Vector2i:
	if _state == null:
		return Vector2i(-1, -1)
	var enemies: Array = []
	for r in range(8):
		for c in range(8):
			if _state.board[r][c] < 0:
				enemies.append(Vector2i(r, c))
	if enemies.is_empty():
		return Vector2i(-1, -1)
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var target = enemies[rng.randi() % enemies.size()]
	_state.piece_tags.erase(target)
	_state.board[target.x][target.y] = C.EMPTY
	power_used.emit("black_hole")
	return target


# Escudo Quântico: protege uma peça do jogador da próxima captura.
func use_quantum_shield(pos: Vector2i) -> void:
	player_shields[pos] = true
	power_used.emit("quantum_shield")


# Verifica se uma peça do jogador tem escudo e o consome.
# Checa tanto o escudo quântico (botão) quanto tags coletadas do tabuleiro.
func consume_player_shield(pos: Vector2i) -> bool:
	if player_shields.has(pos):
		player_shields.erase(pos)
		return true
	if _state != null and _state.piece_tags.has(pos):
		var tags = _state.piece_tags[pos]
		if tags.has(TAG_SHIELD):
			tags[TAG_SHIELD] -= 1
			if tags[TAG_SHIELD] <= 0:
				tags.erase(TAG_SHIELD)
			return true
	return false


# Salto Temporal: retorna o estado anterior (o GalaxyController fornece o histórico).
# Retorna true se pode ser usado.
func can_use_time_jump(history_size: int) -> bool:
	return history_size >= 2


func use_time_jump() -> void:
	power_used.emit("time_jump")


# Pulso EMP: desativa todos os poderes inimigos por 1 turno.
func use_emp_pulse() -> void:
	emp_turns_remaining = 1
	power_used.emit("emp_pulse")
	enemy_powers_disabled.emit(emp_turns_remaining)
