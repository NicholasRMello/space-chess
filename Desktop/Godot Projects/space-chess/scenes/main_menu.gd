# main_menu.gd
# Menu principal: seleção de modo, dificuldade, leaderboard e configurações.

extends Control

const DIFFICULTIES  = ["recruta", "soldado", "comandante", "almirante"]

const BackgroundScript = preload("res://scenes/fx/background.gd")

const BTN_NORMAL    = preload("res://assets/ui/Buttons/Button Normal.png")
const BTN_HOVER     = preload("res://assets/ui/Buttons/Button Hover.png")
const BTN_ACTIVE    = preload("res://assets/ui/Buttons/Button Active.png")
const BTN_DISABLED  = preload("res://assets/ui/Buttons/Button Disable.png")
const CARD_TEX      = preload("res://assets/ui/CardMenu/Card X3.png")
const AZUWARE_LOGO  = preload("res://assets/ui/Azuware logo/AzuwareWhite.png")

# Letras do título
const LETTER_S = preload("res://assets/ui/Title/CK_StarGlowing_S.png")
const LETTER_P = preload("res://assets/ui/Title/CK_StarGlowing_P.png")
const LETTER_A = preload("res://assets/ui/Title/CK_StarGlowing_A.png")
const LETTER_C = preload("res://assets/ui/Title/CK_StarGlowing_C.png")
const LETTER_E = preload("res://assets/ui/Title/CK_StarGlowing_E.png")
const LETTER_H = preload("res://assets/ui/Title/CK_StarGlowing_H.png")

const BTN_MARGIN   = 12
const CARD_MARGIN  = 40
const LETTER_SIZE  = 72.0
const LETTER_GAP   = 6


@onready var classic_btn:     Button        = $VBox/ClassicButton
@onready var resume_btn:      Button        = $VBox/ResumeButton
@onready var galaxy_btn:      Button        = $VBox/GalaxyButton
@onready var two_player_btn:  Button        = $VBox/TwoPlayerButton
@onready var history_btn:     Button        = $VBox/HistoryButton
@onready var settings_btn:    Button        = $VBox/SettingsButton
@onready var credits_btn:     Button        = $VBox/CreditsButton
@onready var history_panel:   PanelContainer = $HistoryPanel
@onready var history_list:    VBoxContainer  = $HistoryPanel/VBox/Scroll/List
@onready var history_stats:   Label          = $HistoryPanel/VBox/StatsLabel
@onready var close_hist_btn:  Button        = $HistoryPanel/VBox/CloseButton
@onready var filter_all_btn:  Button        = $HistoryPanel/VBox/FilterRow/FilterAll
@onready var filter_cls_btn:  Button        = $HistoryPanel/VBox/FilterRow/FilterClassic
@onready var filter_gal_btn:  Button        = $HistoryPanel/VBox/FilterRow/FilterGalaxy
@onready var filter_2p_btn:   Button        = $HistoryPanel/VBox/FilterRow/Filter2P
@onready var settings_panel:  PanelContainer   = $SettingsPanel
@onready var music_toggle:    CheckButton   = $SettingsPanel/VBox/MusicRow/MusicToggle
@onready var lang_option:     OptionButton  = $SettingsPanel/VBox/LangOption
@onready var close_cfg_btn:   Button        = $SettingsPanel/VBox/CloseSettings
@onready var credits_panel:   PanelContainer = $CreditsPanel
@onready var credits_list:    VBoxContainer  = $CreditsPanel/VBox/Scroll/List
@onready var close_credits_btn: Button       = $CreditsPanel/VBox/CloseCredits
@onready var diff_panel:      PanelContainer = $DifficultyPanel
@onready var play_btn:        Button        = $DifficultyPanel/VBox/PlayButton
@onready var back_diff_btn:   Button        = $DifficultyPanel/VBox/BackDiffButton

var _save_manager: SaveManager
var _selected_diff: int = 1  # Soldado por padrão
var _history_filter: String = "all"  # "all" | "classic" | "galaxy" | "2player"
var _card_ref: NinePatchRect = null
var _title_ref: VBoxContainer = null


