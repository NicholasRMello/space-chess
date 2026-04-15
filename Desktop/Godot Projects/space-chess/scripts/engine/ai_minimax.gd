# ai_minimax.gd
# Algoritmo Minimax com Alpha-Beta Pruning para o oponente do Modo Clássico.
# Sem herança de Node — classe pura e testável isoladamente.

class_name AIMinimax

const C = preload("res://scripts/engine/constants.gd")

# Profundidade máxima por nível (usada no iterative deepening como teto)
const DEPTH = {
	"recruta":    2,
	"soldado":    3,
	"comandante": 4,
	"almirante":  5,
}

# Orçamento de tempo por dificuldade (milissegundos)
# A IA calcula o máximo possível dentro desse limite e retorna o melhor lance encontrado.
const TIME_BUDGET_MS = {
	"recruta":    200,
	"soldado":    500,
	"comandante": 1000,
	"almirante":  2000,
}

# Taxa de erro intencional por dificuldade (0.0 = sempre joga o melhor lance)
const MISTAKE_RATE = {
	"recruta":    0.40,
	"soldado":    0.20,
	"comandante": 0.05,
	"almirante":  0.0,
}

# Controle de tempo da busca atual (estático — só um thread de IA roda por vez)
static var _deadline_ms: int = 0
static var _time_up: bool = false

# Piece-Square Tables (PST) — perspectiva das brancas (row 0 = a1)
# Fonte: valores clássicos de Tomasz Michniewski, adaptados.

const PST_PAWN: Array = [
	[ 0,  0,  0,  0,  0,  0,  0,  0],
	[50, 50, 50, 50, 50, 50, 50, 50],
	[10, 10, 20, 30, 30, 20, 10, 10],
	[ 5,  5, 10, 25, 25, 10,  5,  5],
	[ 0,  0,  0, 20, 20,  0,  0,  0],
	[ 5, -5,-10,  0,  0,-10, -5,  5],
	[ 5, 10, 10,-20,-20, 10, 10,  5],
	[ 0,  0,  0,  0,  0,  0,  0,  0],
]

const PST_KNIGHT: Array = [
	[-50,-40,-30,-30,-30,-30,-40,-50],
	[-40,-20,  0,  0,  0,  0,-20,-40],
	[-30,  0, 10, 15, 15, 10,  0,-30],
	[-30,  5, 15, 20, 20, 15,  5,-30],
	[-30,  0, 15, 20, 20, 15,  0,-30],
	[-30,  5, 10, 15, 15, 10,  5,-30],
	[-40,-20,  0,  5,  5,  0,-20,-40],
	[-50,-40,-30,-30,-30,-30,-40,-50],
]

const PST_BISHOP: Array = [
	[-20,-10,-10,-10,-10,-10,-10,-20],
	[-10,  0,  0,  0,  0,  0,  0,-10],
	[-10,  0,  5, 10, 10,  5,  0,-10],
	[-10,  5,  5, 10, 10,  5,  5,-10],
	[-10,  0, 10, 10, 10, 10,  0,-10],
	[-10, 10, 10, 10, 10, 10, 10,-10],
	[-10,  5,  0,  0,  0,  0,  5,-10],
	[-20,-10,-10,-10,-10,-10,-10,-20],
]

