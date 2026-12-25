@tool
extends StaticBody2D

const GRID_SIZE: float = 40.0

enum TemaObstacle {
	BATANG_POHON,
	AKAR_KUNO,
	BATU_LUMUT,
	TEBING_GELAP,
	STALAGTIT
}

enum BentukHitbox {
	AUTO_SESUAI_TEMA,
	KOTAK,
	SEGITIGA_ATAS,
	SEGITIGA_BAWAH
}

@export var aktif_di_level: bool = true:
	set(value):
		aktif_di_level = value
		if is_node_ready():
			_apply_status_aktif()

@export var tema: TemaObstacle = TemaObstacle.BATANG_POHON:
	set(value):
		tema = value
		if is_node_ready():
			_update_ukuran()

@export var bentuk_hitbox: BentukHitbox = BentukHitbox.AUTO_SESUAI_TEMA:
	set(value):
		bentuk_hitbox = value
		if is_node_ready():
			_update_ukuran()

@export_range(0.5, 8.0, 0.5) var lebar_grid: float = 1.0:
	set(value):
		lebar_grid = value
		if is_node_ready():
			_update_ukuran()

@export_range(1.0, 14.0, 0.5) var tinggi_grid: float = 6.0:
	set(value):
		tinggi_grid = value
		if is_node_ready():
			_update_ukuran()

@export_group("Penghalang Bisa Hancur")
## Centang di level tertentu jika ingin penghalang ini bisa dihancurkan panah
@export var bisa_hancur: bool = false
@export_range(1, 5, 1) var jumlah_tembakan_hancur: int = 2
## Warna penanda saat sudah terkena tembakan pertama (retak)
@export var warna_retak: Color = Color(0.72, 0.48, 0.45, 1.0)
## Opsional: masukkan gambar versi retak jika punya (kosongkan agar pakai perubahan warna otomatis)
@export var tex_retak_opsional: Texture2D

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

@export_group("Aset Tekstur Tema (Isi Sekali di obstacle.tscn)")
@export var tex_batang_pohon: Texture2D:
	set(value):
		tex_batang_pohon = value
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

@export var tex_stalagtit: Texture2D:
	set(value):
		tex_stalagtit = value
		if is_node_ready():
			_update_ukuran()

@onready var visual: NinePatchRect = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _posisi_awal_visual: Vector2 = Vector2.ZERO
var _scale_awal_visual: Vector2 = Vector2.ONE
var _modulate_awal: Color = Color.WHITE
var _cached_tex: Texture2D = null
var _cached_rect: Rect2 = Rect2()
var _shake_tween: Tween
var _sisa_hp: int = 2
var _sudah_hancur: bool = false


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("obstacle")
	_sisa_hp = jumlah_tembakan_hancur
	_sudah_hancur = false
	if visual != null:
		_modulate_awal = visual.modulate
	_update_ukuran()
	_apply_status_aktif()


func _apply_status_aktif() -> void:
	visible = aktif_di_level
	if collision_shape != null:
		collision_shape.disabled = not aktif_di_level
	collision_layer = 1 if aktif_di_level else 0


func _get_bentuk_aktif() -> BentukHitbox:
	if bentuk_hitbox != BentukHitbox.AUTO_SESUAI_TEMA:
		return bentuk_hitbox
	match tema:
		TemaObstacle.TEBING_GELAP:
			return BentukHitbox.SEGITIGA_ATAS
		TemaObstacle.STALAGTIT:
			return BentukHitbox.SEGITIGA_BAWAH
		_:
			return BentukHitbox.KOTAK


func _get_texture_tema() -> Texture2D:
	match tema:
		TemaObstacle.BATANG_POHON:
			return tex_batang_pohon
		TemaObstacle.AKAR_KUNO:
			return tex_akar_kuno
		TemaObstacle.BATU_LUMUT:
			return tex_batu_lumut
		TemaObstacle.TEBING_GELAP:
			return tex_tebing_gelap
		TemaObstacle.STALAGTIT:
			return tex_stalagtit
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


func _terapkan_tampilan_visual(bentuk: BentukHitbox, lebar_px: float, tinggi_px: float) -> void:
	_potong_margin_transparan()

	# Pilar kotak diulang vertikal 1:1 (anti melar & anti gepeng); segitiga tetap proporsional utuh
	if bentuk == BentukHitbox.KOTAK and _cached_rect.has_area() and _cached_rect.size.x > 0.0:
		var s: float = lebar_px / _cached_rect.size.x
		var local_w: float = _cached_rect.size.x
		var local_h: float = tinggi_px / s
		var cap_y: int = mini(int(_cached_rect.size.y * 0.07), int(local_h * 0.42))

		visual.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		visual.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		visual.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
		visual.patch_margin_left = 0
		visual.patch_margin_right = 0
		visual.patch_margin_top = cap_y
		visual.patch_margin_bottom = cap_y

		visual.size = Vector2(local_w, local_h)
		visual.pivot_offset = visual.size * 0.5
		_posisi_awal_visual = -visual.size * 0.5
		_scale_awal_visual = Vector2(s, s)
		visual.position = _posisi_awal_visual
		visual.scale = _scale_awal_visual
	else:
		visual.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		visual.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		visual.patch_margin_left = 0
		visual.patch_margin_right = 0
		visual.patch_margin_top = 0
		visual.patch_margin_bottom = 0

		visual.size = Vector2(lebar_px, tinggi_px)
		visual.pivot_offset = visual.size * 0.5
		_posisi_awal_visual = -visual.size * 0.5
		_scale_awal_visual = Vector2.ONE
		visual.position = _posisi_awal_visual
		visual.scale = _scale_awal_visual