func _ready() -> void:
	_save_manager = SaveManager.new()
	add_child(_save_manager)

	_setup_background()
	_setup_card()
	_setup_title()
	_setup_difficulty_panel()
	_setup_settings_panel()
	_setup_buttons()
	_style_panels()

	# Hide menu for intro animation
	_card_ref.modulate.a  = 0.0
	_title_ref.modulate.a = 0.0
	$VBox.modulate.a      = 0.0

	_play_intro()
	AudioManager.play_menu_music()


# ── Setup ─────────────────────────────────────────────────────────────────────

func _setup_difficulty_panel() -> void:
	var group := ButtonGroup.new()
	var diff_btns := [
		$DifficultyPanel/VBox/DiffGroup/RecrutaBtn,
		$DifficultyPanel/VBox/DiffGroup/SoldadoBtn,
		$DifficultyPanel/VBox/DiffGroup/ComandanteBtn,
		$DifficultyPanel/VBox/DiffGroup/AlmiranteBtn,
	]
	for i in range(diff_btns.size()):
		var btn: Button = diff_btns[i]
		btn.button_group = group
		_apply_button_style(btn)
		btn.pressed.connect(func(): AudioManager.play_sfx("button"))
		btn.pressed.connect(_on_diff_selected.bind(i))

	_apply_button_style(play_btn)
	play_btn.pressed.connect(func(): AudioManager.play_sfx("button"))
	play_btn.pressed.connect(_on_play_classic)

	_apply_button_style(back_diff_btn)
	back_diff_btn.pressed.connect(func(): AudioManager.play_sfx("button"))
	back_diff_btn.pressed.connect(func(): diff_panel.visible = false)

	diff_panel.visible = false


func _setup_buttons() -> void:
	resume_btn.visible     = _save_manager.has_saved_game()
	history_panel.visible  = false
	settings_panel.visible = false
	credits_panel.visible  = false

	var main_btns = [classic_btn, resume_btn, galaxy_btn, two_player_btn,
					 history_btn, settings_btn, credits_btn,
					 close_hist_btn, close_cfg_btn, close_credits_btn]
	for btn in main_btns:
		_apply_button_style(btn)
		btn.pressed.connect(func(): AudioManager.play_sfx("button"))

	classic_btn.pressed.connect(_on_classic)  # abre painel de dificuldade
	resume_btn.pressed.connect(_on_resume)
	galaxy_btn.pressed.connect(_on_galaxy)
	two_player_btn.pressed.connect(_on_two_player)
	history_btn.pressed.connect(_on_history)
	settings_btn.pressed.connect(_on_settings)
	close_hist_btn.pressed.connect(func(): history_panel.visible = false)
	close_cfg_btn.pressed.connect(func(): settings_panel.visible = false)
	credits_btn.pressed.connect(_on_credits)
	close_credits_btn.pressed.connect(func(): credits_panel.visible = false)

	# Filtros do histórico
	var filter_group := ButtonGroup.new()
	for btn in [filter_all_btn, filter_cls_btn, filter_gal_btn, filter_2p_btn]:
		btn.button_group = filter_group
	filter_all_btn.pressed.connect(func(): _set_history_filter("all"))
	filter_cls_btn.pressed.connect(func(): _set_history_filter("classic"))
	filter_gal_btn.pressed.connect(func(): _set_history_filter("galaxy"))
	filter_2p_btn.pressed.connect(func(): _set_history_filter("2player"))


func _setup_settings_panel() -> void:
	# Música
	music_toggle.button_pressed = GameSettings.music_enabled
	music_toggle.toggled.connect(_on_music_toggled)

	# Idiomas — todos habilitados
	for label in TranslationData.LOCALE_LABELS:
		lang_option.add_item(label)
	var saved_idx: int = TranslationData.LOCALES.find(GameSettings.language)
	lang_option.selected = max(saved_idx, 0)
	lang_option.item_selected.connect(_on_language_selected)


func _setup_background() -> void:
	var bg = BackgroundScript.new()
	add_child(bg)
	move_child(bg, 0)
	bg.set_menu_texture()


