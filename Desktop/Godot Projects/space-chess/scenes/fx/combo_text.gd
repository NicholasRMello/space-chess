# combo_text.gd
# Texto flutuante de combo/score que sobe e desaparece com Tween.

extends Label

func play(world_pos: Vector2, message: String) -> void:
	text = message
	global_position = world_pos - Vector2(50, 40)

	var tween = create_tween()
	# Escala de entrada
	scale = Vector2(0.4, 0.4)
	modulate.a = 1.0
	tween.tween_property(self, "scale", Vector2(1.2, 1.2), 0.15).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.05)
	# Sobe e desaparece
	tween.tween_property(self, "global_position", global_position - Vector2(0, 60), 0.6).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.2)
	tween.tween_callback(queue_free)
