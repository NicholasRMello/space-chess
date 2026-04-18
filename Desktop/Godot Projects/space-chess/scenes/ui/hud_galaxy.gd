# hud_galaxy.gd
# HUD do Modo Galáxia: score, combo, barra de combo, botões de poder, game over.

extends Control

const C = preload("res://scripts/engine/constants.gd")

const ComboTextScene = preload("res://scenes/fx/combo_text.tscn")

const CARD_TEX    = preload("res://assets/ui/CardMenu/Card X6.png")
const CARD3_TEX   = preload("res://assets/ui/CardMenu/Card X3.png")
const PANEL_WIN   = preload("res://assets/ui/CardMenu/Panel Empty Green.png")
const PANEL_LOSS  = preload("res://assets/ui/CardMenu/Panel Red.png")
const ICON_WIN    = preload("res://assets/ui/Icons/07.png")  # Estrela
const ICON_LOSS   = preload("res://assets/ui/Icons/34.png")  # X / Cancelado
const BTN_NORMAL  = preload("res://assets/ui/Buttons/Button Normal.png")
const BTN_HOVER   = preload("res://assets/ui/Buttons/Button Hover.png")
const BTN_ACTIVE  = preload("res://assets/ui/Buttons/Button Active.png")
const BTN_DISABLED = preload("res://assets/ui/Buttons/Button Disable.png")

const CARD_MARGIN    = 25
const PANEL_MARGIN_H = 40
const PANEL_MARGIN_V = 18
const BTN_MARGIN     = 12

@onready var score_label:        Label          = $TopBar/ScoreLabel
@onready var wave_label:         Label          = $TopBar/WaveLabel
@onready var combo_label:        Label          = $TopBar/ComboLabel
@onready var combo_bar:          ProgressBar    = $TopBar/ComboBar
@onready var thinking_label:     Label          = $ThinkingLabel
@onready var game_over_overlay:  Control        = $GameOverOverlay
@onready var game_over_panel:    PanelContainer = $GameOverOverlay/GameOverPanel
@onready var result_banner:      NinePatchRect  = $GameOverOverlay/GameOverPanel/VBox/ResultBanner
@onready var result_label:       Label          = $GameOverOverlay/GameOverPanel/VBox/ResultBanner/ResultLabel
@onready var icon_rect:          TextureRect    = $GameOverOverlay/GameOverPanel/VBox/IconRect
@onready var icon_label:         Label          = $GameOverOverlay/GameOverPanel/VBox/IconLabel
@onready var final_score_label:  Label          = $GameOverOverlay/GameOverPanel/VBox/ScoreLabel
@onready var final_wave_label:   Label          = $GameOverOverlay/GameOverPanel/VBox/WaveLabel
@onready var dur_label:          Label          = $GameOverOverlay/GameOverPanel/VBox/DurLabel
@onready var retry_btn:          Button         = $GameOverOverlay/GameOverPanel/VBox/RetryButton
@onready var menu_btn:           Button         = $GameOverOverlay/GameOverPanel/VBox/MenuButton
@onready var powers_bar:         HBoxContainer  = $PowersBar
@onready var emp_indicator:      Label          = $EMPIndicator
@onready var pause_btn:          Button  = $PauseButton
@onready var pause_overlay:      Control = $PauseOverlay
@onready var resume_btn:         Button  = $PauseOverlay/PausePanel/VBoxPause/ResumeButton
@onready var restart_btn:        Button  = $PauseOverlay/PausePanel/VBoxPause/RestartButton
@onready var pause_menu_btn:     Button  = $PauseOverlay/PausePanel/VBoxPause/PauseMenuButton

const MAX_COMBO_DISPLAY = 10  # Combo máximo na barra (escala)

var _galaxy: GalaxyController = null
var _power_buttons: Dictionary = {}
var _selecting_shield: bool = false


func _ready() -> void:
	# Controls filhos de Node2D não recebem tamanho automático — forçar o tamanho do viewport
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_deferred("size", get_viewport_rect().size)
	get_viewport().size_changed.connect(func(): set_deferred("size", get_viewport_rect().size))
	# PASS: eventos passam pela área transparente do HUD até as Area2D do tabuleiro
	mouse_filter = Control.MOUSE_FILTER_PASS

	retry_btn.pressed.connect(_on_retry)
	menu_btn.pressed.connect(_on_menu)
	pause_btn.pressed.connect(_on_pause)
	resume_btn.pressed.connect(_on_resume_game)
	restart_btn.pressed.connect(_on_restart)
	pause_menu_btn.pressed.connect(_on_menu)
	emp_indicator.visible = false
	game_over_overlay.visible = false
	powers_bar.visible = false   # Poderes vêm do tabuleiro — botões removidos
	_style_pause_panel()


