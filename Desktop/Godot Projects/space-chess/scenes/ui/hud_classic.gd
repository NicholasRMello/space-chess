# hud_classic.gd
# HUD do Modo Clássico: indicador de IA pensando e tela de fim de jogo.

extends Control

const CARD_TEX    = preload("res://assets/ui/CardMenu/Card X6.png")
const CARD3_TEX   = preload("res://assets/ui/CardMenu/Card X3.png")
const PANEL_WIN   = preload("res://assets/ui/CardMenu/Panel Empty Green.png")
const PANEL_LOSS  = preload("res://assets/ui/CardMenu/Panel Red.png")
const PANEL_DRAW  = preload("res://assets/ui/CardMenu/Panel Empty.png")
const ICON_WIN    = preload("res://assets/ui/Icons/07.png")  # Estrela
const ICON_LOSS   = preload("res://assets/ui/Icons/34.png")  # X / Cancelado
const ICON_DRAW   = preload("res://assets/ui/Icons/18.png")  # Escudo
const BTN_NORMAL  = preload("res://assets/ui/Buttons/Button Normal.png")
const BTN_HOVER   = preload("res://assets/ui/Buttons/Button Hover.png")
const BTN_ACTIVE  = preload("res://assets/ui/Buttons/Button Active.png")
const BTN_DISABLED = preload("res://assets/ui/Buttons/Button Disable.png")

const CARD_MARGIN  = 25
const PANEL_MARGIN_H = 40
const PANEL_MARGIN_V = 18
const BTN_MARGIN   = 12

@onready var turn_label:        Label          = $TurnLabel
@onready var thinking_label:    Label          = $ThinkingLabel
@onready var game_over_overlay: Control        = $GameOverOverlay
@onready var game_over_panel:   PanelContainer = $GameOverOverlay/GameOverPanel
@onready var result_banner:     NinePatchRect  = $GameOverOverlay/GameOverPanel/VBox/ResultBanner
@onready var result_label:      Label          = $GameOverOverlay/GameOverPanel/VBox/ResultBanner/ResultLabel
@onready var icon_rect:         TextureRect    = $GameOverOverlay/GameOverPanel/VBox/IconRect
@onready var icon_label:        Label          = $GameOverOverlay/GameOverPanel/VBox/IconLabel
@onready var stats_label:       Label          = $GameOverOverlay/GameOverPanel/VBox/StatsLabel
@onready var new_game_btn:      Button         = $GameOverOverlay/GameOverPanel/VBox/NewGameButton
@onready var menu_btn:          Button         = $GameOverOverlay/GameOverPanel/VBox/MenuButton
@onready var pause_btn:         Button  = $PauseButton
@onready var pause_overlay:     Control = $PauseOverlay
@onready var resume_btn:        Button  = $PauseOverlay/PausePanel/VBoxPause/ResumeButton
@onready var restart_btn:       Button  = $PauseOverlay/PausePanel/VBoxPause/RestartButton
@onready var pause_menu_btn:    Button  = $PauseOverlay/PausePanel/VBoxPause/PauseMenuButton


func _ready() -> void:
	if GameSettings.two_player:
		turn_label.visible = true
		update_turn_label(1)
	else:
		turn_label.visible = false

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_deferred("size", get_viewport_rect().size)
	get_viewport().size_changed.connect(func(): set_deferred("size", get_viewport_rect().size))
	mouse_filter = Control.MOUSE_FILTER_PASS

	new_game_btn.pressed.connect(_on_new_game)
	menu_btn.pressed.connect(_on_menu)
	pause_btn.pressed.connect(_on_pause)
	resume_btn.pressed.connect(_on_resume_game)
	restart_btn.pressed.connect(_on_restart)
	pause_menu_btn.pressed.connect(_on_menu)
	_style_pause_panel()


func update_turn_label(turn: int) -> void:
	if turn == 1:  # WHITE
		turn_label.text = "⬜  VEZ DAS BRANCAS"
		turn_label.add_theme_color_override("font_color", Color(0.9, 0.9, 1.0))
	else:          # BLACK
		turn_label.text = "⬛  VEZ DAS PRETAS"
		turn_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.8))


func set_thinking_indicator(is_thinking: bool) -> void:
	thinking_label.visible = is_thinking


