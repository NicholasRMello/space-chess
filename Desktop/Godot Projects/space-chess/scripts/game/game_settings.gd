# game_settings.gd
# Autoload singleton: configurações passadas entre cenas e persistidas em disco.

extends Node

const SETTINGS_PATH := "user://settings.cfg"

var difficulty:     String = "soldado"
var resume:         bool   = false
var two_player:     bool   = false
var music_enabled:  bool   = true
var language:       String = "en"


func _ready() -> void:
	load_settings()
	_register_translations()
	TranslationServer.set_locale(language)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "music_enabled", music_enabled)
	cfg.set_value("game", "language",      language)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	music_enabled = cfg.get_value("game", "music_enabled", true)
	language      = cfg.get_value("game", "language",      "en")
	if not TranslationData.LOCALES.has(language):
		language = "en"


func set_language(code: String) -> void:
	language = code
	TranslationServer.set_locale(code)
	save_settings()


func _register_translations() -> void:
	var all: Dictionary = TranslationData.get_all()
	for locale in all.keys():
		var t := Translation.new()
		t.locale = locale
		for key in all[locale].keys():
			t.add_message(key, all[locale][key])
		TranslationServer.add_translation(t)
