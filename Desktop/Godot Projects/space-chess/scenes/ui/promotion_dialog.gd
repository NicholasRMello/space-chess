# promotion_dialog.gd
# Diálogo modal para escolha de peça na promoção de peão.
# Uso: await dialog.ask() → retorna C.QUEEN/ROOK/BISHOP/KNIGHT.

extends CanvasLayer
class_name PromotionDialog

signal chosen(piece_type: int)

const C = preload("res://scripts/engine/constants.gd")

const OPTIONS = [
	[C.QUEEN,  "PIECE_QUEEN"],
	[C.ROOK,   "PIECE_ROOK"],
	[C.BISHOP, "PIECE_BISHOP"],
	[C.KNIGHT, "PIECE_KNIGHT"],
]


func _init() -> void:
	layer = 50


func _ready() -> void:
	_build()
	visible = false


func _build() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left   = 0.5
	panel.anchor_right  = 0.5
	panel.anchor_top    = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left   = -140.0
	panel.offset_right  =  140.0
	panel.offset_top    = -170.0
	panel.offset_bottom =  170.0
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "PROMOTION_TITLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0))
	title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(title)

	for opt in OPTIONS:
		var piece_type: int = opt[0]
		var key: String = opt[1]
		var btn := Button.new()
		btn.text = key
		btn.custom_minimum_size = Vector2(240, 44)
		btn.pressed.connect(func() -> void: _on_picked(piece_type))
		vbox.add_child(btn)


func _make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.17, 0.95)
	sb.border_color = Color(0.0, 0.898, 1.0)
	sb.border_width_left   = 2
	sb.border_width_right  = 2
	sb.border_width_top    = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left     = 8
	sb.corner_radius_top_right    = 8
	sb.corner_radius_bottom_left  = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left   = 18
	sb.content_margin_right  = 18
	sb.content_margin_top    = 16
	sb.content_margin_bottom = 16
	return sb


func _on_picked(piece_type: int) -> void:
	visible = false
	chosen.emit(piece_type)


func ask() -> int:
	visible = true
	var piece_type: int = await chosen
	return piece_type
