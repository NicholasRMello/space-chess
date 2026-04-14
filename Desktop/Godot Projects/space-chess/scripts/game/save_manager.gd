# save_manager.gd
# Persistência de partida em andamento e histórico de partidas.

class_name SaveManager
extends Node

const SAVE_PATH    := "user://savegame.json"
const HISTORY_PATH := "user://history.json"
const MAX_HISTORY  := 100


# ── Partida em andamento ──────────────────────────────────────────────────────

func save_game(data: Dictionary) -> void:
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))
	file.close()


func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var result = JSON.parse_string(text)
	if result == null or not result is Dictionary:
		return {}
	return result


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func has_saved_game() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


# ── Histórico de partidas ─────────────────────────────────────────────────────
#
# Cada entrada:
# {
#   "date":       String,   # "2026-04-13 14:32"
#   "mode":       String,   # "classic" | "galaxy" | "2player"
#   "difficulty": String,   # "recruta" | "soldado" | "comandante" | "almirante" | ""
#   "color":      String,   # "white" | "black" | ""  (vazio em galaxy/2player)
#   "result":     String,   # "win" | "loss" | "draw" | "white" | "black" (2p)
#   "moves":      int,      # lances completos (fullmove_number)
#   "duration":   int,      # segundos
#   "score":      int,      # galaxy only
#   "wave":       int,      # galaxy only
# }

func save_match(entry: Dictionary) -> void:
	var history := load_history()
	history.append(entry)
	if history.size() > MAX_HISTORY:
		history = history.slice(history.size() - MAX_HISTORY)
	var file = FileAccess.open(HISTORY_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(history))
	file.close()


func load_history() -> Array:
	if not FileAccess.file_exists(HISTORY_PATH):
		return []
	var file = FileAccess.open(HISTORY_PATH, FileAccess.READ)
	if file == null:
		return []
	var text := file.get_as_text()
	file.close()
	var result = JSON.parse_string(text)
	if result == null or not result is Array:
		return []
	return result
