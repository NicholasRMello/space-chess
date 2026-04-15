# background.gd
# Fundo animado com efeito de flutuação suave.
# Usar: instanciar, add_child(), move_child(bg, 0), chamar set_texture() ou set_random_match_texture().

extends Node2D

const FLOAT_RANGE  := 6.0   # amplitude máxima em px — sutil
const FLOAT_MARGIN := 40.0  # margem fixa: rect sempre FLOAT_MARGIN px além de cada borda
const PERIOD_X     := 8.0   # segundos por ciclo completo no eixo X
const PERIOD_Y     := 11.3  # período diferente (não-inteiro) → padrão nunca se repete

var _time: float = 0.0

const MATCH_BACKGROUNDS: Array[String] = [
	"res://assets/Backgrounds/Match/Blue Nebula/Blue_Nebula_01-1024x1024.png",
	"res://assets/Backgrounds/Match/Blue Nebula/Blue_Nebula_02-1024x1024.png",
	"res://assets/Backgrounds/Match/Blue Nebula/Blue_Nebula_03-1024x1024.png",
	"res://assets/Backgrounds/Match/Blue Nebula/Blue_Nebula_04-1024x1024.png",
	"res://assets/Backgrounds/Match/Blue Nebula/Blue_Nebula_05-1024x1024.png",
	"res://assets/Backgrounds/Match/Blue Nebula/Blue_Nebula_06-1024x1024.png",
	"res://assets/Backgrounds/Match/Blue Nebula/Blue_Nebula_07-1024x1024.png",
	"res://assets/Backgrounds/Match/Blue Nebula/Blue_Nebula_08-1024x1024.png",
	"res://assets/Backgrounds/Match/Green Nebula/Green_Nebula_01-1024x1024.png",
	"res://assets/Backgrounds/Match/Green Nebula/Green_Nebula_02-1024x1024.png",
	"res://assets/Backgrounds/Match/Green Nebula/Green_Nebula_03-1024x1024.png",
	"res://assets/Backgrounds/Match/Green Nebula/Green_Nebula_04-1024x1024.png",
	"res://assets/Backgrounds/Match/Green Nebula/Green_Nebula_05-1024x1024.png",
	"res://assets/Backgrounds/Match/Green Nebula/Green_Nebula_06-1024x1024.png",
	"res://assets/Backgrounds/Match/Green Nebula/Green_Nebula_07-1024x1024.png",
	"res://assets/Backgrounds/Match/Green Nebula/Green_Nebula_08-1024x1024.png",
	"res://assets/Backgrounds/Match/Purple Nebula/Purple_Nebula_01-1024x1024.png",
	"res://assets/Backgrounds/Match/Purple Nebula/Purple_Nebula_02-1024x1024.png",
	"res://assets/Backgrounds/Match/Purple Nebula/Purple_Nebula_03-1024x1024.png",
	"res://assets/Backgrounds/Match/Purple Nebula/Purple_Nebula_04-1024x1024.png",
	"res://assets/Backgrounds/Match/Purple Nebula/Purple_Nebula_05-1024x1024.png",
	"res://assets/Backgrounds/Match/Purple Nebula/Purple_Nebula_06-1024x1024.png",
	"res://assets/Backgrounds/Match/Purple Nebula/Purple_Nebula_07-1024x1024.png",
	"res://assets/Backgrounds/Match/Purple Nebula/Purple_Nebula_08-1024x1024.png",
	"res://assets/Backgrounds/Match/Starfields/Starfield_01-1024x1024.png",
	"res://assets/Backgrounds/Match/Starfields/Starfield_02-1024x1024.png",
	"res://assets/Backgrounds/Match/Starfields/Starfield_03-1024x1024.png",
	"res://assets/Backgrounds/Match/Starfields/Starfield_04-1024x1024.png",
	"res://assets/Backgrounds/Match/Starfields/Starfield_05-1024x1024.png",
	"res://assets/Backgrounds/Match/Starfields/Starfield_06-1024x1024.png",
	"res://assets/Backgrounds/Match/Starfields/Starfield_07-1024x1024.png",
	"res://assets/Backgrounds/Match/Starfields/Starfield_08-1024x1024.png",
]

const MENU_BACKGROUND := "res://assets/Backgrounds/Menu/Starfield_06-1024x1024.png"

var _rect: TextureRect


func _ready() -> void:
	z_index = -1  # Sempre atrás de todos os outros nós

	_rect = TextureRect.new()
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)

	_resize()
	get_viewport().size_changed.connect(_resize)


func set_texture(tex: Texture2D) -> void:
	_rect.texture = tex


func set_menu_texture() -> void:
	if ResourceLoader.exists(MENU_BACKGROUND):
		set_texture(load(MENU_BACKGROUND))


func set_random_match_texture() -> void:
	var available: Array[String] = []
	for path in MATCH_BACKGROUNDS:
		if ResourceLoader.exists(path):
			available.append(path)
	if available.is_empty():
		return
	set_texture(load(available[randi() % available.size()]))


func _process(delta: float) -> void:
	_time += delta
	# Duas ondas senoidais com períodos diferentes = levitação orgânica contínua
	var ox := sin(_time * TAU / PERIOD_X) * FLOAT_RANGE
	var oy := sin(_time * TAU / PERIOD_Y) * FLOAT_RANGE
	_rect.position = Vector2(-FLOAT_MARGIN + ox, -FLOAT_MARGIN + oy)


func _resize() -> void:
	var vp := get_viewport_rect().size
	_rect.size = vp + Vector2(FLOAT_MARGIN * 2.0, FLOAT_MARGIN * 2.0)