func _setup_card() -> void:
	var card = NinePatchRect.new()
	card.texture = CARD_TEX
	card.patch_margin_left   = CARD_MARGIN
	card.patch_margin_right  = CARD_MARGIN
	card.patch_margin_top    = CARD_MARGIN
	card.patch_margin_bottom = CARD_MARGIN
	card.anchor_left   = 0.5
	card.anchor_right  = 0.5
	card.anchor_top    = 0.5
	card.anchor_bottom = 0.5
	card.offset_left   = -185.0
	card.offset_right  =  185.0
	card.offset_top    = -131.0
	card.offset_bottom =  366.0
	add_child(card)
	move_child(card, 0)
	_card_ref = card


func _setup_title() -> void:
	# Duas linhas de letras neon: "SPACE" / "CHESS"
	var rows: Array = [
		[LETTER_S, LETTER_P, LETTER_A, LETTER_C, LETTER_E],
		[LETTER_C, LETTER_H, LETTER_E, LETTER_S, LETTER_S],
	]

	# LETTER_SIZE=72, 5×72 + 4×6 = 384 → ±192  |  2×72 + 8 = 152px tall
	var title_vbox := VBoxContainer.new()
	title_vbox.add_theme_constant_override("separation", 8)
	title_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vbox.anchor_left   = 0.5
	title_vbox.anchor_right  = 0.5
	title_vbox.anchor_top    = 0.5
	title_vbox.anchor_bottom = 0.5
	title_vbox.offset_left   = -192.0
	title_vbox.offset_right  =  192.0
	title_vbox.offset_top    = -298.0   # balanced: (152+15+428)/2 ≈ 298 above center
	title_vbox.offset_bottom = -146.0   # 152px tall
	add_child(title_vbox)
	move_child(title_vbox, 1)
	_title_ref = title_vbox

	for row in rows:
		var hbox := HBoxContainer.new()
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("separation", LETTER_GAP)
		hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_vbox.add_child(hbox)
		for tex in row:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.custom_minimum_size = Vector2(LETTER_SIZE, LETTER_SIZE)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(tr)