func link_controller(galaxy: GalaxyController) -> void:
	_galaxy = galaxy
	galaxy.score_changed.connect(_on_score_changed)
	galaxy.combo_changed.connect(_on_combo_changed)
	galaxy.combo_decayed.connect(_on_combo_decayed)
	galaxy.difficulty_changed.connect(_on_difficulty_changed)
	galaxy.stage_changed.connect(_on_stage_changed)
	galaxy.ai_thinking.connect(_on_ai_thinking)
	galaxy.enemy_powers_disabled.connect(_on_emp_active)
	galaxy.capture_earned.connect(_spawn_combo_text)
	galaxy.rescue_spawned.connect(_on_rescue_spawned)
	galaxy.powerup_spawned.connect(_on_powerup_spawned)

	_refresh_score(0)
	_refresh_combo(0)
	_on_difficulty_changed(0)


func _build_power_buttons() -> void:
	var power_defs = [
		["black_hole",     "Buraco Negro\n500pts",   Color(0.2, 0.0, 0.5)],
		["quantum_shield", "Escudo\n300pts",          Color(0.0, 0.4, 0.8)],
		["time_jump",      "Salto Temporal\n400pts",  Color(0.0, 0.6, 0.4)],
		["emp_pulse",      "EMP\n600pts",             Color(0.5, 0.3, 0.0)],
	]
	for def in power_defs:
		var btn = Button.new()
		btn.text = def[1]
		btn.custom_minimum_size = Vector2(120, 64)
		btn.modulate = def[2]
		btn.disabled = true
		btn.pressed.connect(_on_power_pressed.bind(def[0]))
		powers_bar.add_child(btn)
		_power_buttons[def[0]] = btn


# ── Callbacks dos Sinais ──────────────────────────────────────────────────

func _on_score_changed(score: int) -> void:
	_refresh_score(score)
	_refresh_power_buttons(score)


func _on_combo_changed(combo: int) -> void:
	_refresh_combo(combo)


func _on_combo_decayed() -> void:
	var tween = create_tween()
	tween.tween_property(combo_label, "modulate", Color(1, 0.3, 0.3), 0.1)
	tween.tween_property(combo_label, "modulate", Color(1, 1, 1), 0.3)


const DIFFICULTY_KEYS = ["DIFF_RECRUIT", "DIFF_SOLDIER", "DIFF_COMMANDER", "DIFF_ADMIRAL"]
const DIFFICULTY_COLORS = [
	Color(0.4, 1.0, 0.4),   # verde    — recruta
	Color(1.0, 1.0, 0.0),   # amarelo  — soldado
	Color(1.0, 0.6, 0.0),   # laranja  — comandante
	Color(1.0, 0.2, 0.2),   # vermelho — almirante
]
const STAGE_ROMAN = ["I", "II", "III"]

var _current_level: int = 0

func _on_difficulty_changed(level: int) -> void:
	_current_level = level
	_refresh_difficulty_label(level, 0)
	# Flash de aviso ao subir de nível
	if level > 0:
		var flash = ColorRect.new()
		flash.color = DIFFICULTY_COLORS[level]
		flash.color.a = 0.25
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(flash)
		var ftween = create_tween()
		ftween.tween_property(flash, "modulate:a", 0.0, 1.0)
		ftween.tween_callback(flash.queue_free)


func _on_stage_changed(stage_in_level: int) -> void:
	_refresh_difficulty_label(_current_level, stage_in_level)


