# move_generator.gd
# Gera todos os movimentos legais para um estado de tabuleiro.
# Sem herança de Node — classe pura.

class_name MoveGenerator

const C = preload("res://scripts/engine/constants.gd")


# Retorna todos os movimentos legais (que não deixam o próprio Rei em xeque)
# para a cor cujo turno é 'state.turn'.
static func get_legal_moves(state: BoardState) -> Array:
	var pseudo = _get_pseudo_legal_moves(state, state.turn)
	var legal = []
	for move in pseudo:
		var copy = state.clone()
		copy.apply_move(move)
		if not copy.is_in_check(state.turn):
			legal.append(move)
	return legal


# Versão pública dos movimentos pseudo-legais para a cor do turno atual.
# Usada quando o jogador está em xeque e queremos permitir que ele escolha
# qualquer destino (incluindo os que não resolvem o xeque → derrota imediata).
static func get_pseudo_legal_moves(state: BoardState) -> Array:
	return _get_pseudo_legal_moves(state, state.turn)


# Gera movimentos pseudo-legais (sem verificar se deixa o Rei em xeque).
static func _get_pseudo_legal_moves(state: BoardState, color: int) -> Array:
	var moves = []
	for r in range(8):
		for c in range(8):
			var piece = state.board[r][c]
			if piece == C.EMPTY:
				continue
			var piece_color = C.WHITE if piece > 0 else C.BLACK
			if piece_color != color:
				continue
			var piece_type = abs(piece)
			var from = Vector2i(r, c)

			match piece_type:
				C.PAWN:   moves.append_array(_pawn_moves(state, from, color))
				C.KNIGHT: moves.append_array(_knight_moves(state, from, color))
				C.BISHOP: moves.append_array(_slider_moves(state, from, color, C.DIAGONAL_DIRS))
				C.ROOK:   moves.append_array(_slider_moves(state, from, color, C.STRAIGHT_DIRS))
				C.QUEEN:  moves.append_array(_slider_moves(state, from, color, C.ALL_DIRS))
				C.KING:   moves.append_array(_king_moves(state, from, color))

	return moves


static func _pawn_moves(state: BoardState, from: Vector2i, color: int) -> Array:
	var moves = []
	var dir = color  # WHITE = +1 (sobe), BLACK = -1 (desce)
	var start_row = C.WHITE_PAWN_START_ROW if color == C.WHITE else C.BLACK_PAWN_START_ROW
	var promo_row  = C.WHITE_PROMOTION_ROW  if color == C.WHITE else C.BLACK_PROMOTION_ROW

	# Avanço simples
	var one_ahead = Vector2i(from.x + dir, from.y)
	if _in_bounds(one_ahead) and state.board[one_ahead.x][one_ahead.y] == C.EMPTY:
		_add_pawn_move(moves, from, one_ahead, promo_row)

		# Avanço duplo a partir da posição inicial
		if from.x == start_row:
			var two_ahead = Vector2i(from.x + 2 * dir, from.y)
			if state.board[two_ahead.x][two_ahead.y] == C.EMPTY:
				moves.append({"from": from, "to": two_ahead})

	# Capturas diagonais
	for dc in [-1, 1]:
		var cap_pos = Vector2i(from.x + dir, from.y + dc)
		if not _in_bounds(cap_pos):
			continue
		var target = state.board[cap_pos.x][cap_pos.y]

		# Captura normal
		if target != C.EMPTY and (C.WHITE if target > 0 else C.BLACK) != color:
			_add_pawn_move(moves, from, cap_pos, promo_row)

		# En passant
		elif state.en_passant_target != null and cap_pos == state.en_passant_target:
			moves.append({"from": from, "to": cap_pos})

	return moves


static func _add_pawn_move(moves: Array, from: Vector2i, to: Vector2i, promo_row: int) -> void:
	if to.x == promo_row:
		# Gera um lance para cada peça de promoção possível
		for promo_type in [C.QUEEN, C.ROOK, C.BISHOP, C.KNIGHT]:
			moves.append({"from": from, "to": to, "promotion": promo_type})
	else:
		moves.append({"from": from, "to": to})


