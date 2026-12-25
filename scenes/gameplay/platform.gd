@tool
extends StaticBody2D

const GRID_SIZE: float = 40.0

enum TemaPlatform {
	KAYU_RUMPUT,
	AKAR_KUNO,
	BATU_LUMUT,
	TEBING_GELAP
}

@export var aktif_di_level: bool = true:
	set(value):
		aktif_di_level = value
		if is_node_ready():
			_apply_status_aktif()

@export var tema: TemaPlatform = TemaPlatform.KAYU_RUMPUT:
	set(value):
		tema = value
		if is_node_ready():
			_update_ukuran()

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

@export_group("Aset Tekstur Tema (Isi Sekali di platform.tscn)")
@export var tex_kayu_rumput: Texture2D:
	set(value):
		tex_kayu_rumput = value
		if is_node_ready():
			_update_ukuran()

@export var tex_akar_kuno: Texture2D:
	set(value):
		tex_akar_kuno = value
		if is_node_ready():
			_update_ukuran()

@export var tex_batu_lumut: Texture2D:
	set(value):
		tex_batu_lumut = value
		if is_node_ready():
			_update_ukuran()

@export var tex_tebing_gelap: Texture2D:
	set(value):
		tex_tebing_gelap = value
		if is_node_ready():
			_update_ukuran()

@onready var visual: NinePatchRect = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _posisi_awal_visual: Vector2 = Vector2.ZERO
var _cached_tex: Texture2D = null
var _cached_rect: Rect2 = Rect2()
var _shake_tween: Tween


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("platform")
	_update_ukuran()
	_apply_status_aktif()


func _apply_status_aktif() -> void:
	visible = aktif_di_level
	if collision_shape != null:
		collision_shape.disabled = not aktif_di_level
	collision_layer = 1 if aktif_di_level else 0


func _get_texture_tema() -> Texture2D:
	match tema:
		TemaPlatform.KAYU_RUMPUT:
			return tex_kayu_rumput
		TemaPlatform.AKAR_KUNO:
			return tex_akar_kuno
		TemaPlatform.BATU_LUMUT:
			return tex_batu_lumut
		TemaPlatform.TEBING_GELAP:
			return tex_tebing_gelap
	return null


func _potong_margin_transparan() -> void:
	if visual.texture == null:
		return
	if visual.texture != _cached_tex:
		_cached_tex = visual.texture
		_cached_rect = _hitung_area_isi(visual.texture)
	if _cached_rect.has_area():
		visual.region_rect = _cached_rect


func _hitung_area_isi(tex: Texture2D) -> Rect2:
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return Rect2()
	if img.is_compressed():
		if img.decompress() != OK:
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

	var chosen_tex: Texture2D = _get_texture_tema()
	if chosen_tex != null:
		visual.texture = chosen_tex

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

	# Kunci proporsi tinggi gambar lalu ulangi bagian tengah 1:1 (anti melar & anti gepeng)
	if _cached_rect.has_area() and _cached_rect.size.y > 0.0:
		var s: float = tebal_px / _cached_rect.size.y
		var local_w: float = lebar_px / s
		var local_h: float = _cached_rect.size.y
		var cap_x: int = mini(int(_cached_rect.size.x * 0.07), int(local_w * 0.42))

		visual.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		visual.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
		visual.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		visual.patch_margin_left = cap_x
		visual.patch_margin_right = cap_x
		visual.patch_margin_top = 0
		visual.patch_margin_bottom = 0

		visual.size = Vector2(local_w, local_h)
		visual.pivot_offset = visual.size * 0.5
		_posisi_awal_visual = -visual.size * 0.5
		visual.position = _posisi_awal_visual
		visual.scale = Vector2(s, s)
	else:
		visual.scale = Vector2.ONE
		visual.size = Vector2(lebar_px, tebal_px)
		visual.pivot_offset = visual.size * 0.5
		_posisi_awal_visual = -visual.size * 0.5
		visual.position = _posisi_awal_visual


func on_arrow_blocked(_arrow: Node) -> void:
	if not aktif_di_level or visual == null:
		return

	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	visual.position = _posisi_awal_visual

	_shake_tween = create_tween()
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(-5.0, -2.0), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(5.0, 2.0), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(-3.0, 1.0), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(3.0, -1.0), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual, 0.04)
