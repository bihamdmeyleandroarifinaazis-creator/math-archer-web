@tool
extends StaticBody2D

const GRID_SIZE: float = 40.0

@export_range(1.0, 22.0, 0.5) var lebar_grid: float = 4.0:
	set(value):
		lebar_grid = value
		if is_node_ready():
			_update_ukuran()

@export_range(16.0, 100.0, 2.0) var tebal_px: float = 36.0:
	set(value):
		tebal_px = value
		if is_node_ready():
			_update_ukuran()

@export var satu_arah: bool = true:
	set(value):
		satu_arah = value
		if is_node_ready():
			_update_ukuran()

@export_group("Rapatkan Collision ke Gambar")
@export_range(0.0, 30.0, 1.0) var padding_samping: float = 2.0:
	set(value):
		padding_samping = value
		if is_node_ready():
			_update_ukuran()

@export_range(0.0, 30.0, 1.0) var padding_atas: float = 4.0:
	set(value):
		padding_atas = value
		if is_node_ready():
			_update_ukuran()

@export_range(0.0, 30.0, 1.0) var padding_bawah: float = 2.0:
	set(value):
		padding_bawah = value
		if is_node_ready():
			_update_ukuran()

@onready var visual: NinePatchRect = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _cached_tex: Texture2D = null
var _cached_rect: Rect2 = Rect2()
var _shake_tween: Tween



func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("platform")
	_update_ukuran()


func _potong_margin_transparan() -> void:
	if visual.texture == null:
		return
	if visual.texture != _cached_tex:
		_cached_tex = visual.texture
		_cached_rect = _hitung_area_isi(visual.texture)
	if _cached_rect.has_area():
		visual.region_rect = _cached_rect
		var max_mx: int = int(_cached_rect.size.x * 0.35)
		visual.patch_margin_left = mini(visual.patch_margin_left, max_mx)
		visual.patch_margin_right = mini(visual.patch_margin_right, max_mx)
		visual.patch_margin_top = 0
		visual.patch_margin_bottom = 0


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

	var rect_shape: RectangleShape2D
	if collision_shape.shape is RectangleShape2D and collision_shape.shape.resource_local_to_scene:
		rect_shape = collision_shape.shape as RectangleShape2D
	else:
		rect_shape = RectangleShape2D.new()
		rect_shape.resource_local_to_scene = true
		collision_shape.shape = rect_shape

	var col_w: float = maxf(8.0, lebar_px - padding_samping * 2.0)
	var col_h: float = maxf(8.0, tebal_px - padding_atas - padding_bawah)
	rect_shape.size = Vector2(col_w, col_h)
	collision_shape.position = Vector2(0.0, (padding_atas - padding_bawah) * 0.5)
	collision_shape.one_way_collision = satu_arah

	visual.size = Vector2(lebar_px, tebal_px)
	visual.position = Vector2(-lebar_px * 0.5, -tebal_px * 0.5)


func on_arrow_blocked(_arrow: Node) -> void:
	if visual == null:
		return

	var base_pos := Vector2(-visual.size.x * 0.5, -visual.size.y * 0.5)
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	visual.position = base_pos

	_shake_tween = create_tween()
	_shake_tween.tween_property(visual, "position", base_pos + Vector2(-5.0, -2.0), 0.04)
	_shake_tween.tween_property(visual, "position", base_pos + Vector2(5.0, 2.0), 0.04)
	_shake_tween.tween_property(visual, "position", base_pos + Vector2(-3.0, 1.0), 0.04)
	_shake_tween.tween_property(visual, "position", base_pos + Vector2(3.0, -1.0), 0.04)
	_shake_tween.tween_property(visual, "position", base_pos, 0.04)
