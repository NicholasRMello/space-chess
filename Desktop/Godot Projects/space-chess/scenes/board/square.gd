# square.gd
# Casa individual do tabuleiro.
# Visual: contorno neon via _draw(). Highlight com glow shader pulsante.

extends Node2D

const SQUARE_SIZE = 80
const NEON_BORDER  = Color(0.0, 0.898, 1.0, 0.85)
const BORDER_WIDTH = 2.0

signal clicked(row: int, col: int)
signal long_pressed(row: int, col: int)
signal long_press_released(row: int, col: int)

const LONG_PRESS_TIME := 0.4

var row: int = 0
var col: int = 0

var _press_generation: int = 0
var _long_pressed_fired: bool = false


func setup(p_row: int, p_col: int) -> void:
	row = p_row
	col = p_col
	position = Vector2(col * SQUARE_SIZE, (7 - row) * SQUARE_SIZE)
	queue_redraw()

	var shape = RectangleShape2D.new()
	shape.size = Vector2(SQUARE_SIZE, SQUARE_SIZE)
	$ClickArea/CollisionShape2D.shape = shape
	$ClickArea/CollisionShape2D.position = Vector2(SQUARE_SIZE / 2.0, SQUARE_SIZE / 2.0)

	$ClickArea.input_pickable = true
	$ClickArea.connect("input_event", _on_click_area_input_event)


func _draw() -> void:
	draw_rect(Rect2(0, 0, SQUARE_SIZE, SQUARE_SIZE), NEON_BORDER, false, BORDER_WIDTH)


func set_highlight(enabled: bool) -> void:
	$Highlight.visible = enabled
	if enabled and $Highlight.material == null:
		var mat = ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/glow.gdshader")
		$Highlight.material = mat


func _on_click_area_input_event(_viewport, event, _shape_idx) -> void:
	var is_touch: bool = event is InputEventScreenTouch
	var is_mouse: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not (is_touch or is_mouse):
		return

	if event.pressed:
		_press_generation += 1
		_long_pressed_fired = false
		var my_gen := _press_generation
		get_tree().create_timer(LONG_PRESS_TIME).timeout.connect(func() -> void:
			if my_gen == _press_generation:
				_long_pressed_fired = true
				long_pressed.emit(row, col)
		)
	else:
		_press_generation += 1
		if _long_pressed_fired:
			long_press_released.emit(row, col)
		else:
			clicked.emit(row, col)
		_long_pressed_fired = false