# result: "win" | "loss" | "draw" | "white" | "black"
# moves: fullmove_number; duration: segundos
func show_game_over(result: String, moves: int, duration: int) -> void:
	# ── Banner de resultado (Panel colorido) ──────────────────────────────
	match result:
		"win", "white": result_banner.texture = PANEL_WIN
		"loss", "black": result_banner.texture = PANEL_LOSS
		_:               result_banner.texture = PANEL_DRAW
	result_banner.patch_margin_left   = PANEL_MARGIN_H
	result_banner.patch_margin_right  = PANEL_MARGIN_H
	result_banner.patch_margin_top    = PANEL_MARGIN_V
	result_banner.patch_margin_bottom = PANEL_MARGIN_V

	# ── Ícone central ─────────────────────────────────────────────────────
	match result:
		"win", "white":
			icon_rect.texture = ICON_WIN
			icon_rect.visible = true
			icon_label.visible = false
		"loss", "black":
			icon_rect.visible = false
			icon_label.visible = true
		_:
			icon_rect.texture = ICON_DRAW
			icon_rect.visible = true
			icon_label.visible = false

	# ── Texto e cor do título ─────────────────────────────────────────────
	match result:
		"win":   result_label.text = "VITÓRIA!"
		"loss":  result_label.text = "DERROTA"
		"draw":  result_label.text = "EMPATE"
		"white": result_label.text = "BRANCAS VENCEM!"
		"black": result_label.text = "PRETAS VENCEM!"

	match result:
		"win":            result_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5))
		"loss":           result_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		"white", "black": result_label.add_theme_color_override("font_color", Color(0.0, 0.9, 1.0))
		_:                result_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.5))

	# ── Stats (lances + duração) ──────────────────────────────────────────
	if moves > 0:
		var dur_str := "%dm%02ds" % [duration / 60, duration % 60]
		stats_label.text = "%d lances  ·  %s" % [moves, dur_str]
	else:
		stats_label.text = ""

	# ── Card principal (Card X6) ──────────────────────────────────────────
	var sb := StyleBoxTexture.new()
	sb.texture = CARD_TEX
	sb.texture_margin_left   = CARD_MARGIN
	sb.texture_margin_right  = CARD_MARGIN
	sb.texture_margin_top    = CARD_MARGIN
	sb.texture_margin_bottom = CARD_MARGIN
	game_over_panel.add_theme_stylebox_override("panel", sb)

	# ── Botões estilizados ────────────────────────────────────────────────
	_apply_button_style(new_game_btn)
	_apply_button_style(menu_btn)

	# ── Animação pop-in ───────────────────────────────────────────────────
	game_over_overlay.visible  = true
	game_over_panel.scale      = Vector2(0.5, 0.5)
	game_over_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(game_over_panel, "scale",       Vector2(1.0, 1.0), 0.35)
	tween.parallel().tween_property(game_over_panel, "modulate:a", 1.0,          0.25)


func _on_new_game() -> void:
	game_over_overlay.visible = false
	var controller = get_tree().get_first_node_in_group("game_controller")
	if controller:
		controller.new_game()
	else:
		get_tree().reload_current_scene()


func _on_pause() -> void:
	AudioManager.play_sfx("pause")
	pause_overlay.visible = true
	pause_btn.visible = false


func _on_resume_game() -> void:
	pause_overlay.visible = false
	pause_btn.visible = true


func _on_restart() -> void:
	get_tree().reload_current_scene()


func _on_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


# ── Pause panel ──────────────────────────────────────────────────────────────

func _style_pause_panel() -> void:
	var pause_panel: PanelContainer = $PauseOverlay/PausePanel
	var sb := StyleBoxTexture.new()
	sb.texture = CARD3_TEX
	sb.texture_margin_left   = CARD_MARGIN
	sb.texture_margin_right  = CARD_MARGIN
	sb.texture_margin_top    = CARD_MARGIN
	sb.texture_margin_bottom = CARD_MARGIN
	pause_panel.add_theme_stylebox_override("panel", sb)
	for btn: Button in [resume_btn, restart_btn, pause_menu_btn]:
		_apply_button_style(btn)


# ── Helpers de estilo ─────────────────────────────────────────────────────────

func _make_stylebox(tex: Texture2D) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left   = BTN_MARGIN
	sb.texture_margin_right  = BTN_MARGIN
	sb.texture_margin_top    = BTN_MARGIN
	sb.texture_margin_bottom = BTN_MARGIN
	return sb


func _apply_button_style(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal",   _make_stylebox(BTN_NORMAL))
	btn.add_theme_stylebox_override("hover",    _make_stylebox(BTN_HOVER))
	btn.add_theme_stylebox_override("pressed",  _make_stylebox(BTN_ACTIVE))
	btn.add_theme_stylebox_override("disabled", _make_stylebox(BTN_DISABLED))
	btn.add_theme_stylebox_override("focus",    _make_stylebox(BTN_HOVER))
	btn.add_theme_color_override("font_color",          Color(0.0, 0.9, 1.0))
	btn.add_theme_color_override("font_hover_color",    Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color",  Color(1.0, 1.0, 1.0))
	btn.custom_minimum_size = Vector2(228, 48)
