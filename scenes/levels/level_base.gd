extends Node2D

const LEVELS_DATA_PATH: String = "res://data/levels.json"
const MAIN_MENU_CANDIDATES: Array[String] = [
	"res://scenes/main_menu.tscn",
	"res://scenes/screens/main_menu.tscn",
	"res://scenes/ui/main_menu.tscn"
]

@export_range(1, 5, 1) var level_number: int = 1
@export var next_level_path: String = ""

@export_group("Custom Pertanyaan (Kosongkan agar ambil dari levels.json)")
@export var custom_title: String = ""
@export_multiline var custom_question: String = ""
@export var custom_placeholder: String = ""

@onready var grid: Node2D = $CartesianGrid
@onready var player: CharacterBody2D = $Player
@onready var hud: CanvasLayer = $GameHUD

var _level_data: Dictionary = {}
var _is_changing_scene: bool = false


func _ready() -> void:
	grid.auto_listen_event_bus = false
	_level_data = _load_level_data(level_number)

	GameManager.start_level(level_number, false)
	call_deferred("_apply_question_from_json")

	if not EventBus.equation_submitted.is_connected(_on_equation_submitted):
		EventBus.equation_submitted.connect(_on_equation_submitted)

	_connect_hud_and_overlays()


func _exit_tree() -> void:
	if EventBus.equation_submitted.is_connected(_on_equation_submitted):
		EventBus.equation_submitted.disconnect(_on_equation_submitted)


func _connect_hud_and_overlays() -> void:
	if hud == null:
		return

	if hud.has_signal("home_requested") and not hud.home_requested.is_connected(_on_main_menu_requested):
		hud.home_requested.connect(_on_main_menu_requested)

	var pause_ov := hud.find_child("PauseOverlay", true, false)
	if pause_ov != null:
		if pause_ov.has_signal("restart_requested") and not pause_ov.restart_requested.is_connected(_on_retry_requested):
			pause_ov.restart_requested.connect(_on_retry_requested)
		if pause_ov.has_signal("main_menu_requested") and not pause_ov.main_menu_requested.is_connected(_on_main_menu_requested):
			pause_ov.main_menu_requested.connect(_on_main_menu_requested)

	var gameover_ov := hud.find_child("GameOverOverlay", true, false)
	if gameover_ov != null:
		if gameover_ov.has_signal("retry_clicked") and not gameover_ov.retry_clicked.is_connected(_on_retry_requested):
			gameover_ov.retry_clicked.connect(_on_retry_requested)
		if gameover_ov.has_signal("main_menu_clicked") and not gameover_ov.main_menu_clicked.is_connected(_on_main_menu_requested):
			gameover_ov.main_menu_clicked.connect(_on_main_menu_requested)

	var gamewin_ov := hud.find_child("GameWinOverlay", true, false)
	if gamewin_ov != null:
		if gamewin_ov.has_signal("next_level_clicked") and not gamewin_ov.next_level_clicked.is_connected(_on_next_level_requested):
			gamewin_ov.next_level_clicked.connect(_on_next_level_requested)
		if gamewin_ov.has_signal("replay_clicked") and not gamewin_ov.replay_clicked.is_connected(_on_retry_requested):
			gamewin_ov.replay_clicked.connect(_on_retry_requested)
		if gamewin_ov.has_signal("main_menu_clicked") and not gamewin_ov.main_menu_clicked.is_connected(_on_main_menu_requested):
			gamewin_ov.main_menu_clicked.connect(_on_main_menu_requested)


func _load_level_data(id: int) -> Dictionary:
	if not FileAccess.file_exists(LEVELS_DATA_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_DATA_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	for item in parsed.get("levels", []):
		if int(item.get("id", -1)) == id:
			return item
	return {}


func _apply_question_from_json() -> void:
	var final_title: String = custom_title.strip_edges()
	if final_title.is_empty():
		final_title = str(_level_data.get("title", "Soal %d" % level_number))

	var final_question: String = custom_question.strip_edges()
	if final_question.is_empty():
		final_question = str(_level_data.get("question", ""))

	var final_placeholder: String = custom_placeholder.strip_edges()
	if final_placeholder.is_empty():
		final_placeholder = str(_level_data.get("placeholder", "ax + by = c"))

	if hud != null and hud.has_method("set_level_question"):
		hud.set_level_question(final_title, final_question, final_placeholder)


func _on_equation_submitted(eq_text: String) -> void:
	if not is_inside_tree() or _is_changing_scene:
		return
	var bow_pos: Vector2 = player.get_arrow_spawn_math_pos(grid)
	var facing: float = player.get_facing_direction()

	var shot: Dictionary = grid.prepare_shot(eq_text, bow_pos, facing)
	if not shot["valid"]:
		return

	player.play_shoot_animation()
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.22).timeout
	if is_instance_valid(grid) and is_inside_tree():
		grid.launch_prepared_arrow(shot["screen_path"])


func _on_retry_requested() -> void:
	if _is_changing_scene or not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	_is_changing_scene = true
	tree.paused = false
	tree.call_deferred("reload_current_scene")


func _on_next_level_requested() -> void:
	if _is_changing_scene or not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	_is_changing_scene = true
	tree.paused = false

	var target_path: String = next_level_path.strip_edges()
	if target_path.is_empty():
		target_path = "res://scenes/levels/level_%02d.tscn" % (level_number + 1)

	if ResourceLoader.exists(target_path):
		tree.call_deferred("change_scene_to_file", target_path)
	else:
		print("[LEVEL] File level berikutnya belum ditemukan: ", target_path)
		_is_changing_scene = false
		_on_main_menu_requested()


func _on_main_menu_requested() -> void:
	if _is_changing_scene or not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	_is_changing_scene = true
	tree.paused = false

	if GameManager.has_method("go_to_main_menu"):
		GameManager.go_to_main_menu()
		return

	for path in MAIN_MENU_CANDIDATES:
		if ResourceLoader.exists(path):
			tree.call_deferred("change_scene_to_file", path)
			return

	print("[LEVEL] File main_menu.tscn tidak ditemukan di folder scenes/.")
	_is_changing_scene = false
