# board_state.gd
# Representa o estado completo de uma partida de xadrez.
# Sem herança de Node — classe pura e testável isoladamente.

class_name BoardState

const C = preload("res://scripts/engine/constants.gd")

# Tabuleiro: Array de 8 Arrays de 8 inteiros.
# board[row][col], (0,0) = a1 (inferior esquerdo, lado branco).
var board: Array = []

# Turno atual: Constants.WHITE ou Constants.BLACK
var turn: int = C.WHITE

# Direitos de roque: dicionário com chaves bool
# { "K": bool, "Q": bool, "k": bool, "q": bool }
var castling_rights: Dictionary = {"K": true, "Q": true, "k": true, "q": true}

# Casa alvo de en passant (Vector2i) ou null
var en_passant_target = null

# Contadores FIDE
var halfmove_clock: int = 0   # Regra dos 50 lances
var fullmove_number: int = 1  # Incrementa após a jogada das pretas

# Histórico de lances para detecção de repetição tripla
# Cada entrada: { fen: String }
var history: Array = []

# Tags de poderes nas peças (apenas Modo Galáxia)
# Chave: Vector2i(row, col) → Dictionary com tags ativas
# Ex: { "shield": 1, "ghost": true, "regen": 2, "overload": true }
var piece_tags: Dictionary = {}

# Quando true, apply_move não salva histórico (usado em clones de busca do Minimax).
# Elimina o custo de to_fen() e cópia de array em cada nó da árvore de busca.
var skip_history: bool = false


func _init() -> void:
	_setup_initial_position()


func _setup_initial_position() -> void:
	board = []
	for r in range(8):
		board.append([0, 0, 0, 0, 0, 0, 0, 0])

	# Peças brancas (linha 0 e 1)
	board[0] = [C.ROOK, C.KNIGHT, C.BISHOP, C.QUEEN, C.KING, C.BISHOP, C.KNIGHT, C.ROOK]
	board[1] = [C.PAWN, C.PAWN,   C.PAWN,   C.PAWN,  C.PAWN, C.PAWN,   C.PAWN,   C.PAWN]

	# Peças pretas (linha 7 e 6)
	board[7] = [-C.ROOK, -C.KNIGHT, -C.BISHOP, -C.QUEEN, -C.KING, -C.BISHOP, -C.KNIGHT, -C.ROOK]
	board[6] = [-C.PAWN, -C.PAWN,   -C.PAWN,   -C.PAWN,  -C.PAWN, -C.PAWN,   -C.PAWN,   -C.PAWN]

	turn = C.WHITE
	castling_rights = {"K": true, "Q": true, "k": true, "q": true}
	en_passant_target = null
	halfmove_clock = 0
	fullmove_number = 1
	history = []


# Retorna a peça em (row, col) ou 0 se fora do tabuleiro.
func get_piece(row: int, col: int) -> int:
	if not _in_bounds(row, col):
		return C.EMPTY
	return board[row][col]


# Verifica se a coordenada está dentro do tabuleiro.
func _in_bounds(row: int, col: int) -> bool:
	return row >= 0 and row < 8 and col >= 0 and col < 8


# Copia profunda do estado (para uso no Minimax sem alterar o estado real).
func clone() -> BoardState:
	var copy = BoardState.new()
	copy.board = []
	for r in range(8):
		copy.board.append(board[r].duplicate())
	copy.turn = turn
	copy.castling_rights = castling_rights.duplicate()
	copy.en_passant_target = en_passant_target
	copy.halfmove_clock = halfmove_clock
	copy.fullmove_number = fullmove_number
	copy.skip_history = skip_history
	# Clones de busca não carregam histórico — evita custo de cópia e to_fen() em cada nó
	if not skip_history:
		copy.history = history.duplicate(true)
	# Copia profunda das tags
	for key in piece_tags:
		copy.piece_tags[key] = piece_tags[key].duplicate()
	return copy


