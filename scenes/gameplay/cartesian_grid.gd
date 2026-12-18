extends Node2D

const DEFAULT_ARROW_SCENE_PATH: String = "res://scenes/gameplay/arrow.tscn"
const FALLBACK_ARROW_SCENE_PATH: String = "res://scenes/gameplay/Arrow.tscn"

@export var origin: Vector2 = Vector2(440, 360)
@export var grid_size: float = 40.0
@export var x_min: int = -9
@export var x_max: int = 9
@export var y_min: int = -7
@export var y_max: int = 7

@export var arrow_scene: PackedScene
@export var auto_listen_event_bus: bool = false

## Jarak maksimal (dalam satuan grid) antara kurva persamaan dan ujung busur pemanah
@export_range(0.2, 2.0, 0.05) var toleransi_busur: float = 0.75

@export_group("Visual Lintasan")
@export var preview_line_color: Color = Color(0.12, 0.45, 0.85, 0.85)
@export var preview_line_width: float = 2.5
@export var dash_length: float = 10.0
@export var gap_length: float = 7.0

var _preview_branches_screen: Array[PackedVector2Array] = []
var _active_arrow: Area2D = null


func _ready() -> void:
	if auto_listen_event_bus:
		EventBus.equation_submitted.connect(_on_equation_submitted)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var grid_color := Color(0.84, 0.84, 0.84, 0.65)
	var axis_color := Color(0.12, 0.12, 0.12, 1.0)
	var label_color := Color(0.2, 0.2, 0.2, 1.0)

	# Latar putih area bidang Kartesius (880x720 sisi kiri)
	draw_rect(Rect2(0, 0, 880, 720), Color.WHITE, true)

	for x in range(x_min, x_max + 1):
		draw_line(math_to_screen(Vector2(x, y_max)), math_to_screen(Vector2(x, y_min)), grid_color, 1.0)
		if x != 0:
			var pos := math_to_screen(Vector2(x, 0))
			draw_string(font, pos + Vector2(-7, 18), str(x), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, label_color)

	for y in range(y_min, y_max + 1):
		draw_line(math_to_screen(Vector2(x_min, y)), math_to_screen(Vector2(x_max, y)), grid_color, 1.0)
		if y != 0:
			var pos := math_to_screen(Vector2(0, y))
			draw_string(font, pos + Vector2(-24, 5), str(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, label_color)

	var x_left := math_to_screen(Vector2(x_min, 0)) - Vector2(18, 0)
	var x_right := math_to_screen(Vector2(x_max, 0)) + Vector2(18, 0)
	var y_bot := math_to_screen(Vector2(0, y_min)) + Vector2(0, 18)
	var y_top := math_to_screen(Vector2(0, y_max)) - Vector2(0, 18)

	draw_line(x_left, x_right, axis_color, 2.5)
	draw_line(y_bot, y_top, axis_color, 2.5)
	_draw_axis_arrow(x_left, Vector2.LEFT, axis_color)
	_draw_axis_arrow(x_right, Vector2.RIGHT, axis_color)
	_draw_axis_arrow(y_top, Vector2.UP, axis_color)
	_draw_axis_arrow(y_bot, Vector2.DOWN, axis_color)

	draw_string(font, x_right + Vector2(6, 5), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, axis_color)
	draw_string(font, y_top + Vector2(10, 4), "Y", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, axis_color)

	for branch in _preview_branches_screen:
		_draw_dashed_polyline(branch, preview_line_color, preview_line_width, dash_length, gap_length)


func _draw_axis_arrow(tip: Vector2, dir: Vector2, color: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([
		tip,
		tip - dir * 10.0 + perp * 5.0,
		tip - dir * 10.0 - perp * 5.0,
	])
	draw_colored_polygon(pts, color)


func _draw_dashed_polyline(pts: PackedVector2Array, color: Color, width: float, dash: float, gap: float) -> void:
	if pts.size() < 2:
		return

	var drawing_dash: bool = true
	var remaining: float = dash

	for i in range(pts.size() - 1):
		var seg_start: Vector2 = pts[i]
		var seg_end: Vector2 = pts[i + 1]
		var seg_vec: Vector2 = seg_end - seg_start
		var seg_len: float = seg_vec.length()
		if seg_len < 0.0001:
			continue

		var seg_dir: Vector2 = seg_vec / seg_len
		var pos: float = 0.0

		while pos < seg_len:
			var step: float = minf(remaining, seg_len - pos)
			if drawing_dash:
				draw_line(seg_start + seg_dir * pos, seg_start + seg_dir * (pos + step), color, width, true)
			pos += step
			remaining -= step

			if remaining <= 0.0001:
				drawing_dash = not drawing_dash
				remaining = dash if drawing_dash else gap


func math_to_screen(math_pos: Vector2) -> Vector2:
	return origin + Vector2(math_pos.x * grid_size, -math_pos.y * grid_size)


func screen_to_math(screen_pos: Vector2) -> Vector2:
	var diff: Vector2 = screen_pos - origin
	return Vector2(diff.x / grid_size, -diff.y / grid_size)


func clear_preview() -> void:
	_preview_branches_screen.clear()
	queue_redraw()


# Cek apakah persamaan valid DAN melewati ujung busur pemanah.
# Jika valid, langsung potong jalur mulai dari ujung busur ke arah hadap pemanah (facing_dir: 1 kanan, -1 kiri).
func prepare_shot(equation_text: String, start_math_pos: Vector2, facing_dir: float = 1.0) -> Dictionary:
	var result: Dictionary = MathParser.parse_equation(
		equation_text,
		float(x_min),
		float(x_max),
		float(y_min),
		float(y_max),
		0.1
	)

	if not result["valid"]:
		clear_preview()
		EventBus.equation_error.emit(result["error"])
		return {"valid": false, "error": result["error"], "screen_path": PackedVector2Array()}

	# Cari titik terdekat di seluruh kurva terhadap posisi busur pemanah
	var best_branch: PackedVector2Array = PackedVector2Array()
	var best_idx: int = -1
	var best_dist: float = INF

	for branch in result["branches"]:
		for i in range(branch.size()):
			var d: float = branch[i].distance_to(start_math_pos)
			if d < best_dist:
				best_dist = d
				best_branch = branch
				best_idx = i

	# Tolak jika kurva tidak melewati posisi busur pemanah
	if best_idx == -1 or best_dist > toleransi_busur:
		clear_preview()
		var msg := "Lintasan tidak melewati posisi busur (%.1f, %.1f)! Sesuaikan rumus atau geser pemanah." % [
			start_math_pos.x,
			start_math_pos.y
		]
		EventBus.equation_error.emit(msg)
		return {"valid": false, "error": msg, "screen_path": PackedVector2Array()}

	# Potong kurva mulai dari posisi busur sesuai arah hadap pemanah
	var trimmed_math := _trim_branch_from_bow(best_branch, best_idx, start_math_pos, facing_dir)
	if trimmed_math.size() < 2:
		clear_preview()
		var msg := "Lintasan langsung keluar batas bidang dari arah hadap pemanah."
		EventBus.equation_error.emit(msg)
		return {"valid": false, "error": msg, "screen_path": PackedVector2Array()}

	var screen_path := PackedVector2Array()
	for pt in trimmed_math:
		screen_path.append(math_to_screen(pt))

	# Gambar HANYA jejak yang keluar dari busur
	_preview_branches_screen = [screen_path]
	queue_redraw()

	return {"valid": true, "error": "", "screen_path": screen_path}


func launch_prepared_arrow(screen_path: PackedVector2Array) -> void:
	if screen_path.size() < 2:
		return
	_spawn_arrow(screen_path)


func _trim_branch_from_bow(
	branch: PackedVector2Array,
	idx: int,
	start_math_pos: Vector2,
	facing_dir: float
) -> PackedVector2Array:
	var forward := branch.slice(idx)
	var backward := PackedVector2Array()
	for i in range(idx, -1, -1):
		backward.append(branch[i])

	var chosen := PackedVector2Array()
	var fwd_ok: bool = forward.size() >= 2 and (forward[1].x - forward[0].x) * facing_dir >= -0.001
	var bwd_ok: bool = backward.size() >= 2 and (backward[1].x - backward[0].x) * facing_dir >= -0.001

	if fwd_ok:
		chosen = forward
	elif bwd_ok:
		chosen = backward
	else:
		chosen = forward if forward.size() >= backward.size() else backward

	if chosen.size() >= 1:
		chosen[0] = start_math_pos
	return chosen


func _spawn_arrow(screen_path: PackedVector2Array) -> void:
	if is_instance_valid(_active_arrow):
		_active_arrow.queue_free()

	var scene_to_use: PackedScene = arrow_scene
	if scene_to_use == null:
		if ResourceLoader.exists(DEFAULT_ARROW_SCENE_PATH):
			scene_to_use = load(DEFAULT_ARROW_SCENE_PATH) as PackedScene
		elif ResourceLoader.exists(FALLBACK_ARROW_SCENE_PATH):
			scene_to_use = load(FALLBACK_ARROW_SCENE_PATH) as PackedScene

	if scene_to_use == null:
		push_error("CartesianGrid: Scene arrow.tscn tidak ditemukan di scenes/gameplay/.")
		return

	_active_arrow = scene_to_use.instantiate() as Area2D
	_active_arrow.z_index = 10
	add_child(_active_arrow)
	_active_arrow.launch(screen_path)


func _on_equation_submitted(equation_text: String) -> void:
	var res := prepare_shot(equation_text, Vector2(-5.0, 2.0), 1.0)
	if res["valid"]:
		launch_prepared_arrow(res["screen_path"])
