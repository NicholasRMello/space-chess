# game_controller.gd
# Orquestra turnos, modos de jogo, vitória/derrota e integração com a cena do tabuleiro.
# Herda Node — ponte entre o engine puro e a UI.

class_name GameController
extends Node

const C = preload("res://scripts/engine/constants.gd")

signal move_made(from: Vector2i, to: Vector2i, promotion: int)
signal game_over(result: String)   # "white", "black", "draw"
signal ai_thinking(is_thinking: bool)

# Configuração da partida
var difficulty: String = "soldado"   # recruta | soldado | comandante | almirante
var player_color: int = C.WHITE
var two_player: bool = false         # true = 2 jogadores humanos, sem IA

# Estado
var state: BoardState = null
var save_manager: SaveManager = null
var _ai_thread: Thread = null
var _game_active: bool = false


func _ready() -> void:
	save_manager = SaveManager.new()
	add_child(save_manager)


# Inicia uma nova partida. Chame isto ao entrar na cena do tabuleiro.
func new_game(p_difficulty: String = "soldado", p_player_color: int = C.WHITE, p_two_player: bool = false) -> void:
	difficulty = p_difficulty
	player_color = p_player_color
	two_player = p_two_player
	state = BoardState.new()
	_game_active = true
	save_manager.delete_save()

	# IA joga primeiro apenas no modo single-player
	if not two_player and state.turn != player_color:
		_trigger_ai_move()


# Retoma uma partida salva. Retorna false se não houver save.
func resume_game() -> bool:
	if not save_manager.has_saved_game():
		return false
	var data = save_manager.load_game()
	if data.is_empty():
		return false

	difficulty = data.get("difficulty", "soldado")
	player_color = data.get("player_color", C.WHITE)
	state = BoardState.new()
	state.from_fen(data.get("fen", ""))
	_game_active = true

	if state.turn != player_color:
		_trigger_ai_move()
	return true


# Chamado pela cena quando o jogador tenta fazer um lance.
func player_move(from: Vector2i, to: Vector2i, promotion: int = C.QUEEN) -> bool:
	if not _game_active:
		return false
	# Em 2P qualquer cor joga no seu turno; em 1P só o jogador humano
	if not two_player and state.turn != player_color:
		return false

	var moving_color: int  = state.turn
	var was_in_check: bool = state.is_in_check(moving_color)

	# Valida o lance — em xeque aceita pseudo-legais; caso contrário só legais
	var moves: Array
	if was_in_check:
		moves = MoveGenerator.get_pseudo_legal_moves(state)
	else:
		moves = MoveGenerator.get_legal_moves(state)

	var move: Dictionary = _find_move(moves, from, to, promotion)
	if move.is_empty():
		return false

	# Aplica o lance
	var promo: int = move.get("promotion", 0)
	state.apply_move(move)
	move_made.emit(move["from"], move["to"], promo)

	# Se o jogador estava em xeque e ainda está após o lance → derrota imediata
	if was_in_check and state.is_in_check(moving_color):
		_game_active = false
		save_manager.delete_save()
		var loser_result: String = "black" if moving_color == C.WHITE else "white"
		game_over.emit(loser_result)
		return true

	# Verificação normal de fim de jogo (xeque-mate, afogamento, etc.)
	var game_result: String = MoveGenerator.get_game_result(state)
	if game_result != "":
		_game_active = false
		save_manager.delete_save()
		game_over.emit(game_result)
		return true

	# Salva progresso e passa a vez para a IA se necessário
	save_manager.save_game({
		"fen": state.to_fen(),
		"difficulty": difficulty,
		"player_color": player_color,
	})
	if not two_player and state.turn != player_color:
		_trigger_ai_move()

	return true


# Retorna os movimentos disponíveis para a peça em (row, col).
# Quando o próprio Rei está em xeque, retorna pseudo-legais (sem filtro de xeque)
# para que o jogador possa escolher qualquer movimento — se errar, perde.
func get_legal_moves_for(row: int, col: int) -> Array:
	if state == null:
		return []
	var in_check: bool = state.is_in_check(state.turn)
	var all_moves: Array
	if in_check:
		all_moves = MoveGenerator.get_pseudo_legal_moves(state)
	else:
		all_moves = MoveGenerator.get_legal_moves(state)
	var result := []
	for m in all_moves:
		if m["from"] == Vector2i(row, col):
			result.append(m)
	return result


func _apply_and_notify(move: Dictionary) -> void:
	var promo = move.get("promotion", 0)
	state.apply_move(move)
	move_made.emit(move["from"], move["to"], promo)

	# Verifica fim de jogo
	var result = MoveGenerator.get_game_result(state)
	if result != "":
		_game_active = false
		save_manager.delete_save()
		game_over.emit(result)
		return

	# Salva progresso
	save_manager.save_game({
		"fen": state.to_fen(),
		"difficulty": difficulty,
		"player_color": player_color,
	})

	# Vez da IA (apenas no modo single-player)
	if not two_player and state.turn != player_color:
		_trigger_ai_move()


func _trigger_ai_move() -> void:
	ai_thinking.emit(true)
	# Roda a IA em thread para não travar a UI
	_ai_thread = Thread.new()
	_ai_thread.start(_ai_worker.bind(state.clone()))


func _ai_worker(state_copy: BoardState) -> void:
	var move = AIMinimax.get_best_move(state_copy, difficulty)
	call_deferred("_on_ai_move_ready", move)


func _on_ai_move_ready(move: Dictionary) -> void:
	if _ai_thread != null:
		_ai_thread.wait_to_finish()
		_ai_thread = null

	ai_thinking.emit(false)

	if move.is_empty() or not _game_active:
		return

	_apply_and_notify(move)


func _find_move(legal: Array, from: Vector2i, to: Vector2i, promotion: int) -> Dictionary:
	for m in legal:
		if m["from"] == from and m["to"] == to:
			# Para promoção, verifica o tipo escolhido
			if m.has("promotion"):
				if m["promotion"] == promotion:
					return m
			else:
				return m
	return {}
