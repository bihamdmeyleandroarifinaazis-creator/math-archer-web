extends Control

@export_file("*.tscn") var next_scene_path: String = "res://scenes/screens/main_menu.tscn"
@export var title_font: Font
@export var body_font: Font

## Jika false: layar diam menunggu pemain klik / tekan Enter atau Space.
## Jika true: otomatis pindah setelah intro + auto_advance_delay detik.
@export var auto_advance: bool = false
@export var auto_advance_delay: float = 4.0

@onready var background: ColorRect = $Background
@onready var glow: TextureRect = $Glow
@onready var char_center: TextureRect = $CharacterContainer/CharCenter
@onready var char_left: TextureRect = $CharacterContainer/CharLeft
@onready var char_right: TextureRect = $CharacterContainer/CharRight
@onready var title_label: Label = $TitleLabel
@onready var subtitle_label: Label = $SubtitleLabel
@onready var skip_hint: Label = $SkipHint
@onready var fade_overlay: ColorRect = $FadeOverlay

var _is_transitioning: bool = false
var _can_interact: bool = false
var _main_tween: Tween
var _hint_tween: Tween


func _ready() -> void:
	# 1. Preload Main Menu di background sejak awal
	if ResourceLoader.exists(next_scene_path):
		ResourceLoader.load_threaded_request(next_scene_path)

	# 2. Pastikan latar, glow, fade overlay, dan gaya teks siap
	fade_overlay.visible = true
	fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_overlay.color = Color("#152c18")
	background.color = Color("#152c18")
	_setup_glow()
	_setup_labels()

	# Sembunyikan sementara & tunggu layout Godot selesai membaca ukuran font/layar
	glow.modulate.a = 0.0
	skip_hint.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0
	title_label.modulate.a = 0.0
	for c in [char_center, char_left, char_right]:
		c.modulate.a = 0.0

	await get_tree().process_frame
	await get_tree().process_frame
	if _is_transitioning:
		return

	# 3. Tata ulang posisi vertikal ketiga label agar rapi & tidak mungkin bertumpuk
	_layout_labels()

	await get_tree().process_frame
	if _is_transitioning:
		return

	# 4. Simpan posisi akhir & atur kondisi awal animasi masuk
	var pos_center := char_center.position
	var pos_left := char_left.position
	var pos_right := char_right.position
	var pos_title_y := title_label.position.y

	char_center.position = pos_center + Vector2(0, 40)
	char_left.position = pos_left + Vector2(-20, 32)
	char_right.position = pos_right + Vector2(20, 32)
	for c in [char_center, char_left, char_right]:
		c.pivot_offset = c.size / 2.0
		c.scale = Vector2(0.75, 0.75)

	title_label.pivot_offset = title_label.size / 2.0
	title_label.scale = Vector2(0.65, 0.65)
	title_label.position.y = pos_title_y - 24.0

	# 5. Jalankan animasi masuk satu kali (setelah itu karakter & judul diam)
	_main_tween = create_tween().set_parallel(true)

	# Fade-in layar & glow keemasan
	_main_tween.tween_property(fade_overlay, "color:a", 0.0, 0.4)
	_main_tween.tween_property(glow, "modulate:a", 1.0, 0.65)
	_main_tween.tween_callback(func() -> void: _can_interact = true).set_delay(0.4)

	# Karakter tengah muncul duluan, disusul kiri & kanan
	_animate_char_enter(char_center, pos_center, 0.22)
	_animate_char_enter(char_left, pos_left, 0.36)
	_animate_char_enter(char_right, pos_right, 0.36)

	# Judul membal turun di tengah, diikuti subjudul & teks klik
	_main_tween.tween_property(title_label, "position:y", pos_title_y, 0.55)\
		.set_delay(0.72).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_main_tween.tween_property(title_label, "scale", Vector2.ONE, 0.55)\
		.set_delay(0.72).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_main_tween.tween_property(title_label, "modulate:a", 1.0, 0.38).set_delay(0.72)

	_main_tween.tween_property(subtitle_label, "modulate:a", 1.0, 0.45).set_delay(1.08)
	_main_tween.tween_property(skip_hint, "modulate:a", 0.9, 0.45).set_delay(1.35)

	# Setelah intro selesai -> hanya tulisan klik yang beranimasi denyut
	_main_tween.chain().tween_callback(_mulai_animasi_hint)

	if auto_advance:
		_main_tween.set_parallel(false)
		_main_tween.tween_interval(auto_advance_delay)
		_main_tween.tween_callback(_transisi_ke_menu)


