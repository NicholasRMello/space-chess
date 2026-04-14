# test_runner.gd
# Cena de teste para Sprint 1 — valida o engine de xadrez via print().
# Rodar como cena principal temporariamente para verificar o engine.

extends Node

const C = preload("res://scripts/engine/constants.gd")

func _ready() -> void:
	print("=== SPACE CHESS — SPRINT 1 TEST ===\n")
	test_initial_position()
	test_fen_roundtrip()
	test_legal_moves_initial()
	test_pawn_double_push()
	test_en_passant()
	test_castling()
	test_promotion()
	test_check_detection()
	test_checkmate_fool()
	test_stalemate()
	test_fifty_move_rule()
	print("\n=== TODOS OS TESTES CONCLUÍDOS ===")


func test_initial_position() -> void:
	print("--- Posição inicial ---")
	var state = BoardState.new()
	assert(state.board[0][0] == C.ROOK,   "a1 deve ser Torre branca")
	assert(state.board[0][4] == C.KING,   "e1 deve ser Rei branco")
	assert(state.board[7][4] == -C.KING,  "e8 deve ser Rei preto")
	assert(state.board[1][0] == C.PAWN,   "a2 deve ser Peão branco")
	assert(state.board[6][0] == -C.PAWN,  "a7 deve ser Peão preto")
	assert(state.board[3][3] == C.EMPTY,  "d4 deve ser vazio")
	assert(state.turn == C.WHITE, "Turno inicial deve ser branco")
	print("OK: Posição inicial correta")


func test_fen_roundtrip() -> void:
	print("--- FEN roundtrip ---")
	var state = BoardState.new()
	var fen = state.to_fen()
	var expected_pos = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR"
	assert(fen.begins_with(expected_pos), "FEN inicial incorreto: " + fen)

	var state2 = BoardState.new()
	state2.from_fen(fen)
	assert(state2.to_fen() == fen, "FEN roundtrip falhou")
	print("OK: FEN roundtrip: " + fen)


func test_legal_moves_initial() -> void:
	print("--- Movimentos legais iniciais ---")
	var state = BoardState.new()
	var moves = MoveGenerator.get_legal_moves(state)
	# Na posição inicial, brancas têm 20 movimentos: 16 de peão + 4 de cavalo
	assert(moves.size() == 20, "Esperado 20 movimentos, obtido: " + str(moves.size()))
	print("OK: 20 movimentos legais na posição inicial")


func test_pawn_double_push() -> void:
	print("--- Peão: avanço duplo e en passant target ---")
	var state = BoardState.new()
	# Move e2-e4
	state.apply_move({"from": Vector2i(1, 4), "to": Vector2i(3, 4)})
	assert(state.en_passant_target == Vector2i(2, 4), "En passant target e3 esperado")
	print("OK: En passant target definido após avanço duplo")


func test_en_passant() -> void:
	print("--- En passant ---")
	# Posição: peão branco em e5, peão preto avança d7-d5
	var state = BoardState.new()
	state.from_fen("rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3")
	var moves = MoveGenerator.get_legal_moves(state)
	var ep_move = null
	for m in moves:
		if m["from"] == Vector2i(4, 4) and m["to"] == Vector2i(5, 3):
			ep_move = m
			break
	assert(ep_move != null, "Movimento de en passant não encontrado")
	state.apply_move(ep_move)
	assert(state.board[4][3] == C.EMPTY, "Peão capturado por en passant deve sumir")
	print("OK: En passant executado corretamente")