func _play_intro() -> void:
	var vp := get_viewport_rect().size

	# CanvasLayer garante render acima de tudo
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)

	# Véu cinematográfico (some gradualmente com o menu)
	var veil := ColorRect.new()
	veil.color = Color(0.0, 0.02, 0.1, 0.72)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.modulate.a = 0.0
	canvas.add_child(veil)

	# ── Logo Azuware ─────────────────────────────────────────────────────────
	# Lê dimensões reais do PNG → calcula altura proporcional para 82% da largura
	var native := AZUWARE_LOGO.get_size()
	var az_w   := vp.x * 0.82
	var az_h   := native.y * (az_w / native.x) if native.x > 0 else vp.y * 0.15
	var az     := TextureRect.new()
	az.texture             = AZUWARE_LOGO
	az.stretch_mode        = TextureRect.STRETCH_SCALE   # preenche o rect exato (proporções já corretas)
	az.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
	az.mouse_filter        = Control.MOUSE_FILTER_IGNORE
	az.custom_minimum_size = Vector2(az_w, az_h)
	az.modulate.a          = 0.0
	canvas.add_child(az)
	# set_deferred garante que tamanho e posição não sejam resetados pelo layout
	az.set_deferred("size",     Vector2(az_w, az_h))
	az.set_deferred("position", Vector2(vp.x * 0.5 - az_w * 0.5, vp.y * 0.5 - az_h * 0.5))

	# ── Letras SPACE CHESS splash ────────────────────────────────────────────
	# Geometria IDÊNTICA a _title_ref para que o swap final seja invisível.
	# Aparência "splash maior" vem do scale inicial, não de tamanhos diferentes.
	const SPLASH_SCALE := 1.40
	var s_letter := LETTER_SIZE          # 72
	var s_h_gap  := LETTER_GAP           # 6 — HBox letras
	var s_v_gap  := 8                    # VBox linhas — bate com _setup_title
	var sw       := 5.0 * s_letter + 4.0 * s_h_gap   # 384
	var sh       := 2.0 * s_letter + s_v_gap         # 152
	var piv      := Vector2(sw * 0.5, sh * 0.5)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", s_v_gap)
	sv.alignment           = BoxContainer.ALIGNMENT_CENTER
	sv.mouse_filter        = Control.MOUSE_FILTER_IGNORE
	sv.custom_minimum_size = Vector2(sw, sh)
	sv.position            = Vector2(vp.x * 0.5 - piv.x, vp.y * 0.5 - piv.y)
	sv.pivot_offset        = piv
	sv.scale               = Vector2(SPLASH_SCALE, SPLASH_SCALE)
	sv.modulate.a          = 0.0
	canvas.add_child(sv)

	var s_rows := [
		[LETTER_S, LETTER_P, LETTER_A, LETTER_C, LETTER_E],
		[LETTER_C, LETTER_H, LETTER_E, LETTER_S, LETTER_S],
	]
	for row in s_rows:
		var hb := HBoxContainer.new()
		hb.alignment    = BoxContainer.ALIGNMENT_CENTER
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", s_h_gap)
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_child(hb)
		for tex in row:
			var tr := TextureRect.new()
			tr.texture             = tex
			tr.custom_minimum_size = Vector2(s_letter, s_letter)
			tr.stretch_mode        = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
			tr.mouse_filter        = Control.MOUSE_FILTER_IGNORE
			hb.add_child(tr)

	# Alvo: scale 1.0 e posição idêntica a _title_ref (offset_top=-298, centrado em x)
	var target_pos   := Vector2(vp.x * 0.5 - piv.x, vp.y * 0.5 - 222.0 - piv.y)
	var target_scale := Vector2.ONE

	# ── Sequência — tudo TRANS_SINE para máxima suavidade ────────────────────
	var tw := create_tween()

	# F1 — véu surge, logo dissolve suavemente
	tw.tween_property(veil, "modulate:a", 1.0, 0.9) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(az, "modulate:a", 1.0, 1.1).set_delay(0.25) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)

	# F2 — respira na logo
	tw.tween_interval(1.6)

	# F3 — crossfade suave: logo dissolve, título emerge
	tw.tween_property(az, "modulate:a", 0.0, 1.0) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(sv, "modulate:a", 1.0, 1.1).set_delay(0.2) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

	# F4 — respira no título
	tw.tween_interval(1.6)

	# F5 — título desliza suavemente para a posição do menu
	tw.tween_property(sv, "position", target_pos, 1.0) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(sv, "scale", target_scale, 1.0) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(veil, "modulate:a", 0.0, 0.85).set_delay(0.15) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_card_ref, "modulate:a", 1.0, 0.8).set_delay(0.3) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property($VBox, "modulate:a", 1.0, 0.75).set_delay(0.5) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)

	# F6 — título real assume no lugar, glow começa
	tw.tween_callback(func():
		_title_ref.modulate.a = 1.0
		canvas.queue_free()
		_start_title_glow()
	)


func _start_title_glow() -> void:
	if _title_ref == null:
		return
	var glow := create_tween().set_loops()
	glow.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	glow.tween_property(_title_ref, "modulate", Color(1.4, 1.4, 1.8, 1.0), 1.6)
	glow.tween_property(_title_ref, "modulate", Color(0.85, 0.85, 1.0, 0.85), 1.6)


func _apply_card_style(panel: PanelContainer) -> void:
	var sb := StyleBoxTexture.new()
	sb.texture = CARD_TEX
	sb.texture_margin_left   = CARD_MARGIN
	sb.texture_margin_right  = CARD_MARGIN
	sb.texture_margin_top    = CARD_MARGIN
	sb.texture_margin_bottom = CARD_MARGIN
	panel.add_theme_stylebox_override("panel", sb)


