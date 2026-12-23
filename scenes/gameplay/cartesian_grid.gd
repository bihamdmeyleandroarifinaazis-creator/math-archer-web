@tool
extends Node2D

const DEFAULT_ARROW_SCENE_PATH: String = "res://scenes/gameplay/arrow.tscn"
const FALLBACK_ARROW_SCENE_PATH: String = "res://scenes/gameplay/Arrow.tscn"

@export_group("Ukuran & Skala Grid")
@export var area_size: Vector2 = Vector2(880, 720):
	set(v): area_size = v; queue_redraw()
@export var origin: Vector2 = Vector2(440, 360):
	set(v): origin = v; queue_redraw()
@export var grid_size: float = 40.0:
	set(v): grid_size = v; queue_redraw()
@export var x_min: int = -9:
	set(v): x_min = v; queue_redraw()
@export var x_max: int = 9:
	set(v): x_max = v; queue_redraw()
@export var y_min: int = -7:
	set(v): y_min = v; queue_redraw()
@export var y_max: int = 7:
	set(v): y_max = v; queue_redraw()

@export_group("Background Area Bermain")
## Matikan jika ingin menaruh Node background/animasi sendiri di belakang CartesianGrid
@export var tampilkan_background: bool = true:
	set(v): tampilkan_background = v; queue_redraw()
## Masukkan gambar latar (misal bg_jungle.jpg), otomatis dipotong proporsional tanpa gepeng
@export var background_texture: Texture2D:
	set(v): background_texture = v; queue_redraw()
## Warna latar jika background_texture kosong (default krem lembut agar nyatu dengan kayu)
@export var background_color: Color = Color("#F5F0E1"):
	set(v): background_color = v; queue_redraw()
## Lapisan kabut/peredup di atas gambar latar agar garis dan angka koordinat tetap jelas dibaca
@export var overlay_kabut_color: Color = Color(1.0, 0.98, 0.92, 0.45):
	set(v): overlay_kabut_color = v; queue_redraw()

@export_group("Desain Garis & Sumbu")
@export var grid_color: Color = Color(0.25, 0.20, 0.12, 0.25):
	set(v): grid_color = v; queue_redraw()
@export_range(0.5, 4.0, 0.5) var grid_width: float = 1.0:
	set(v): grid_width = v; queue_redraw()
## Garis bantu agak tebal tiap kelipatan tertentu (isi 0 untuk mematikan)
@export_range(0, 5, 1) var garis_utama_tiap: int = 0:
	set(v): garis_utama_tiap = v; queue_redraw()
@export var garis_utama_color: Color = Color(0.25, 0.20, 0.12, 0.45):
	set(v): garis_utama_color = v; queue_redraw()
@export var axis_color: Color = Color("#2B1D0E"):
	set(v): axis_color = v; queue_redraw()
@export_range(1.0, 6.0, 0.5) var axis_width: float = 2.5:
	set(v): axis_width = v; queue_redraw()
@export var tampilkan_strip_sumbu: bool = true:
	set(v): tampilkan_strip_sumbu = v; queue_redraw()

@export_group("Desain Angka & Font")
@export var custom_font: Font:
	set(v): custom_font = v; queue_redraw()
@export_range(10, 24, 1) var label_font_size: int = 13:
	set(v): label_font_size = v; queue_redraw()
@export var label_color: Color = Color("#2B1D0E"):
	set(v): label_color = v; queue_redraw()
@export var label_outline_color: Color = Color(1.0, 0.98, 0.92, 0.9):
	set(v): label_outline_color = v; queue_redraw()
@export_range(0, 8, 1) var label_outline_size: int = 3:
	set(v): label_outline_size = v; queue_redraw()

@export_group("Sistem Panah & Lintasan")
@export var arrow_scene: PackedScene
@export var auto_listen_event_bus: bool = false
@export_range(0.2, 2.0, 0.05) var toleransi_busur: float = 0.75
@export var preview_line_color: Color = Color(0.12, 0.45, 0.85, 0.9):
	set(v): preview_line_color = v; queue_redraw()
@export var preview_line_width: float = 2.5:
	set(v): preview_line_width = v; queue_redraw()
@export var dash_length: float = 10.0:
	set(v): dash_length = v; queue_redraw()
@export var gap_length: float = 7.0:
	set(v): gap_length = v; queue_redraw()
## Tampilkan grafik persamaan penuh (garis/parabola utuh) tipis di lapisan belakang
@export var tampilkan_grafik_utuh: bool = true:
	set(v): tampilkan_grafik_utuh = v; queue_redraw()
## Tetap tampilkan bayangan grafik utuh saat persamaan valid tapi tidak melewati busur
@export var tampilkan_grafik_saat_meleset: bool = true
@export var full_graph_color: Color = Color(1.0, 0.95, 0.82, 0.35):
	set(v): full_graph_color = v; queue_redraw()
@export_range(1.0, 5.0, 0.5) var full_graph_width: float = 1.8:
	set(v): full_graph_width = v; queue_redraw()
@export var tampilkan_titik_benturan: bool = true:
	set(v): tampilkan_titik_benturan = v; queue_redraw()
