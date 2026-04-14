# score_manager.gd
# Gerencia score, combo e multiplicadores do Modo Galáxia.
# Herda Node para usar Timer de decay de combo.

class_name ScoreManager
extends Node

signal score_changed(new_score: int)
signal combo_changed(new_combo: int)
signal combo_decayed()

const COMBO_DECAY_TIME = 12.0   # segundos sem captura para o combo resetar
const BASE_PIECE_SCORES = {
	1: 100,   # Peão
	2: 320,   # Cavalo
	3: 330,   # Bispo
	4: 500,   # Torre
	5: 900,   # Rainha
	6: 0,     # Rei (não capturado normalmente)
}

var total_score: int = 0
var combo: int = 0              # Capturas consecutivas
var _decay_timer: Timer


func _ready() -> void:
	_decay_timer = Timer.new()
	_decay_timer.wait_time = COMBO_DECAY_TIME
	_decay_timer.one_shot = true
	_decay_timer.timeout.connect(_on_combo_decay)
	add_child(_decay_timer)


# Registra uma captura e atualiza score + combo.
# piece_type: tipo da peça capturada (abs do valor)
# wave: onda atual (multiplica o score base)
func register_capture(piece_type: int, wave: int) -> int:
	combo += 1
	_decay_timer.start()

	var base = BASE_PIECE_SCORES.get(piece_type, 100)
	var combo_mult = 1.0 + (combo - 1) * 0.5   # 1.0, 1.5, 2.0, 2.5...
	var wave_mult  = 1.0 + (wave - 1) * 0.1     # 1.0, 1.1, 1.2...
	var earned = int(base * combo_mult * wave_mult)

	total_score += earned
	score_changed.emit(total_score)
	combo_changed.emit(combo)
	return earned


# Reduz o combo em 50% (poder Sobrecarga inimigo).
func apply_overload() -> void:
	combo = max(0, combo / 2)
	combo_changed.emit(combo)


# Reseta o combo sem alterar o score (chamado na derrota/início de onda).
func reset_combo() -> void:
	combo = 0
	_decay_timer.stop()
	combo_changed.emit(combo)


# Retorna o multiplicador de combo atual (para exibir no HUD).
func get_combo_multiplier() -> float:
	return 1.0 + max(0, combo - 1) * 0.5


func _on_combo_decay() -> void:
	if combo > 0:
		combo = 0
		combo_changed.emit(combo)
		combo_decayed.emit()