func _style_panels() -> void:
	# Card X3 como fundo de todos os painéis
	for panel in [history_panel, settings_panel, diff_panel, credits_panel]:
		_apply_card_style(panel)

	# Botões de filtro do histórico (toggle, menores)
	for btn: Button in [filter_all_btn, filter_cls_btn, filter_gal_btn, filter_2p_btn]:
		btn.add_theme_stylebox_override("normal",   _make_stylebox(BTN_NORMAL))
		btn.add_theme_stylebox_override("hover",    _make_stylebox(BTN_HOVER))
		btn.add_theme_stylebox_override("pressed",  _make_stylebox(BTN_ACTIVE))
		btn.add_theme_stylebox_override("disabled", _make_stylebox(BTN_DISABLED))
		btn.add_theme_stylebox_override("focus",    _make_stylebox(BTN_HOVER))
		btn.add_theme_color_override("font_color",          Color(0.0, 0.9, 1.0))
		btn.add_theme_color_override("font_hover_color",    Color(1.0, 1.0, 1.0))
		btn.add_theme_color_override("font_pressed_color",  Color(1.0, 1.0, 1.0))
		btn.custom_minimum_size = Vector2(0, 40)


# ── Estilos de botão ──────────────────────────────────────────────────────────

func _make_stylebox(tex: Texture2D) -> StyleBoxTexture:
	var sb = StyleBoxTexture.new()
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
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.5))
	btn.custom_minimum_size = Vector2(228, 48)


# ── Navegação ─────────────────────────────────────────────────────────────────

func _on_diff_selected(idx: int) -> void:
	_selected_diff = idx


func _on_classic() -> void:
	diff_panel.visible = true


func _on_play_classic() -> void:
	GameSettings.difficulty  = DIFFICULTIES[_selected_diff]
	GameSettings.resume      = false
	GameSettings.two_player  = false
	diff_panel.visible = false
	get_tree().change_scene_to_file("res://scenes/board/board.tscn")


func _on_two_player() -> void:
	GameSettings.two_player = true
	GameSettings.resume     = false
	get_tree().change_scene_to_file("res://scenes/board/board.tscn")


func _on_resume() -> void:
	GameSettings.resume = true
	get_tree().change_scene_to_file("res://scenes/board/board.tscn")


func _on_galaxy() -> void:
	get_tree().change_scene_to_file("res://scenes/board/board_galaxy.tscn")


func _on_history() -> void:
	_history_filter = "all"
	filter_all_btn.button_pressed = true
	_populate_history()
	history_panel.visible = true


func _set_history_filter(filter: String) -> void:
	_history_filter = filter
	_populate_history()


func _on_settings() -> void:
	settings_panel.visible = true


# ── Créditos ──────────────────────────────────────────────────────────────────

const CREDITS = [
	["Soundtrack",            "Leohpaz",              "itch.io"],
	["Backgrounds",           "screamingbrainstudios", "itch.io"],
	["UI SFX",                "oinky55",              "itch.io"],
	["Hologram UI & Icons",   "wenrexa",              "itch.io"],
	["Title Starglow",        "creativk",             "itch.io"],
	["All Pieces",            "cuxrie",               "itch.io"],
	["Font",                  "helianthus-games",     "itch.io"],
	["Black Team ExoPlanet",  "deep-fold",            "itch.io"],
	["White Team ExoPlanet",  "foozlecc",             "itch.io"],
]


func _on_credits() -> void:
	_populate_credits()
	credits_panel.visible = true


func _populate_credits() -> void:
	for child in credits_list.get_children():
		child.queue_free()

	for entry in CREDITS:
		var category: String = entry[0]
		var author:   String = entry[1]
		var source:   String = entry[2]

		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		credits_list.add_child(row)

		var cat_lbl := Label.new()
		cat_lbl.text = category
		cat_lbl.add_theme_font_size_override("font_size", 14)
		cat_lbl.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0))
		row.add_child(cat_lbl)

		var auth_lbl := Label.new()
		auth_lbl.text = "    %s — %s" % [author, source]
		auth_lbl.add_theme_font_size_override("font_size", 12)
		auth_lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
		row.add_child(auth_lbl)


# ── Configurações ─────────────────────────────────────────────────────────────

func _on_music_toggled(enabled: bool) -> void:
	AudioManager.set_music_enabled(enabled)


func _translated_difficulty(diff: String) -> String:
	match diff:
		"recruta":    return tr("DIFF_RECRUIT")
		"soldado":    return tr("DIFF_SOLDIER")
		"comandante": return tr("DIFF_COMMANDER")
		"almirante":  return tr("DIFF_ADMIRAL")
	return diff.capitalize()