func _update_ukuran() -> void:
	if visual == null or collision_shape == null:
		return

	var chosen_tex: Texture2D = _get_texture_tema()
	if chosen_tex != null:
		visual.texture = chosen_tex

	var bentuk: BentukHitbox = _get_bentuk_aktif()
	var lebar_px: float = lebar_grid * GRID_SIZE
	var tinggi_px: float = tinggi_grid * GRID_SIZE
	var col_w: float = maxf(8.0, lebar_px - padding_samping * 2.0)
	var col_h: float = maxf(8.0, tinggi_px - padding_atas_bawah * 2.0)

	if bentuk == BentukHitbox.KOTAK:
		var rect_shape: RectangleShape2D
		if collision_shape.shape is RectangleShape2D and collision_shape.shape.resource_local_to_scene:
			rect_shape = collision_shape.shape as RectangleShape2D
		else:
			rect_shape = RectangleShape2D.new()
			rect_shape.resource_local_to_scene = true
			collision_shape.shape = rect_shape
		rect_shape.size = Vector2(col_w, col_h)
	else:
		var poly_shape: ConvexPolygonShape2D
		if collision_shape.shape is ConvexPolygonShape2D and collision_shape.shape.resource_local_to_scene:
			poly_shape = collision_shape.shape as ConvexPolygonShape2D
		else:
			poly_shape = ConvexPolygonShape2D.new()
			poly_shape.resource_local_to_scene = true
			collision_shape.shape = poly_shape

		var hw: float = col_w * 0.5
		var hh: float = col_h * 0.5
		if bentuk == BentukHitbox.SEGITIGA_ATAS:
			poly_shape.points = PackedVector2Array([
				Vector2(0.0, -hh),
				Vector2(hw, hh),
				Vector2(-hw, hh)
			])
		else:
			poly_shape.points = PackedVector2Array([
				Vector2(-hw, -hh),
				Vector2(hw, -hh),
				Vector2(0.0, hh)
			])

	collision_shape.position = Vector2.ZERO
	_terapkan_tampilan_visual(bentuk, lebar_px, tinggi_px)


func on_arrow_blocked(_arrow: Node) -> void:
	if _sudah_hancur or not aktif_di_level or visual == null:
		return

	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	visual.position = _posisi_awal_visual

	if bisa_hancur:
		_sisa_hp -= 1
		if _sisa_hp <= 0:
			_hancurkan_obstacle()
			return
		_efek_retak()
		return

	_shake_tween = create_tween()
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(5, 0), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(-5, 0), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(3, 0), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual, 0.04)


func _efek_retak() -> void:
	if tex_retak_opsional != null:
		visual.texture = tex_retak_opsional
		_terapkan_tampilan_visual(_get_bentuk_aktif(), lebar_grid * GRID_SIZE, tinggi_grid * GRID_SIZE)

	var progres: float = float(jumlah_tembakan_hancur - _sisa_hp) / float(maxi(1, jumlah_tembakan_hancur - 1))
	var target_col: Color = _modulate_awal.lerp(_modulate_awal * warna_retak, progres)

	_shake_tween = create_tween()
	_shake_tween.tween_property(visual, "modulate", Color(1.6, 1.6, 1.6, 1.0), 0.04)
	_shake_tween.parallel().tween_property(visual, "position", _posisi_awal_visual + Vector2(7, -2), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(-7, 2), 0.04)
	_shake_tween.parallel().tween_property(visual, "modulate", target_col, 0.1)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(4, 0), 0.04)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual, 0.04)


func _hancurkan_obstacle() -> void:
	_sudah_hancur = true
	collision_layer = 0
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)

	visual.pivot_offset = visual.size * 0.5
	_shake_tween = create_tween()
	_shake_tween.tween_property(visual, "modulate", Color(1.8, 1.8, 1.8, 1.0), 0.05)
	_shake_tween.parallel().tween_property(visual, "position", _posisi_awal_visual + Vector2(8, -3), 0.05)
	_shake_tween.tween_property(visual, "position", _posisi_awal_visual + Vector2(-8, 3), 0.05)
	_shake_tween.tween_property(visual, "scale", _scale_awal_visual * 0.15, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_shake_tween.parallel().tween_property(visual, "modulate:a", 0.0, 0.18)
	_shake_tween.tween_callback(queue_free)