# Aplica um lance ao estado. O lance é um Dictionary:
# { "from": Vector2i, "to": Vector2i, "promotion": int (opcional) }
# Retorna true se o lance foi aplicado com sucesso.
func apply_move(move: Dictionary) -> bool:
	var fr: Vector2i = move["from"]
	var to: Vector2i = move["to"]
	var piece: int = board[fr.x][fr.y]
	var piece_type: int = abs(piece)
	var color: int = C.WHITE if piece > 0 else C.BLACK
	var captured: int = board[to.x][to.y]

	# Salva histórico antes de modificar (pulado em clones de busca do Minimax)
	if not skip_history:
		history.append({"fen": to_fen()})

	# Movimento de en passant
	if piece_type == C.PAWN and en_passant_target != null and to == en_passant_target:
		var cap_row = to.x - color  # Linha da peça capturada
		board[cap_row][to.y] = C.EMPTY
		captured = C.PAWN * -color

	# Roque
	if piece_type == C.KING:
		var col_diff = to.y - fr.y
		if abs(col_diff) == 2:
			var rook_from_col = 7 if col_diff > 0 else 0
			var rook_to_col   = 5 if col_diff > 0 else 3
			board[fr.x][rook_to_col] = board[fr.x][rook_from_col]
			board[fr.x][rook_from_col] = C.EMPTY

	# Move a peça
	board[to.x][to.y] = piece
	board[fr.x][fr.y] = C.EMPTY

	# Move as tags junto com a peça (remove a da casa de destino se havia captura)
	piece_tags.erase(to)
	if piece_tags.has(fr):
		piece_tags[to] = piece_tags[fr]
		piece_tags.erase(fr)

	# Promoção do peão
	if piece_type == C.PAWN:
		var promo_row = C.WHITE_PROMOTION_ROW if color == C.WHITE else C.BLACK_PROMOTION_ROW
		if to.x == promo_row:
			var promo_type = move.get("promotion", C.QUEEN)
			board[to.x][to.y] = promo_type * color

	# Atualiza en passant target
	en_passant_target = null
	if piece_type == C.PAWN and abs(to.x - fr.x) == 2:
		en_passant_target = Vector2i((fr.x + to.x) / 2, fr.y)

	# Atualiza direitos de roque
	_update_castling_rights(fr, to, piece_type, color)

	# Atualiza contadores
	if piece_type == C.PAWN or captured != C.EMPTY:
		halfmove_clock = 0
	else:
		halfmove_clock += 1

	if turn == C.BLACK:
		fullmove_number += 1

	turn = -turn
	return true


func _update_castling_rights(fr: Vector2i, to: Vector2i, piece_type: int, color: int) -> void:
	if piece_type == C.KING:
		if color == C.WHITE:
			castling_rights["K"] = false
			castling_rights["Q"] = false
		else:
			castling_rights["k"] = false
			castling_rights["q"] = false

	# Torre branca se move ou é capturada
	if fr == Vector2i(0, 0) or to == Vector2i(0, 0):
		castling_rights["Q"] = false
	if fr == Vector2i(0, 7) or to == Vector2i(0, 7):
		castling_rights["K"] = false
	# Torre preta
	if fr == Vector2i(7, 0) or to == Vector2i(7, 0):
		castling_rights["q"] = false
	if fr == Vector2i(7, 7) or to == Vector2i(7, 7):
		castling_rights["k"] = false


# Encontra a posição do Rei de uma cor.
func find_king(color: int) -> Vector2i:
	var king_piece = C.KING * color
	for r in range(8):
		for c in range(8):
			if board[r][c] == king_piece:
				return Vector2i(r, c)
	return Vector2i(-1, -1)


# Verifica se uma casa (row, col) está atacada por alguma peça da cor 'attacker_color'.
func is_square_attacked(row: int, col: int, attacker_color: int) -> bool:
	# Verifica ataques de peão
	var pawn_dir = -attacker_color  # Peões brancos atacam "para cima" (+1), pretos "para baixo" (-1)
	for dc in [-1, 1]:
		var pr = row + pawn_dir
		var pc = col + dc
		if _in_bounds(pr, pc):
			var p = board[pr][pc]
			if p == C.PAWN * attacker_color:
				return true

	# Verifica ataques de Cavalo
	for delta in C.KNIGHT_MOVES:
		var nr = row + delta.x
		var nc = col + delta.y
		if _in_bounds(nr, nc):
			if board[nr][nc] == C.KNIGHT * attacker_color:
				return true

	# Verifica ataques em linha reta (Torre, Rainha)
	for dir in C.STRAIGHT_DIRS:
		var nr = row + dir.x
		var nc = col + dir.y
		while _in_bounds(nr, nc):
			var p = board[nr][nc]
			if p != C.EMPTY:
				if p == C.ROOK * attacker_color or p == C.QUEEN * attacker_color:
					return true
				break
			nr += dir.x
			nc += dir.y

	# Verifica ataques diagonais (Bispo, Rainha)
	for dir in C.DIAGONAL_DIRS:
		var nr = row + dir.x
		var nc = col + dir.y
		while _in_bounds(nr, nc):
			var p = board[nr][nc]
			if p != C.EMPTY:
				if p == C.BISHOP * attacker_color or p == C.QUEEN * attacker_color:
					return true
				break
			nr += dir.x
			nc += dir.y

	# Verifica ataques do Rei inimigo (para evitar reis adjacentes)
	for dir in C.ALL_DIRS:
		var nr = row + dir.x
		var nc = col + dir.y
		if _in_bounds(nr, nc):
			if board[nr][nc] == C.KING * attacker_color:
				return true

	return false