func _on_language_selected(idx: int) -> void:
	GameSettings.set_language(TranslationData.LOCALES[idx])
	get_tree().reload_current_scene()


# ── Histórico de partidas ─────────────────────────────────────────────────────

func _populate_history() -> void:
	for child in history_list.get_children():
		child.queue_free()

	var all_entries: Array = _save_manager.load_history()

	var entries: Array = []
	for e in all_entries:
		var mode: String = e.get("mode", "")
		if _history_filter == "all" or mode == _history_filter:
			entries.append(e)

	history_stats.text = _build_stats_text(entries)

	if entries.is_empty():
		var lbl := Label.new()
		lbl.text = tr("HISTORY_EMPTY")
		lbl.add_theme_font_size_override("font_size", 13)
		history_list.add_child(lbl)
		return

	var sorted: Array = entries.duplicate()
	sorted.reverse()
	for e in sorted:
		history_list.add_child(_make_entry_label(e))


func _build_stats_text(entries: Array) -> String:
	if entries.is_empty():
		return ""

	var total: int = entries.size()
	var wins: int   = 0
	var losses: int = 0
	var draws: int  = 0
	var total_moves: int = 0
	var total_dur: int   = 0
	var best_score: int  = 0

	for e in entries:
		var r: String = e.get("result", "")
		if r == "win":    wins   += 1
		elif r == "loss": losses += 1
		elif r == "draw": draws  += 1
		total_moves += int(e.get("moves", 0))
		total_dur   += int(e.get("duration", 0))
		var sc: int = int(e.get("score", 0))
		if sc > best_score:
			best_score = sc

	var avg_moves: int   = total_moves / total if total > 0 else 0
	var avg_dur_m: int   = (total_dur / total / 60) if total > 0 else 0
	var avg_dur_s: int   = (total_dur / total % 60) if total > 0 else 0

	var parts := []
	parts.append(tr("HISTORY_MATCHES") % total)
	if wins > 0 or losses > 0 or draws > 0:
		parts.append(tr("HISTORY_WLD") % [wins, losses, draws])
	if avg_moves > 0:
		parts.append(tr("HISTORY_AVG") % [avg_moves, avg_dur_m, avg_dur_s])
	if best_score > 0:
		parts.append(tr("HISTORY_BEST") % best_score)
	return "  |  ".join(parts)


func _make_entry_label(e: Dictionary) -> Label:
	var mode: String   = e.get("mode", "?")
	var result: String = e.get("result", "?")
	var date: String   = e.get("date", "")
	var moves: int     = int(e.get("moves", 0))
	var dur: int       = int(e.get("duration", 0))
	var diff: String   = e.get("difficulty", "")
	var score: int     = int(e.get("score", 0))
	var wave: int      = int(e.get("wave", 0))

	var result_icon := ""
	match result:
		"win":   result_icon = "[V]"
		"loss":  result_icon = "[D]"
		"draw":  result_icon = "[E]"
		"white": result_icon = "[B]"
		"black": result_icon = "[P]"
		_:       result_icon = "[?]"

	var mode_label := ""
	match mode:
		"classic": mode_label = tr("FILTER_CLASSIC")
		"galaxy":  mode_label = tr("FILTER_GALAXY")
		"2player": mode_label = tr("FILTER_2P")

	var dur_str := "%dm%02ds" % [dur / 60, dur % 60]
	var line := "%s %s" % [result_icon, mode_label]
	if diff != "":
		line += " (%s)" % _translated_difficulty(diff)
	if mode == "galaxy":
		line += "  " + (tr("HISTORY_GALAXY_FMT") % [score, wave, dur_str])
	elif moves > 0:
		line += "  " + (tr("HISTORY_MOVES_FMT") % [moves, dur_str])
	if date != "":
		line += "  %s" % date

	var lbl := Label.new()
	lbl.text = line
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	match result:
		"win":  lbl.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
		"loss": lbl.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
		"draw": lbl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.5))
	return lbl