@export var impact_dot_color: Color = Color(1.0, 0.35, 0.25, 0.95):
	set(v): impact_dot_color = v; queue_redraw()

var _full_graph_branches_screen: Array[PackedVector2Array] = []
var _preview_branches_screen: Array[PackedVector2Array] = []
var _has_impact_point: bool = false
var _impact_point_screen: Vector2 = Vector2.ZERO
var _active_arrow: Area2D = null


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if auto_listen_event_bus:
		EventBus.equation_submitted.connect(_on_equation_submitted)


func _draw() -> void:
	var font: Font = custom_font if custom_font != null else ThemeDB.fallback_font
	var rect_area := Rect2(Vector2.ZERO, area_size)

	# 1. Gambar Background
	if tampilkan_background:
		if background_texture != null:
			_draw_texture_cover(background_texture, rect_area, Color.WHITE)
			if overlay_kabut_color.a > 0.001:
				draw_rect(rect_area, overlay_kabut_color, true)
		else:
			draw_rect(rect_area, background_color, true)

	# 2. Gambar Garis Grid Vertikal & Horizontal
	for x in range(x_min, x_max + 1):
		var is_major: bool = garis_utama_tiap > 0 and x != 0 and (absi(x) % garis_utama_tiap == 0)
		var col: Color = garis_utama_color if is_major else grid_color
		var w: float = grid_width + 0.6 if is_major else grid_width
		draw_line(math_to_screen(Vector2(x, y_max)), math_to_screen(Vector2(x, y_min)), col, w)

	for y in range(y_min, y_max + 1):
		var is_major: bool = garis_utama_tiap > 0 and y != 0 and (absi(y) % garis_utama_tiap == 0)
		var col: Color = garis_utama_color if is_major else grid_color
		var w: float = grid_width + 0.6 if is_major else grid_width
		draw_line(math_to_screen(Vector2(x_min, y)), math_to_screen(Vector2(x_max, y)), col, w)

	# 3. Gambar Sumbu X dan Y + Panah Ujung
	var x_left := math_to_screen(Vector2(x_min, 0)) - Vector2(18, 0)
	var x_right := math_to_screen(Vector2(x_max, 0)) + Vector2(18, 0)
	var y_bot := math_to_screen(Vector2(0, y_min)) + Vector2(0, 18)
	var y_top := math_to_screen(Vector2(0, y_max)) - Vector2(0, 18)

	draw_line(x_left, x_right, axis_color, axis_width)
	draw_line(y_bot, y_top, axis_color, axis_width)
	_draw_axis_arrow(x_left, Vector2.LEFT, axis_color)
	_draw_axis_arrow(x_right, Vector2.RIGHT, axis_color)
	_draw_axis_arrow(y_top, Vector2.UP, axis_color)
	_draw_axis_arrow(y_bot, Vector2.DOWN, axis_color)

	# 4. Gambar Strip Kecil (Tick) & Angka Koordinat (dengan Outline agar tetap tajam)
	for x in range(x_min, x_max + 1):
		if x == 0:
			continue
		var pos := math_to_screen(Vector2(x, 0))
		if tampilkan_strip_sumbu:
			draw_line(pos + Vector2(0, -4), pos + Vector2(0, 4), axis_color, 1.5)
		var txt := str(x)
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size)
		_draw_label_text(font, Vector2(pos.x - sz.x * 0.5, pos.y + label_font_size + 5.0), txt)

	for y in range(y_min, y_max + 1):
		if y == 0:
			continue
		var pos := math_to_screen(Vector2(0, y))
		if tampilkan_strip_sumbu:
			draw_line(pos + Vector2(-4, 0), pos + Vector2(4, 0), axis_color, 1.5)
		var txt := str(y)
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size)
		_draw_label_text(font, Vector2(pos.x - sz.x - 8.0, pos.y + label_font_size * 0.35), txt)

	_draw_label_text(font, x_right + Vector2(6, 5), "X", label_font_size + 1)
	_draw_label_text(font, y_top + Vector2(10, 4), "Y", label_font_size + 1)

	# 5a. Lapisan Belakang: Grafik Persamaan Utuh (dari ujung ke ujung bidang)
	if tampilkan_grafik_utuh:
		for full_branch in _full_graph_branches_screen:
			if full_branch.size() >= 2:
				draw_polyline(full_branch, full_graph_color, full_graph_width, true)

	# 5b. Lapisan Depan: Lintasan Fisik Panah (putus-putus, berhenti di penghalang)
	for branch in _preview_branches_screen:
		_draw_dashed_polyline(branch, preview_line_color, preview_line_width, dash_length, gap_length)

	# 5c. Penanda Titik Benturan pada Platform / Dinding
	if tampilkan_titik_benturan and _has_impact_point:
		draw_circle(_impact_point_screen, 4.5, impact_dot_color)
		draw_arc(_impact_point_screen, 5.0, 0.0, TAU, 16, Color(1.0, 0.98, 0.92, 0.9), 1.5, true)