func _setup_glow() -> void:
	if glow.texture != null:
		return
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([
		Color(0.86, 0.72, 0.30, 0.36),
		Color(0.35, 0.45, 0.18, 0.12),
		Color(0.08, 0.17, 0.09, 0.0),
	])
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])

	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.42)
	tex.fill_to = Vector2(0.95, 0.42)
	tex.width = 512
	tex.height = 512

	glow.texture = tex
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _setup_labels() -> void:
	if title_font != null:
		title_label.add_theme_font_override("font", title_font)
	if body_font != null:
		subtitle_label.add_theme_font_override("font", body_font)
		skip_hint.add_theme_font_override("font", body_font)

	# Judul utama (outline lebih gelap + bayangan halus agar menonjol)
	title_label.add_theme_color_override("font_color", Color("#f7f3e3"))
	title_label.add_theme_color_override("font_outline_color", Color("#08160a"))
	title_label.add_theme_constant_override("outline_size", 10)
	title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	title_label.add_theme_constant_override("shadow_offset_y", 4)
	title_label.add_theme_font_size_override("font_size", 66)

	subtitle_label.add_theme_color_override("font_color", Color("#f5ebd1"))
	subtitle_label.add_theme_font_size_override("font_size", 24)

	skip_hint.add_theme_color_override("font_color", Color("#f5ebd1"))
	skip_hint.add_theme_font_size_override("font_size", 18)

	for lbl in [title_label, subtitle_label, skip_hint]:
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _layout_labels() -> void:
	var view_h := size.y
	if view_h <= 0.0:
		view_h = get_viewport_rect().size.y

	var title_h := maxf(title_label.get_combined_minimum_size().y, 72.0)
	var sub_h := maxf(subtitle_label.get_combined_minimum_size().y, 32.0)
	var hint_h := maxf(skip_hint.get_combined_minimum_size().y, 26.0)

	var gap_title_sub := 4.0
	var hint_top := view_h - hint_h - 24.0
	var title_top := view_h * 0.68

	# Cegah subtitle mendekati atau menabrak teks klik di layar yang pendek
	var max_title_top := hint_top - 22.0 - sub_h - gap_title_sub - title_h
	if title_top > max_title_top:
		title_top = max_title_top
	var sub_top := title_top + title_h + gap_title_sub

	_place_label_band(title_label, title_top, title_h)
	_place_label_band(subtitle_label, sub_top, sub_h)
	_place_label_band(skip_hint, hint_top, hint_h)


func _place_label_band(label: Label, top_y: float, height: float) -> void:
	label.scale = Vector2.ONE
	label.set_anchor_and_offset(SIDE_LEFT, 0.0, 0.0)
	label.set_anchor_and_offset(SIDE_RIGHT, 1.0, 0.0)
	label.set_anchor_and_offset(SIDE_TOP, 0.0, top_y)
	label.set_anchor_and_offset(SIDE_BOTTOM, 0.0, top_y + height)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH


func _animate_char_enter(node: Control, target_pos: Vector2, delay: float) -> void:
	_main_tween.tween_property(node, "position", target_pos, 0.55)\
		.set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_main_tween.tween_property(node, "scale", Vector2.ONE, 0.55)\
		.set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_main_tween.tween_property(node, "modulate:a", 1.0, 0.38).set_delay(delay)


func _mulai_animasi_hint() -> void:
	if _is_transitioning:
		return
	_hint_tween = create_tween().set_loops()
	_hint_tween.tween_property(skip_hint, "modulate:a", 0.25, 0.85)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.tween_property(skip_hint, "modulate:a", 0.95, 0.85)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _input(event: InputEvent) -> void:
	if _is_transitioning or not _can_interact:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_transisi_ke_menu()
	elif event is InputEventScreenTouch and event.pressed:
		_transisi_ke_menu()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_transisi_ke_menu()


func _transisi_ke_menu() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true

	if _main_tween and _main_tween.is_valid():
		_main_tween.kill()
	if _hint_tween and _hint_tween.is_valid():
		_hint_tween.kill()

	if not ResourceLoader.exists(next_scene_path):
		push_error("SplashScreen: Scene tujuan tidak ditemukan -> " + next_scene_path)
		return

	var out_tween := create_tween()
	out_tween.tween_property(fade_overlay, "color:a", 1.0, 0.35)
	out_tween.tween_callback(func() -> void:
		var tree := get_tree()
		if tree == null:
			return
		var status := ResourceLoader.load_threaded_get_status(next_scene_path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(next_scene_path) as PackedScene
			tree.call_deferred("change_scene_to_packed", packed)
		else:
			tree.call_deferred("change_scene_to_file", next_scene_path)
	)