const PST_ROOK: Array = [
	[ 0,  0,  0,  0,  0,  0,  0,  0],
	[ 5, 10, 10, 10, 10, 10, 10,  5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[ 0,  0,  0,  5,  5,  0,  0,  0],
]

const PST_QUEEN: Array = [
	[-20,-10,-10, -5, -5,-10,-10,-20],
	[-10,  0,  0,  0,  0,  0,  0,-10],
	[-10,  0,  5,  5,  5,  5,  0,-10],
	[ -5,  0,  5,  5,  5,  5,  0, -5],
	[  0,  0,  5,  5,  5,  5,  0, -5],
	[-10,  5,  5,  5,  5,  5,  0,-10],
	[-10,  0,  5,  0,  0,  0,  0,-10],
	[-20,-10,-10, -5, -5,-10,-10,-20],
]

const PST_KING_MG: Array = [
	[-30,-40,-40,-50,-50,-40,-40,-30],
	[-30,-40,-40,-50,-50,-40,-40,-30],
	[-30,-40,-40,-50,-50,-40,-40,-30],
	[-30,-40,-40,-50,-50,-40,-40,-30],
	[-20,-30,-30,-40,-40,-30,-30,-20],
	[-10,-20,-20,-20,-20,-20,-20,-10],
	[ 20, 20,  0,  0,  0,  0, 20, 20],
	[ 20, 30, 10,  0,  0, 10, 30, 20],
]


# Retorna o melhor lance para a cor que está jogando no estado atual.
# Usa iterative deepening com time budget: aprofunda até o limite ou até o tempo acabar.
# difficulty: "recruta", "soldado", "comandante" ou "almirante"
static func get_best_move(state: BoardState, difficulty: String) -> Dictionary:
	var max_depth = DEPTH.get(difficulty, 3)
	var budget    = TIME_BUDGET_MS.get(difficulty, 500)
	var color     = state.turn
	var moves     = MoveGenerator.get_legal_moves(state)

	if moves.is_empty():
		return {}

	# Erro intencional: nas dificuldades baixas, joga um lance aleatório X% das vezes.
	var mistake_chance = MISTAKE_RATE.get(difficulty, 0.0)
	if mistake_chance > 0.0 and randf() < mistake_chance:
		return moves[randi() % moves.size()]

	moves = _order_moves(state, moves)

	# Configura deadline global da busca
	_deadline_ms = Time.get_ticks_msec() + budget
	_time_up = false

	var best_move = moves[0]

	# Iterative deepening: começa em depth 1 e aprofunda enquanto houver tempo
	for d in range(1, max_depth + 1):
		if _time_up:
			break

		var candidate = moves[0]
		var candidate_score = -INF if color == C.WHITE else INF
		var search_complete = true

		for move in moves:
			if _time_up:
				search_complete = false
				break

			var copy = state.clone()
			copy.skip_history = true
			copy.apply_move(move)
			var score = _minimax(copy, d - 1, -INF, INF, color == C.BLACK)

			if color == C.WHITE:
				if score > candidate_score:
					candidate_score = score
					candidate = move
			else:
				if score < candidate_score:
					candidate_score = score
					candidate = move

		# Só atualiza o best_move se a busca nesse depth foi concluída
		if search_complete:
			best_move = candidate

	return best_move


# Minimax com Alpha-Beta Pruning.
# maximizing: true quando é a vez do jogador MAX (brancas).
static func _minimax(state: BoardState, depth: int, alpha: float, beta: float, maximizing: bool) -> float:
	# Verifica tempo a cada nó — retorna avaliação estática se o orçamento acabou
	if not _time_up and Time.get_ticks_msec() >= _deadline_ms:
		_time_up = true
	if _time_up:
		return _evaluate(state)

	var result = MoveGenerator.get_game_result(state)
	if result != "":
		match result:
			"white": return  30000.0
			"black": return -30000.0
			"draw":  return  0.0

	if depth == 0:
		return _evaluate(state)

	var moves = MoveGenerator.get_legal_moves(state)
	if moves.is_empty():
		return _evaluate(state)

	moves = _order_moves(state, moves)

	if maximizing:
		var max_eval = -INF
		for move in moves:
			var copy = state.clone()  # skip_history propaga via clone()
			copy.apply_move(move)
			var eval = _minimax(copy, depth - 1, alpha, beta, false)
			max_eval = max(max_eval, eval)
			alpha = max(alpha, eval)
			if beta <= alpha:
				break  # Poda beta
		return max_eval
	else:
		var min_eval = INF
		for move in moves:
			var copy = state.clone()  # skip_history propaga via clone()
			copy.apply_move(move)
			var eval = _minimax(copy, depth - 1, alpha, beta, true)
			min_eval = min(min_eval, eval)
			beta = min(beta, eval)
			if beta <= alpha:
				break  # Poda alpha
		return min_eval


# Avaliação estática do tabuleiro.
# Positivo = vantagem brancas, negativo = vantagem pretas.
static func _evaluate(state: BoardState) -> float:
	var score = 0.0
	for r in range(8):
		for c in range(8):
			var piece = state.board[r][c]
			if piece == C.EMPTY:
				continue
			var piece_type = abs(piece)
			var color = C.WHITE if piece > 0 else C.BLACK
			var material = C.PIECE_VALUE.get(piece_type, 0)
			var pst = _get_pst_value(piece_type, r, c, color)
			if color == C.WHITE:
				score += material + pst
			else:
				score -= material + pst
	return score


# Retorna o valor PST para uma peça na posição (row, col).
# Para as pretas, espelha verticalmente.
static func _get_pst_value(piece_type: int, row: int, col: int, color: int) -> int:
	var r = row if color == C.WHITE else (7 - row)
	match piece_type:
		C.PAWN:   return PST_PAWN[r][col]
		C.KNIGHT: return PST_KNIGHT[r][col]
		C.BISHOP: return PST_BISHOP[r][col]
		C.ROOK:   return PST_ROOK[r][col]
		C.QUEEN:  return PST_QUEEN[r][col]
		C.KING:   return PST_KING_MG[r][col]
	return 0


# Ordena lances para melhorar eficiência da poda alpha-beta.
# Prioridade: capturas > outros.
static func _order_moves(state: BoardState, moves: Array) -> Array:
	var captures = []
	var quiet = []
	for move in moves:
		var to = move["to"]
		if state.board[to.x][to.y] != C.EMPTY:
			captures.append(move)
		else:
			quiet.append(move)
	return captures + quiet