# Retorna true se o Rei da cor 'color' está em xeque.
func is_in_check(color: int) -> bool:
	var king_pos = find_king(color)
	if king_pos.x == -1:
		return false
	return is_square_attacked(king_pos.x, king_pos.y, -color)


# Exporta o estado atual em notação FEN.
func to_fen() -> String:
	var fen = ""

	# Posição das peças (linha 7 até linha 0, da perspectiva FEN)
	for r in range(7, -1, -1):
		var empty_count = 0
		for c in range(8):
			var p = board[r][c]
			if p == C.EMPTY:
				empty_count += 1
			else:
				if empty_count > 0:
					fen += str(empty_count)
					empty_count = 0
				fen += _piece_to_fen_char(p)
		if empty_count > 0:
			fen += str(empty_count)
		if r > 0:
			fen += "/"

	# Turno
	fen += " " + ("w" if turn == C.WHITE else "b")

	# Direitos de roque
	var cr = ""
	if castling_rights["K"]: cr += "K"
	if castling_rights["Q"]: cr += "Q"
	if castling_rights["k"]: cr += "k"
	if castling_rights["q"]: cr += "q"
	fen += " " + (cr if cr != "" else "-")

	# En passant
	if en_passant_target != null:
		fen += " " + _coords_to_algebraic(en_passant_target.x, en_passant_target.y)
	else:
		fen += " -"

	# Contadores
	fen += " " + str(halfmove_clock) + " " + str(fullmove_number)

	return fen


# Importa estado a partir de uma string FEN.
func from_fen(fen: String) -> void:
	var parts = fen.split(" ")
	if parts.size() < 4:
		push_error("FEN inválido: " + fen)
		return

	# Posição das peças
	board = []
	for r in range(8):
		board.append([0, 0, 0, 0, 0, 0, 0, 0])

	var rows = parts[0].split("/")
	for r in range(8):
		var fen_row = rows[7 - r]  # FEN começa na linha 8 (rank 8 = row 7 em 0-based)
		var col = 0
		for ch in fen_row:
			if ch.is_valid_int():
				col += int(ch)
			else:
				board[r][col] = _fen_char_to_piece(ch)
				col += 1

	# Turno
	turn = C.WHITE if parts[1] == "w" else C.BLACK

	# Direitos de roque
	castling_rights = {"K": false, "Q": false, "k": false, "q": false}
	for ch in parts[2]:
		if ch in castling_rights:
			castling_rights[ch] = true

	# En passant
	en_passant_target = null
	if parts[3] != "-":
		en_passant_target = _algebraic_to_coords(parts[3])

	# Contadores
	halfmove_clock = int(parts[4]) if parts.size() > 4 else 0
	fullmove_number = int(parts[5]) if parts.size() > 5 else 1

	history = []


func _piece_to_fen_char(piece: int) -> String:
	var map = {C.PAWN: "p", C.KNIGHT: "n", C.BISHOP: "b", C.ROOK: "r", C.QUEEN: "q", C.KING: "k"}
	var ch = map.get(abs(piece), "?")
	return ch.to_upper() if piece > 0 else ch


func _fen_char_to_piece(ch: String) -> int:
	var map = {"p": C.PAWN, "n": C.KNIGHT, "b": C.BISHOP, "r": C.ROOK, "q": C.QUEEN, "k": C.KING}
	var lower = ch.to_lower()
	var type = map.get(lower, C.EMPTY)
	return type if ch == ch.to_upper() else -type


func _coords_to_algebraic(row: int, col: int) -> String:
	return char(ord('a') + col) + str(row + 1)


func _algebraic_to_coords(alg: String) -> Vector2i:
	var col = ord(alg[0]) - ord('a')
	var row = int(alg[1]) - 1
	return Vector2i(row, col)


# Verifica repetição tripla de posição.
func is_threefold_repetition() -> bool:
	var current = to_fen().split(" ")[0]  # Apenas a parte da posição
	var count = 1
	for entry in history:
		var h_pos = entry["fen"].split(" ")[0]
		if h_pos == current:
			count += 1
			if count >= 3:
				return true
	return false
