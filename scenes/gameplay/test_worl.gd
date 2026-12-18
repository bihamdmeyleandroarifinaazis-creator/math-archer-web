extends Node2D

@onready var grid: Node2D = $CartesianGrid
@onready var player: CharacterBody2D = $Player


func _ready() -> void:
	grid.auto_listen_event_bus = false
	GameManager.start_level(1, false)

	EventBus.equation_submitted.connect(_on_equation_submitted)
	EventBus.equation_error.connect(_on_equation_error)
	EventBus.level_won.connect(_on_level_won)
	EventBus.game_over_triggered.connect(_on_game_over)

	print("TES TERPADU SIAP! Tekan [R] untuk reset.")
	print("Posisi awal busur: ", player.get_arrow_spawn_math_pos(grid))


func _on_equation_submitted(eq_text: String) -> void:
	var bow_pos: Vector2 = player.get_arrow_spawn_math_pos(grid)
	var facing: float = player.get_facing_direction()

	# Validasi dulu: harus sah DAN melewati ujung busur
	var shot: Dictionary = grid.prepare_shot(eq_text, bow_pos, facing)
	if not shot["valid"]:
		return

	# Baru putar animasi memanah lalu luncurkan panah
	player.play_shoot_animation()
	await get_tree().create_timer(0.22).timeout
	if is_instance_valid(grid):
		grid.launch_prepared_arrow(shot["screen_path"])


func _on_equation_error(msg: String) -> void:
	print("[DITOLAK] ", msg)


func _on_level_won() -> void:
	print("[MENANG] Target kena!")


func _on_game_over(reason: String) -> void:
	print("[GAME OVER] Alasan: ", reason)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_R:
		get_tree().reload_current_scene()
