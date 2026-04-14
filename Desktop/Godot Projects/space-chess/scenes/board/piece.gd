# piece.gd
# Nó visual de uma peça no tabuleiro.
# Gerencia sprite animado, seleção e movimento.

extends Node2D

const SQUARE_SIZE = 80
const C = preload("res://scripts/engine/constants.gd")

# Chaves: color (1=WHITE, -1=BLACK) → piece_type (1=PAWN..6=KING)
# Valores: [caminho, frame_count, frame_w, frame_h, fps]
const SPRITE_DATA = {
	1: {  # WHITE
		1: ["res://assets/sprites/pieces/WhitePieces/Pawn_Spaceships.png",                    1, 16, 16,  6],
		2: ["res://assets/sprites/pieces/WhitePieces/Knight_SpaceShip.png",                   5, 22, 22,  6],
		3: ["res://assets/sprites/pieces/WhitePieces/Bishop_SpaceShip.png",                   5, 28, 19,  6],
		4: ["res://assets/sprites/pieces/WhitePieces/Rook_SpaceShip.png",                     5, 22, 25,  6],
		5: ["res://assets/sprites/pieces/WhitePieces/Queen_Spaceship_1.png",                  5, 21, 22,  6],
		6: ["res://assets/sprites/pieces/WhitePieces/King - Planet - spritesheet.png",       77, 96, 96, 12, 100],
	},
	-1: { # BLACK
		1: ["res://assets/sprites/pieces/BlackPieces/Pawn_Spaceships.png",                    1, 16, 16,  6],
		2: ["res://assets/sprites/pieces/BlackPieces/Knight_Spaceship.png",                   5, 32, 32,  6],
		3: ["res://assets/sprites/pieces/BlackPieces/Bishop-Spaceship.png",                   5, 24, 24,  6],
		4: ["res://assets/sprites/pieces/BlackPieces/Rook_Spaceship.png",                     5, 24, 24,  6],
		5: ["res://assets/sprites/pieces/BlackPieces/Queen_Spaceship.png",                    5, 19, 25,  6],
		6: ["res://assets/sprites/pieces/BlackPieces/King - Planet - SpriteSheet.png",       50, 100, 100, 12],
	},
}

var piece_type: int = 0
var color: int = C.WHITE
var board_row: int = 0
var board_col: int = 0

var _pulse_material: ShaderMaterial = null


func setup(p_type: int, p_color: int, p_row: int, p_col: int) -> void:
	piece_type = p_type
	color = p_color
	board_row = p_row
	board_col = p_col
	_update_position()
	_load_sprite()
	_setup_pulse_shader()


func move_to(new_row: int, new_col: int) -> void:
	board_row = new_row
	board_col = new_col
	var tween = create_tween()
	tween.tween_property(self, "position",
		Vector2(new_col * SQUARE_SIZE + SQUARE_SIZE / 2.0,
				(7 - new_row) * SQUARE_SIZE + SQUARE_SIZE / 2.0),
		0.18).set_ease(Tween.EASE_OUT)


func set_selected(selected: bool) -> void:
	$SelectionRing.visible = selected


func set_in_check(in_check: bool) -> void:
	if _pulse_material:
		_pulse_material.set_shader_parameter("intensity", 1.0 if in_check else 0.0)


func _update_position() -> void:
	position = Vector2(
		board_col * SQUARE_SIZE + SQUARE_SIZE / 2.0,
		(7 - board_row) * SQUARE_SIZE + SQUARE_SIZE / 2.0
	)


func _setup_pulse_shader() -> void:
	if piece_type != C.KING:
		return
	var shader = load("res://assets/shaders/pulse.gdshader")
	if shader == null:
		return
	_pulse_material = ShaderMaterial.new()
	_pulse_material.shader = shader
	_pulse_material.set_shader_parameter("intensity", 0.0)
	$Sprite.material = _pulse_material


func _load_sprite() -> void:
	var data = SPRITE_DATA.get(color, {}).get(piece_type, null)

	if data == null or not ResourceLoader.exists(data[0]):
		_load_placeholder()
		return

	var path: String   = data[0]
	var frame_count: int = data[1]
	var frame_w: int   = data[2]
	var frame_h: int   = data[3]
	var fps: int       = data[4]

	var tex = load(path)
	var frames = SpriteFrames.new()
	frames.add_animation("idle")
	frames.set_animation_speed("idle", fps)
	frames.set_animation_loop("idle", true)

	for i in range(frame_count):
		var atlas = AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * frame_w, 0, frame_w, frame_h)
		frames.add_frame("idle", atlas)

	$Sprite.sprite_frames = frames

	# Escala para ~70% da casa (56px no lado maior)
	var scale_ref: int = data[5] if data.size() > 5 else maxi(frame_w, frame_h)
	$Sprite.scale = Vector2.ONE * (56.0 / float(scale_ref))

	$Sprite.play("idle")


func _load_placeholder() -> void:
	var frames = SpriteFrames.new()
	frames.add_animation("idle")
	var img = Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.9, 1.0) if color == C.WHITE else Color(0.8, 0.2, 0.9))
	var atlas = AtlasTexture.new()
	atlas.atlas = ImageTexture.create_from_image(img)
	atlas.region = Rect2(0, 0, 48, 48)
	frames.add_frame("idle", atlas)
	$Sprite.sprite_frames = frames
	$Sprite.scale = Vector2.ONE
