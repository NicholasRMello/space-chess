# capture_explosion.gd
# Animação de explosão ao capturar uma peça.
# Usa os spritesheets de explosão e se auto-destrói ao terminar.

extends Node2D

# Usa a explosão branca (cyan) para todas as capturas — fica bem no fundo escuro
const EXPLOSION_PATH = "res://assets/sprites/pieces/WhitePieces/Explosion_mainPieces.png"
const FRAME_COUNT = 9
const FRAME_W     = 40
const FRAME_H     = 40
const FPS         = 16


func play(world_pos: Vector2) -> void:
	position = world_pos

	if not ResourceLoader.exists(EXPLOSION_PATH):
		queue_free()
		return

	var tex = load(EXPLOSION_PATH)
	var frames = SpriteFrames.new()
	frames.add_animation("explode")
	frames.set_animation_speed("explode", FPS)
	frames.set_animation_loop("explode", false)

	for i in range(FRAME_COUNT):
		var atlas = AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * FRAME_W, 0, FRAME_W, FRAME_H)
		frames.add_frame("explode", atlas)

	$Sprite.sprite_frames = frames
	$Sprite.scale = Vector2(2.5, 2.5)
	$Sprite.animation_finished.connect(queue_free)
	$Sprite.play("explode")