func test_castling() -> void:
	print("--- Roque ---")
	# FEN com caminho livre para roque do lado do Rei
	var state = BoardState.new()
	state.from_fen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
	var moves = MoveGenerator.get_legal_moves(state)
	var found_ks = false
	var found_qs = false
	for m in moves:
		if m["from"] == Vector2i(0, 4):
			if m["to"] == Vector2i(0, 6): found_ks = true
			if m["to"] == Vector2i(0, 2): found_qs = true
	assert(found_ks, "Roque kingside não encontrado")
	assert(found_qs, "Roque queenside não encontrado")

	# Executa roque kingside
	state.apply_move({"from": Vector2i(0, 4), "to": Vector2i(0, 6)})
	assert(state.board[0][6] == C.KING, "Rei deve estar em g1 após roque")
	assert(state.board[0][5] == C.ROOK, "Torre deve estar em f1 após roque")
	assert(state.board[0][4] == C.EMPTY, "e1 deve estar vazio após roque")
	assert(state.board[0][7] == C.EMPTY, "h1 deve estar vazio após roque")
	print("OK: Roque kingside executado corretamente")


func test_promotion() -> void:
	print("--- Promoção ---")
	var state = BoardState.new()
	state.from_fen("8/P7/8/8/8/8/8/4K2k w - - 0 1")
	var moves = MoveGenerator.get_legal_moves(state)
	var promo_moves = []
	for m in moves:
		if m.has("promotion"):
			promo_moves.append(m)
	assert(promo_moves.size() == 4, "Devem existir 4 movimentos de promoção, obtido: " + str(promo_moves.size()))

	# Promove para Rainha
	var q_promo = null
	for m in promo_moves:
		if m["promotion"] == C.QUEEN:
			q_promo = m
			break
	assert(q_promo != null, "Promoção para Rainha não encontrada")
	state.apply_move(q_promo)
	assert(state.board[7][0] == C.QUEEN, "Peão deve ser promovido para Rainha em a8")
	print("OK: Promoção para Rainha executada corretamente")


func test_check_detection() -> void:
	print("--- Detecção de xeque ---")
	var state = BoardState.new()
	# Rei branco em e1, Rainha preta em e8 — xeque na coluna e
	state.from_fen("4q3/8/8/8/8/8/8/4K3 w - - 0 1")
	assert(state.is_in_check(C.WHITE), "Rei branco deve estar em xeque")
	assert(not state.is_in_check(C.BLACK), "Rei preto não deve estar em xeque")
	print("OK: Detecção de xeque funcionando")


func test_checkmate_fool() -> void:
	print("--- Xeque-mate: Fool's Mate ---")
	var state = BoardState.new()
	# Fool's mate: 1.f3 e5 2.g4 Qh4#
	state.apply_move({"from": Vector2i(1, 5), "to": Vector2i(2, 5)})  # f3
	state.apply_move({"from": Vector2i(6, 4), "to": Vector2i(4, 4)})  # e5
	state.apply_move({"from": Vector2i(1, 6), "to": Vector2i(3, 6)})  # g4
	state.apply_move({"from": Vector2i(7, 3), "to": Vector2i(3, 7)})  # Qh4#

	assert(state.is_in_check(C.WHITE), "Brancas devem estar em xeque")
	assert(MoveGenerator.is_checkmate(state, C.WHITE), "Deve ser xeque-mate para brancas")
	var result = MoveGenerator.get_game_result(state)
	assert(result == "black", "Pretas devem ganhar")
	print("OK: Fool's mate detectado corretamente — resultado: " + result)


func test_stalemate() -> void:
	print("--- Afogamento (stalemate) ---")
	var state = BoardState.new()
	# Posição clássica de afogamento: Rei branco em h1, Rainha preta em f2, Rei preto em h3
	state.from_fen("8/8/8/8/8/7k/5q2/7K w - - 0 1")
	assert(not state.is_in_check(C.WHITE), "Rei branco não deve estar em xeque")
	assert(MoveGenerator.is_stalemate(state, C.WHITE), "Deve ser afogamento para brancas")
	var result = MoveGenerator.get_game_result(state)
	assert(result == "draw", "Resultado deve ser empate por afogamento")
	print("OK: Afogamento detectado corretamente")


func test_fifty_move_rule() -> void:
	print("--- Regra dos 50 lances ---")
	var state = BoardState.new()
	state.halfmove_clock = 100
	assert(MoveGenerator.is_fifty_move_rule(state), "Regra dos 50 lances deve ser ativada")
	print("OK: Regra dos 50 lances funcionando")
