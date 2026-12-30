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
var total_levels: int = 10
var levels_data: Array = []

var _web_audio_unlocked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	max_unlocked_level = SaveSystem.get_max_unlocked_level()
	_load_levels_metadata()

	EventBus.level_won.connect(_on_level_won)
	EventBus.game_over_triggered.connect(_on_game_over_triggered)
	EventBus.retry_level_requested.connect(retry_current_level)
	EventBus.next_level_requested.connect(load_next_level)


func _input(event: InputEvent) -> void:
	if _web_audio_unlocked or not OS.has_feature("web"):
		return

	var ada_sentuhan: bool = (
		(event is InputEventScreenTouch and event.pressed)
		or (event is InputEventMouseButton and event.pressed)
		or (event is InputEventKey and event.pressed)
	)
	if not ada_sentuhan:
		return

	_web_audio_unlocked = true
	_bangunkan_audio_web()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		toggle_fullscreen()


func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _bangunkan_audio_web() -> void:
	# Tunggu sebentar agar browser selesai membuka izin AudioContext dari sentuhan pertama
	await get_tree().create_timer(0.12).timeout
	if not is_inside_tree():
		return

	AudioServer.set_bus_mute(0, false)
	var players: Array[AudioStreamPlayer] = []
	_cari_audio_player(get_tree().root, players)

	for p in players:
		if p.stream == null:
			continue
		var nama: String = p.name.to_lower()
		var durasi: float = p.stream.get_length()
		var adalah_bgm: bool = (
			p.autoplay
			or durasi > 5.0
			or "bgm" in nama
			or "music" in nama
			or "musik" in nama
			or "lagu" in nama
		)
		if not adalah_bgm:
			continue

		if p.playing:
			var pos: float = p.get_playback_position()
			p.stop()
			p.play(pos if pos > 0.1 else 0.0)
		else:
			p.play()


func _cari_audio_player(node: Node, hasil: Array[AudioStreamPlayer]) -> void:
	if node is AudioStreamPlayer:
		hasil.append(node)
	for child in node.get_children():
		_cari_audio_player(child, hasil)


func _load_levels_metadata() -> void:
	if FileAccess.file_exists(LEVELS_DATA_PATH):
		var file := FileAccess.open(LEVELS_DATA_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary and parsed.has("levels") and parsed["levels"] is Array:
				levels_data = parsed["levels"]
				total_levels = levels_data.size()
				return
			elif parsed is Array and not parsed.is_empty():
				levels_data = parsed
				total_levels = levels_data.size()
				return

	# Data cadangan jika data/levels.json gagal dibaca
	levels_data = [
		{
			"id": 1,
			"title": "Soal 1",
			"question": "Tembak target dengan persamaan garis horizontal yang tepat!",
			"scene_path": "res://scenes/levels/level_01.tscn",
		},
		{
			"id": 2,
			"title": "Soal 2",
			"question": "Bidik target dari bawah dengan persamaan garis miring!",
			"scene_path": "res://scenes/levels/level_02.tscn",
		},
		{
			"id": 3,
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
		if item is Dictionary:
			var item_id: int = int(item.get("id", item.get("level", -1)))
			if item_id == level_number:
				return item
	return {
		"id": level_number,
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
