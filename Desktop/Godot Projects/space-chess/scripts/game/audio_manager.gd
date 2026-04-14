# audio_manager.gd
# Autoload singleton: gerencia SFX e música (intro → loop menu, música de partida).

extends Node

# ── Caminhos ─────────────────────────────────────────────────────────────────

const SFX_PATHS := {
	"move":       "res://assets/audio/sfx/move.ogg",
	"capture":    "res://assets/audio/sfx/WhenGetPiecesFromEnemy.mp3",
	"check":      "res://assets/audio/sfx/check.ogg",
	"checkmate":  "res://assets/audio/sfx/checkmate.ogg",
	"powerup":    "res://assets/audio/sfx/powerup.ogg",
	"combo":      "res://assets/audio/sfx/combo.ogg",
	"button":     "res://assets/audio/sfx/Buttons.mp3",
	"pause":      "res://assets/audio/sfx/Pause.mp3",
	"game_start": "res://assets/audio/sfx/WhenStartsAMatch.mp3",
}

const MUSIC_INTRO_PATH := "res://assets/audio/music/Building_a_Colony_Intro.ogg"
const MUSIC_LOOP_PATH  := "res://assets/audio/music/Building_a_Colony_Loop.ogg"
const MUSIC_MATCH_PATH := "res://assets/audio/music/Match-Stillness_of_Space.ogg"

# ── Estado ────────────────────────────────────────────────────────────────────

enum MusicState { NONE, MENU, MATCH }

var _current_state: MusicState = MusicState.NONE
var _intro_played:  bool       = false  # true após a intro tocar uma vez por sessão

# ── Nós ───────────────────────────────────────────────────────────────────────

var _sfx_player:   AudioStreamPlayer
var _intro_player: AudioStreamPlayer   # intro do menu (toca uma vez)
var _music_player: AudioStreamPlayer   # loop menu ou música de partida
var _sfx_cache:    Dictionary = {}


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX"
	add_child(_sfx_player)

	_intro_player = AudioStreamPlayer.new()
	_intro_player.bus = "Music"
	_intro_player.volume_db = -6.0
	add_child(_intro_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.volume_db = -6.0
	add_child(_music_player)

	_intro_player.finished.connect(_on_intro_finished)
	_preload_sfx()


# ── SFX ───────────────────────────────────────────────────────────────────────

func _preload_sfx() -> void:
	for key in SFX_PATHS:
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_sfx_cache[key] = load(path)


func play_sfx(sfx_name: String) -> void:
	if not _sfx_cache.has(sfx_name):
		return
	_sfx_player.stream = _sfx_cache[sfx_name]
	_sfx_player.play()


# ── Música do Menu ────────────────────────────────────────────────────────────

func play_menu_music() -> void:
	_current_state = MusicState.MENU
	if not GameSettings.music_enabled:
		return
	_music_player.stop()
	if _intro_played:
		# Retornou ao menu — pula direto pro loop
		_play_menu_loop()
	else:
		# Primeira vez no jogo — toca a intro
		_intro_played = true
		if ResourceLoader.exists(MUSIC_INTRO_PATH):
			_intro_player.stream = load(MUSIC_INTRO_PATH)
			_intro_player.play()
		else:
			_play_menu_loop()


func _on_intro_finished() -> void:
	# Intro terminou — encadeia o loop sem silêncio
	if _current_state == MusicState.MENU:
		_play_menu_loop()


func _play_menu_loop() -> void:
	if not GameSettings.music_enabled:
		return
	_intro_player.stop()
	if not ResourceLoader.exists(MUSIC_LOOP_PATH):
		return
	var stream = load(MUSIC_LOOP_PATH) as AudioStreamOggVorbis
	if stream:
		stream.loop = true
	_music_player.stream = stream
	_music_player.play()


# ── Música de Partida ─────────────────────────────────────────────────────────

func play_match_music() -> void:
	_current_state = MusicState.MATCH
	if not GameSettings.music_enabled:
		return
	_intro_player.stop()
	_music_player.stop()
	if not ResourceLoader.exists(MUSIC_MATCH_PATH):
		return
	var stream = load(MUSIC_MATCH_PATH) as AudioStreamOggVorbis
	if stream:
		stream.loop = true
	_music_player.stream = stream
	_music_player.play()


# ── Controle Geral ────────────────────────────────────────────────────────────

func stop_music() -> void:
	_intro_player.stop()
	_music_player.stop()


func set_music_enabled(enabled: bool) -> void:
	GameSettings.music_enabled = enabled
	GameSettings.save_settings()
	if enabled:
		match _current_state:
			MusicState.MENU:  play_menu_music()
			MusicState.MATCH: play_match_music()
	else:
		stop_music()