func _refresh_difficulty_label(level: int, stage_in_level: int) -> void:
	var label: String = tr(DIFFICULTY_KEYS[level]).to_upper()
	if level < 3:
		label += "  " + STAGE_ROMAN[stage_in_level]
	else:
		label += "  ∞"
	wave_label.text = label
	wave_label.add_theme_color_override("font_color", DIFFICULTY_COLORS[level])
	var tween = create_tween()
	tween.tween_property(wave_label, "scale", Vector2(1.3, 1.3), 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(wave_label, "scale", Vector2(1.0, 1.0), 0.15)


func _on_rescue_spawned(_pos: Vector2i, _piece_type: int) -> void:
	# Indicação visual rápida no HUD (pisca o score em verde)
	var tween = create_tween()
	tween.tween_property(score_label, "modulate", Color(0.0, 1.0, 0.4), 0.1)
	tween.tween_property(score_label, "modulate", Color(1.0, 1.0, 1.0), 0.4)


func _on_powerup_spawned(_pos: Vector2i, _power_name: String) -> void:
	# Indicação visual rápida no HUD (pisca o score em ciano)
	var tween = create_tween()
	tween.tween_property(score_label, "modulate", Color(0.0, 0.898, 1.0), 0.1)
	tween.tween_property(score_label, "modulate", Color(1.0, 1.0, 1.0), 0.4)


func _on_ai_thinking(is_thinking: bool) -> void:
	thinking_label.visible = is_thinking


func _on_power_used(_power_name: String) -> void:
	pass  # Poderes agora vêm do tabuleiro — botões desabilitados no modo Galáxia


func _on_emp_active(turns_remaining: int) -> void:
	emp_indicator.visible = turns_remaining > 0
	if turns_remaining > 0:
		emp_indicator.text = tr("GALAXY_EMP_FMT") % turns_remaining


func _spawn_combo_text(pos: Vector2i, points: int) -> void:
	if _galaxy == null:
		return
	var combo = _galaxy.score_manager.combo
	if combo < 2 and points < 200:
		return  # Não exibe para capturas simples de peão

	var world_x = pos.y * 80 + 40
	var world_y = (7 - pos.x) * 80 + 40
	var screen_pos = get_viewport().get_canvas_transform() * Vector2(world_x, world_y)

	var label = ComboTextScene.instantiate()
	add_child(label)
	var msg = "+%d" % points
	if combo >= 2:
		msg += "  x%d COMBO!" % combo
	label.play(screen_pos, msg)


# ── Botões de Poder ───────────────────────────────────────────────────────

func _on_power_pressed(power_name: String) -> void:
	if _galaxy == null:
		return
	if power_name == "quantum_shield":
		_selecting_shield = true
		thinking_label.text = tr("GALAXY_SELECT_SHIELD")
		thinking_label.visible = true
		return
	_galaxy.use_power(power_name)


func on_piece_clicked_for_shield(pos: Vector2i) -> bool:
	if not _selecting_shield:
		return false
	_selecting_shield = false
	thinking_label.visible = false
	_galaxy.use_quantum_shield_on(pos)
	return true


func _refresh_power_buttons(score: int) -> void:
	for power_name in _power_buttons:
		var cost = PowerManager.POWER_COSTS.get(power_name, 9999)
		_power_buttons[power_name].disabled = score < cost


# ── Game Over ─────────────────────────────────────────────────────────────

func show_game_over_galaxy(result: String, score: int, wave: int, duration: int = 0) -> void:
	var is_loss := result == "player_lose"

	# ── Banner colorido ───────────────────────────────────────────────────
	result_banner.texture = PANEL_LOSS if is_loss else PANEL_WIN
	result_banner.patch_margin_left   = PANEL_MARGIN_H
	result_banner.patch_margin_right  = PANEL_MARGIN_H
	result_banner.patch_margin_top    = PANEL_MARGIN_V
	result_banner.patch_margin_bottom = PANEL_MARGIN_V

	# ── Ícone ─────────────────────────────────────────────────────────────
	if is_loss:
		icon_rect.visible = false
		icon_label.visible = true
	else:
		icon_rect.texture = ICON_WIN
		icon_rect.visible = true
		icon_label.visible = false

	# ── Textos ────────────────────────────────────────────────────────────
	result_label.text = tr("HUD_DEFEAT") if is_loss else tr("HUD_VICTORY")
	result_label.add_theme_color_override("font_color",
		Color(1.0, 0.35, 0.35) if is_loss else Color(0.4, 1.0, 0.5))

	final_score_label.text  = tr("GALAXY_PTS_FMT") % score
	final_wave_label.text   = tr("GALAXY_TURNS_FMT") % wave

	if duration > 0:
		dur_label.text = "%dm%02ds" % [duration / 60, duration % 60]
	else:
		dur_label.text = ""

	# ── Card X6 como fundo ────────────────────────────────────────────────
	var sb := StyleBoxTexture.new()
	sb.texture = CARD_TEX
	sb.texture_margin_left   = CARD_MARGIN
	sb.texture_margin_right  = CARD_MARGIN
	sb.texture_margin_top    = CARD_MARGIN
	sb.texture_margin_bottom = CARD_MARGIN
	game_over_panel.add_theme_stylebox_override("panel", sb)

	# ── Botões estilizados ────────────────────────────────────────────────
	_apply_button_style(retry_btn)
	_apply_button_style(menu_btn)

	# ── Animação pop-in ───────────────────────────────────────────────────
	game_over_overlay.visible  = true
	game_over_panel.scale      = Vector2(0.5, 0.5)
	game_over_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(game_over_panel, "scale",       Vector2(1.0, 1.0), 0.35)
	tween.parallel().tween_property(game_over_panel, "modulate:a", 1.0,          0.25)


func _on_retry() -> void:
	game_over_overlay.visible = false
	if _galaxy:
		_galaxy.new_galaxy_game()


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


# ── Helpers ───────────────────────────────────────────────────────────────

func _refresh_score(score: int) -> void:
	score_label.text = tr("GALAXY_SCORE_FMT") % score


func _refresh_combo(combo: int) -> void:
	if combo <= 1:
		combo_label.text = ""
		combo_bar.value = 0
	else:
		combo_label.text = tr("GALAXY_COMBO_FMT") % _galaxy.score_manager.get_combo_multiplier()
		combo_bar.value = minf(float(combo) / MAX_COMBO_DISPLAY, 1.0) * 100.0

	# Cor da barra muda com o combo
	var bar_color = Color(0.0, 0.898, 1.0).lerp(Color(1.0, 0.843, 0.0), combo_bar.value / 100.0)
	combo_bar.modulate = bar_color

func set_thinking_indicator(is_thinking: bool) -> void:
	if not _selecting_shield:
		thinking_label.visible = is_thinking
		if is_thinking:
			thinking_label.text = tr("HUD_THINKING")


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
