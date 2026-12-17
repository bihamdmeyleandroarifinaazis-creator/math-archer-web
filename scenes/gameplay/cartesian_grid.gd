extends Node2D

const DEFAULT_ARROW_SCENE_PATH: String = "res://scenes/gameplay/arrow.tscn"

@export var origin: Vector2 = Vector2(440, 360)
@export var grid_size: float = 40.0
@export var x_min: int = -9
@export var x_max: int = 9
@export var y_min: int = -7
@export var y_max: int = 7

@export var arrow_scene: PackedScene
@export var auto_listen_event_bus: bool = true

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

	# Latar putih khusus area bidang Kartesius (880x720 di sisi kiri)
	draw_rect(Rect2(0, 0, 880, 720), Color.WHITE, true)

	# Garis grid vertikal & label angka sumbu X
	for x in range(x_min, x_max + 1):
		var top_pt := math_to_screen(Vector2(x, y_max))
		var bot_pt := math_to_screen(Vector2(x, y_min))
		draw_line(top_pt, bot_pt, grid_color, 1.0)
		if x != 0:
			var pos := math_to_screen(Vector2(x, 0))
			draw_string(font, pos + Vector2(-7, 18), str(x), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, label_color)

	# Garis grid horizontal & label angka sumbu Y
	for y in range(y_min, y_max + 1):
		var left_pt := math_to_screen(Vector2(x_min, y))
		var right_pt := math_to_screen(Vector2(x_max, y))
		draw_line(left_pt, right_pt, grid_color, 1.0)
		if y != 0:
			var pos := math_to_screen(Vector2(0, y))
			draw_string(font, pos + Vector2(-24, 5), str(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, label_color)

	# Sumbu utama X dan Y beserta panah ujungnya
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

	# Garis pratinjau / jejak lintasan panah (putus-putus)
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


func _draw_dashed_polyline(
	pts: PackedVector2Array,
	color: Color,
	width: float,
	dash: float,
	gap: float
) -> void:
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


# Konversi koordinat matematika (x, y) ke piksel lokal CartesianGrid
func math_to_screen(math_pos: Vector2) -> Vector2:
	return origin + Vector2(math_pos.x * grid_size, -math_pos.y * grid_size)


# Konversi piksel lokal CartesianGrid kembali ke koordinat matematika (x, y)
func screen_to_math(screen_pos: Vector2) -> Vector2:
	var diff: Vector2 = screen_pos - origin
	return Vector2(diff.x / grid_size, -diff.y / grid_size)


func clear_preview() -> void:
	_preview_branches_screen.clear()
	queue_redraw()


# Menggambar garis pratinjau putus-putus tanpa menembakkan panah
func show_equation_preview(equation_text: String) -> Dictionary:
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
		return result

	_preview_branches_screen.clear()
	for math_branch in result["branches"]:
		var screen_branch := PackedVector2Array()
		for pt in math_branch:
			screen_branch.append(math_to_screen(pt))
		if screen_branch.size() >= 2:
			_preview_branches_screen.append(screen_branch)

	queue_redraw()
	return result


# Menggambar garis pratinjau lalu meluncurkan panah mengikuti persamaan.
# start_math_pos opsional: isi dengan posisi pemanah agar panah mulai meluncur dari posisi pemanah.
func shoot_equation(equation_text: String, start_math_pos: Vector2 = Vector2.INF) -> bool:
	var result: Dictionary = show_equation_preview(equation_text)
	if not result["valid"] or _preview_branches_screen.is_empty():
		return false

	var chosen_path: PackedVector2Array = _select_arrow_path(start_math_pos)
	if chosen_path.size() < 2:
		return false

	_spawn_arrow(chosen_path)
	return true


func _select_arrow_path(start_math_pos: Vector2) -> PackedVector2Array:
	if not start_math_pos.is_finite():
		return _preview_branches_screen[0]

	var start_screen: Vector2 = math_to_screen(start_math_pos)
	var best_branch: PackedVector2Array = _preview_branches_screen[0]
	var best_idx: int = 0
	var best_dist_sq: float = INF

	for branch in _preview_branches_screen:
		for i in range(branch.size()):
			var d_sq: float = branch[i].distance_squared_to(start_screen)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_branch = branch
				best_idx = i

	# Potong jalur mulai dari titik terdekat pemanah sampai ujung lintasan
	if best_idx < best_branch.size() - 1:
		return best_branch.slice(best_idx)
	return best_branch


func _spawn_arrow(screen_path: PackedVector2Array) -> void:
	if is_instance_valid(_active_arrow):
		_active_arrow.queue_free()

	var scene_to_use: PackedScene = arrow_scene
	if scene_to_use == null and ResourceLoader.exists(DEFAULT_ARROW_SCENE_PATH):
		scene_to_use = load(DEFAULT_ARROW_SCENE_PATH) as PackedScene

	if scene_to_use == null:
		push_error("CartesianGrid: Scene arrow.tscn belum ditemukan.")
		return

	_active_arrow = scene_to_use.instantiate() as Area2D
	add_child(_active_arrow)
	_active_arrow.launch(screen_path)


func _on_equation_submitted(equation_text: String) -> void:
	shoot_equation(equation_text)
