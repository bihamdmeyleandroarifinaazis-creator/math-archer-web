extends Node

enum GameState {
	MENU,
	PLAYING,
	PAUSED,
	WON,
	GAME_OVER,
}

const LEVELS_DATA_PATH: String = "res://data/levels.json"

var current_state: GameState = GameState.MENU
var current_level: int = 1
var max_unlocked_level: int = 1
var total_levels: int = 3
var levels_data: Array = []


func _ready() -> void:
	max_unlocked_level = SaveSystem.get_max_unlocked_level()
	_load_levels_metadata()

	EventBus.level_won.connect(_on_level_won)
	EventBus.game_over_triggered.connect(_on_game_over_triggered)
	EventBus.retry_level_requested.connect(retry_current_level)
	EventBus.next_level_requested.connect(load_next_level)


func _load_levels_metadata() -> void:
	if FileAccess.file_exists(LEVELS_DATA_PATH):
		var file := FileAccess.open(LEVELS_DATA_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Array and not parsed.is_empty():
				levels_data = parsed
				total_levels = levels_data.size()
				return

	# Data cadangan awal sebelum file data/levels.json selesai disusun
	levels_data = [
		{
			"level": 1,
			"title": "Soal 1",
			"question": "Tembak target dengan persamaan garis horizontal yang tepat!",
			"scene_path": "res://scenes/levels/level_01.tscn",
		},
		{
			"level": 2,
			"title": "Soal 2",
			"question": "Bidik target dari bawah dengan persamaan garis miring!",
			"scene_path": "res://scenes/levels/level_02.tscn",
		},
		{
			"level": 3,
			"title": "Soal 3",
			"question": "Naiki platform untuk melewati rintangan lalu tembak target!",
			"scene_path": "res://scenes/levels/level_03.tscn",
		},
	]
	total_levels = levels_data.size()


func set_state(new_state: GameState) -> void:
	current_state = new_state
	EventBus.game_state_changed.emit(int(current_state))


func get_level_data(level_number: int) -> Dictionary:
	for item in levels_data:
		if item is Dictionary and int(item.get("level", -1)) == level_number:
			return item
	return {
		"level": level_number,
		"title": "Soal %d" % level_number,
		"question": "Selesaikan persamaan untuk mengenai target!",
		"scene_path": "res://scenes/levels/level_%02d.tscn" % level_number,
	}


func start_level(level_number: int, change_scene: bool = true) -> void:
	current_level = clampi(level_number, 1, total_levels)
	get_tree().paused = false
	set_state(GameState.PLAYING)

	var data: Dictionary = get_level_data(current_level)
	EventBus.level_loaded.emit(data)

	if change_scene:
		var path: String = str(data.get("scene_path", ""))
		if not path.is_empty() and ResourceLoader.exists(path):
			get_tree().change_scene_to_file(path)


func retry_current_level() -> void:
	start_level(current_level, true)


func load_next_level() -> void:
	if current_level < total_levels:
		start_level(current_level + 1, true)
	else:
		go_to_main_menu()


func set_paused(paused: bool) -> void:
	if current_state != GameState.PLAYING and current_state != GameState.PAUSED:
		return
	get_tree().paused = paused
	set_state(GameState.PAUSED if paused else GameState.PLAYING)


func go_to_main_menu() -> void:
	get_tree().paused = false
	set_state(GameState.MENU)
	var menu_path: String = "res://scenes/screens/main_menu.tscn"
	if ResourceLoader.exists(menu_path):
		get_tree().change_scene_to_file(menu_path)


func _on_level_won() -> void:
	if current_state != GameState.PLAYING:
		return
	set_state(GameState.WON)
	var next_unlock: int = mini(current_level + 1, total_levels)
	max_unlocked_level = SaveSystem.unlock_level(next_unlock)


func _on_game_over_triggered(_reason: String) -> void:
	if current_state != GameState.PLAYING:
		return
	set_state(GameState.GAME_OVER)
