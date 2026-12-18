@tool
extends StaticBody2D

const GRID_SIZE: float = 40.0

@export_range(0.5, 6.0, 0.5) var lebar_grid: float = 1.0:
	set(value):
		lebar_grid = value
		if is_node_ready():
			_update_ukuran()

@export_range(1.0, 14.0, 0.5) var tinggi_grid: float = 6.0:
	set(value):
		tinggi_grid = value
		if is_node_ready():
			_update_ukuran()

@export_group("Rapatkan Collision ke Gambar")
@export_range(0.0, 30.0, 1.0) var padding_samping: float = 2.0:
	set(value):
		padding_samping = value
		if is_node_ready():
			_update_ukuran()

@export_range(0.0, 30.0, 1.0) var padding_atas_bawah: float = 2.0:
	set(value):
		padding_atas_bawah = value
		if is_node_ready():
			_update_ukuran()

@onready var visual: NinePatchRect = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _posisi_awal_visual: Vector2 = Vector2.ZERO
var _cached_tex: Texture2D = null
var _cached_rect: Rect2 = Rect2()


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("obstacle")
	_update_ukuran()


func _potong_margin_transparan() -> void:
	if visual.texture == null:
		return
	if visual.texture != _cached_tex:
		_cached_tex = visual.texture
		_cached_rect = _hitung_area_isi(visual.texture)
	if _cached_rect.has_area():
		visual.region_rect = _cached_rect
		var max_my: int = int(_cached_rect.size.y * 0.35)
		visual.patch_margin_top = mini(visual.patch_margin_top, max_my)
		visual.patch_margin_bottom = mini(visual.patch_margin_bottom, max_my)
		visual.patch_margin_left = 0
		visual.patch_margin_right = 0


func _hitung_area_isi(tex: Texture2D) -> Rect2:
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return Rect2()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var step: int = maxi(1, int(maxi(w, h) / 256.0))
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1

	for y in range(0, h, step):
		for x in range(0, w, step):
			if img.get_pixel(x, y).a > 0.15:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y

	if max_x < min_x or max_y < min_y:
		return Rect2()

	min_x = maxi(0, min_x - step)
	min_y = maxi(0, min_y - step)
	max_x = mini(w - 1, max_x + step)
	max_y = mini(h - 1, max_y + step)
	return Rect2(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _update_ukuran() -> void:
	if visual == null or collision_shape == null:
		return

	_potong_margin_transparan()

	var lebar_px: float = lebar_grid * GRID_SIZE
	var tinggi_px: float = tinggi_grid * GRID_SIZE

	var rect_shape: RectangleShape2D
	if collision_shape.shape is RectangleShape2D and collision_shape.shape.resource_local_to_scene:
		rect_shape = collision_shape.shape as RectangleShape2D
	else:
		rect_shape = RectangleShape2D.new()
		rect_shape.resource_local_to_scene = true
		collision_shape.shape = rect_shape

	rect_shape.size = Vector2(
		maxf(8.0, lebar_px - padding_samping * 2.0),
		maxf(8.0, tinggi_px - padding_atas_bawah * 2.0)
	)
	collision_shape.position = Vector2.ZERO

	visual.size = Vector2(lebar_px, tinggi_px)
	_posisi_awal_visual = Vector2(-lebar_px * 0.5, -tinggi_px * 0.5)
	visual.position = _posisi_awal_visual


func on_arrow_blocked(_arrow: Node) -> void:
	var tween := create_tween()
	tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(5, 0), 0.04)
	tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(-5, 0), 0.04)
	tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(3, 0), 0.04)
	tween.tween_property(visual, "position", _posisi_awal_visual, 0.04)