func _draw_texture_cover(tex: Texture2D, dest_rect: Rect2, tint: Color) -> void:
	var tex_size: Vector2 = tex.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var scale_factor: float = maxf(dest_rect.size.x / tex_size.x, dest_rect.size.y / tex_size.y)
	var src_size: Vector2 = dest_rect.size / scale_factor
	var src_pos: Vector2 = (tex_size - src_size) * 0.5
	draw_texture_rect_region(tex, dest_rect, Rect2(src_pos, src_size), tint)


func _draw_label_text(font: Font, pos: Vector2, text: String, fsize: int = -1) -> void:
	var use_size: int = fsize if fsize > 0 else label_font_size
	if label_outline_size > 0:
		draw_string_outline(
			font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			use_size, label_outline_size, label_outline_color
		)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, use_size, label_color)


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
	_full_graph_branches_screen.clear()
	_preview_branches_screen.clear()
	_has_impact_point = false
	queue_redraw()


func _convert_branches_to_screen(branches: Array) -> Array[PackedVector2Array]:
	var result_screen: Array[PackedVector2Array] = []
	for branch in branches:
		if branch.size() < 2:
			continue
		var pts := PackedVector2Array()
		for pt in branch:
			pts.append(math_to_screen(pt))
		result_screen.append(pts)
	return result_screen


func prepare_shot(equation_text: String, start_math_pos: Vector2, facing_dir: float = 1.0) -> Dictionary:
	var clean_eq: String = equation_text.strip_edges().to_lower()
	var result: Dictionary = MathParser.parse_equation(
		clean_eq,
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

	var full_branches_screen: Array[PackedVector2Array] = _convert_branches_to_screen(result["branches"])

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

	if best_idx == -1 or best_dist > toleransi_busur:
		clear_preview()
		if tampilkan_grafik_saat_meleset:
			_full_graph_branches_screen = full_branches_screen
			queue_redraw()
		var msg := "Lintasan tidak melewati posisi busur (%.1f, %.1f)! Sesuaikan rumus atau geser pemanah." % [
			start_math_pos.x,
			start_math_pos.y
		]
		EventBus.equation_error.emit(msg)
		return {"valid": false, "error": msg, "screen_path": PackedVector2Array()}

	var trimmed_math := _trim_branch_from_bow(best_branch, best_idx, start_math_pos, facing_dir)
	if trimmed_math.size() < 2:
		clear_preview()
		if tampilkan_grafik_saat_meleset:
			_full_graph_branches_screen = full_branches_screen
			queue_redraw()
		var msg := "Lintasan langsung keluar batas bidang dari arah hadap pemanah."
		EventBus.equation_error.emit(msg)
		return {"valid": false, "error": msg, "screen_path": PackedVector2Array()}

	var screen_path := PackedVector2Array()
	for pt in trimmed_math:
		screen_path.append(math_to_screen(pt))

	var clip_result: Dictionary = _clip_screen_path_at_blocker(screen_path)
	_full_graph_branches_screen = full_branches_screen
	_preview_branches_screen = [clip_result["path"]]
	_has_impact_point = clip_result["hit"]
	_impact_point_screen = clip_result["hit_pos"]
	queue_redraw()

	return {"valid": true, "error": "", "screen_path": screen_path}


func _clip_screen_path_at_blocker(screen_path: PackedVector2Array) -> Dictionary:
	if screen_path.size() < 2 or not is_inside_tree():
		return {"path": screen_path, "hit": false, "hit_pos": Vector2.ZERO}

	var space_state := get_world_2d().direct_space_state
	var exclude_rids: Array[RID] = []
	var root := get_tree().current_scene
	if root != null:
		for node in root.find_children("*", "CharacterBody2D", true, false):
			if node is CollisionObject2D:
				exclude_rids.append(node.get_rid())

	var clipped := PackedVector2Array([screen_path[0]])

	for i in range(screen_path.size() - 1):
		var p1_local: Vector2 = screen_path[i]
		var p2_local: Vector2 = screen_path[i + 1]
		var p1_global: Vector2 = to_global(p1_local)
		var p2_global: Vector2 = to_global(p2_local)

		if p1_global.distance_squared_to(p2_global) > 0.01:
			var query := PhysicsRayQueryParameters2D.create(p1_global, p2_global)
			query.collide_with_bodies = true
			query.collide_with_areas = false
			query.exclude = exclude_rids

			var hit := space_state.intersect_ray(query)
			if not hit.is_empty():
				var collider = hit["collider"]
				if collider is Node and _is_path_blocker(collider):
					var hit_local: Vector2 = to_local(hit["position"])
					clipped.append(hit_local)
					return {"path": clipped, "hit": true, "hit_pos": hit_local}

		clipped.append(p2_local)

	return {"path": clipped, "hit": false, "hit_pos": Vector2.ZERO}


func _is_path_blocker(body: Node) -> bool:
	if body.is_in_group("player") or body is CharacterBody2D:
		return false
	return (
		body.is_in_group("obstacle")
		or body.is_in_group("platform")
		or body is StaticBody2D
		or body is TileMapLayer
	)


func launch_prepared_arrow(screen_path: PackedVector2Array) -> Area2D:
	if screen_path.size() < 2:
		return null
	_spawn_arrow(screen_path)
	return _active_arrow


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
