# constants.gd
# Valores globais de peças, cores e configurações do tabuleiro.
# Sem herança de Node — classe pura.

class_name Constants

const BOARD_SIZE = 8

# Tipos de peça (positivo = branco, negativo = preto/inimigo, 0 = vazio)
const EMPTY  = 0
const PAWN   = 1
const KNIGHT = 2
const BISHOP = 3
const ROOK   = 4
const QUEEN  = 5
const KING   = 6

# Cores de jogador
const WHITE = 1
const BLACK = -1

# Direções básicas (linha, coluna)
const DIR_N  = Vector2i( 1,  0)
const DIR_S  = Vector2i(-1,  0)
const DIR_E  = Vector2i( 0,  1)
const DIR_W  = Vector2i( 0, -1)
const DIR_NE = Vector2i( 1,  1)
const DIR_NW = Vector2i( 1, -1)
const DIR_SE = Vector2i(-1,  1)
const DIR_SW = Vector2i(-1, -1)

const STRAIGHT_DIRS = [DIR_N, DIR_S, DIR_E, DIR_W]
const DIAGONAL_DIRS = [DIR_NE, DIR_NW, DIR_SE, DIR_SW]
const ALL_DIRS      = [DIR_N, DIR_S, DIR_E, DIR_W, DIR_NE, DIR_NW, DIR_SE, DIR_SW]

# Saltos do Cavalo (delta linha, delta coluna)
const KNIGHT_MOVES = [
	Vector2i( 2,  1), Vector2i( 2, -1),
	Vector2i(-2,  1), Vector2i(-2, -1),
	Vector2i( 1,  2), Vector2i( 1, -2),
	Vector2i(-1,  2), Vector2i(-1, -2),
]

# Linhas de promoção (linha destino do peão)
const WHITE_PROMOTION_ROW = 7
const BLACK_PROMOTION_ROW = 0

# Linha inicial dos peões
const WHITE_PAWN_START_ROW = 1
const BLACK_PAWN_START_ROW = 6

# Valores de material para heurística Minimax
const PIECE_VALUE = {
	PAWN:   100,
	KNIGHT: 320,
	BISHOP: 330,
	ROOK:   500,
	QUEEN:  900,
	KING:   20000,
}

# Chaves de tradução para nomes de peças (exibidos no tooltip de long-press)
const PIECE_NAME_KEYS = {
	PAWN:   "PIECE_PAWN",
	KNIGHT: "PIECE_KNIGHT",
	BISHOP: "PIECE_BISHOP",
	ROOK:   "PIECE_ROOK",
	QUEEN:  "PIECE_QUEEN",
	KING:   "PIECE_KING",
}

static func get_piece_name(piece: int) -> String:
	var key: String = PIECE_NAME_KEYS.get(abs(piece), "")
	return TranslationServer.translate(key) if key != "" else ""