static func _knight_moves(state: BoardState, from: Vector2i, color: int) -> Array:
	var moves = []
	for delta in C.KNIGHT_MOVES:
		var to = Vector2i(from.x + delta.x, from.y + delta.y)
		if not _in_bounds(to):
			continue
		var target = state.board[to.x][to.y]
		if target == C.EMPTY or (C.WHITE if target > 0 else C.BLACK) != color:
			moves.append({"from": from, "to": to})
	return moves


# Para Torre, Bispo e Rainha (movimento deslizante em direções).
static func _slider_moves(state: BoardState, from: Vector2i, color: int, dirs: Array) -> Array:
	var moves = []
	for dir in dirs:
		var nr = from.x + dir.x
		var nc = from.y + dir.y
		while _in_bounds(Vector2i(nr, nc)):
			var target = state.board[nr][nc]
			if target == C.EMPTY:
				moves.append({"from": from, "to": Vector2i(nr, nc)})
			else:
				var target_color = C.WHITE if target > 0 else C.BLACK
				if target_color != color:
					moves.append({"from": from, "to": Vector2i(nr, nc)})
				break  # Para no bloqueio (mesmo que captura)
			nr += dir.x
			nc += dir.y
	return moves


static func _king_moves(state: BoardState, from: Vector2i, color: int) -> Array:
	var moves = []

	# Movimentos normais (1 casa em qualquer direção)
	for dir in C.ALL_DIRS:
		var to = Vector2i(from.x + dir.x, from.y + dir.y)
		if not _in_bounds(to):
			continue
		var target = state.board[to.x][to.y]
		if target == C.EMPTY or (C.WHITE if target > 0 else C.BLACK) != color:
			moves.append({"from": from, "to": to})

	# Roque
	moves.append_array(_castling_moves(state, from, color))

	return moves


static func _castling_moves(state: BoardState, from: Vector2i, color: int) -> Array:
	var moves = []
	var row = 0 if color == C.WHITE else 7
	var attacker = -color

	# O Rei não pode estar em xeque para rocar
	if state.is_in_check(color):
		return moves

	# Roque do lado do Rei (kingside)
	var ks_key = "K" if color == C.WHITE else "k"
	if state.castling_rights[ks_key]:
		# Casas entre Rei e Torre devem estar vazias
		if state.board[row][5] == C.EMPTY and state.board[row][6] == C.EMPTY:
			# Rei não pode passar por casa atacada
			if not state.is_square_attacked(row, 5, attacker) and \
			   not state.is_square_attacked(row, 6, attacker):
				moves.append({"from": from, "to": Vector2i(row, 6)})

	# Roque do lado da Rainha (queenside)
	var qs_key = "Q" if color == C.WHITE else "q"
	if state.castling_rights[qs_key]:
		if state.board[row][3] == C.EMPTY and state.board[row][2] == C.EMPTY and \
		   state.board[row][1] == C.EMPTY:
			if not state.is_square_attacked(row, 3, attacker) and \
			   not state.is_square_attacked(row, 2, attacker):
				moves.append({"from": from, "to": Vector2i(row, 2)})

	return moves


static func _in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < 8 and pos.y >= 0 and pos.y < 8


# Verifica se a posição atual é xeque-mate para 'color'.
static func is_checkmate(state: BoardState, color: int) -> bool:
	if not state.is_in_check(color):
		return false
	return get_legal_moves(state).is_empty()


# Verifica se a posição atual é afogamento (stalemate) para 'color'.
static func is_stalemate(state: BoardState, color: int) -> bool:
	if state.is_in_check(color):
		return false
	return get_legal_moves(state).is_empty()


# Verifica regra dos 50 lances.
static func is_fifty_move_rule(state: BoardState) -> bool:
	return state.halfmove_clock >= 100  # 50 lances completos = 100 meios-lances


# Retorna o resultado da partida ou "" se ainda está em andamento.
# Retorna: "white", "black", "draw", ou ""
static func get_game_result(state: BoardState) -> String:
	var color = state.turn
	if is_checkmate(state, color):
		return "white" if color == C.BLACK else "black"
	if is_stalemate(state, color):
		return "draw"
	if is_fifty_move_rule(state):
		return "draw"
	if state.is_threefold_repetition():
		return "draw"
	return ""
