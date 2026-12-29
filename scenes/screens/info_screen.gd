extends Control

@export_file("*.tscn") var main_menu_path: String = "res://scenes/screens/main_menu.tscn"
@export var title_font: Font
@export var body_font: Font
@export var scroll_speed: float = 55.0

@onready var background: ColorRect = $Background
@onready var characters_layer: Control = $CharactersLayer
@onready var clip_area: Control = $ClipArea
@onready var credits_text: RichTextLabel = $ClipArea/CreditsText
@onready var back_button: TextureButton = $BackButton
@onready var click_sound: AudioStreamPlayer = $ClickSound

var _is_changing_scene: bool = false
var _is_ready_to_scroll: bool = false
var _is_fast_forward: bool = false
var _text_height: float = 0.0
var _back_tween: Tween


func _ready() -> void:
	_setup_layout_and_style()
	_setup_credits_content()
	_add_edge_fades()

	clip_area.gui_input.connect(_on_clip_area_gui_input)
	back_button.pressed.connect(_on_back_button_pressed)
	back_button.mouse_entered.connect(_animate_back_scale.bind(Vector2(1.08, 1.08)))
	back_button.mouse_exited.connect(_animate_back_scale.bind(Vector2.ONE))

	# Sembunyikan teks sesaat agar tidak berkedip sebelum posisi awal siap
	credits_text.modulate.a = 0.0
	characters_layer.modulate.a = 0.0

	await get_tree().process_frame
	await get_tree().process_frame

	_text_height = maxf(credits_text.size.y, float(credits_text.get_content_height()))
	credits_text.position.y = clip_area.size.y
	credits_text.modulate.a = 1.0
	_is_ready_to_scroll = true

	# Karakter fade-in singkat lalu langsung diam (tidak goyang)
	var char_tween := create_tween()
	char_tween.tween_property(characters_layer, "modulate:a", 1.0, 0.45)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not _is_ready_to_scroll or _is_changing_scene:
		return

	# Tahan klik kiri di area teks atau tekan Spasi untuk mempercepat
	var fast := _is_fast_forward or Input.is_key_pressed(KEY_SPACE)
	var current_speed := scroll_speed * (3.0 if fast else 1.0)
	credits_text.position.y -= current_speed * delta

	if credits_text.position.y + _text_height < 0.0:
		credits_text.position.y = clip_area.size.y


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_on_back_button_pressed()


func _on_clip_area_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_is_fast_forward = event.pressed
	elif event is InputEventScreenTouch:
		_is_fast_forward = event.pressed


func _setup_layout_and_style() -> void:
	_set_rect_anchors(background, 0.0, 0.0, 1.0, 1.0)
	background.color = Color("#152c18")

	# Biarkan klik tetap tembus ke area teks / tombol kembali
	characters_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in characters_layer.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Kolom tengah agar menyisakan ruang di kiri & kanan untuk karakter
	# (Jika baris teks terasa terlalu sempit, ubah 0.24 dan 0.76 ke 0.20 dan 0.80)
	clip_area.clip_contents = true
	clip_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_set_rect_anchors(clip_area, 0.24, 0.06, 0.76, 0.85)

	credits_text.bbcode_enabled = true
	credits_text.fit_content = true
	credits_text.scroll_active = false
	credits_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_rect_anchors(credits_text, 0.0, 0.0, 1.0, 0.0)

	credits_text.add_theme_color_override("default_color", Color("#f5ebd1"))
	credits_text.add_theme_font_size_override("normal_font_size", 22)
	credits_text.add_theme_font_size_override("bold_font_size", 28)
	if body_font != null:
		credits_text.add_theme_font_override("normal_font", body_font)
	if title_font != null:
		credits_text.add_theme_font_override("bold_font", title_font)

	# Posisi & ukuran BackButton mengikuti yang kamu atur di kanvas 2D
	back_button.ignore_texture_size = true
	back_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED


func _animate_back_scale(target: Vector2) -> void:
	if _back_tween and _back_tween.is_valid():
		_back_tween.kill()
	back_button.pivot_offset = back_button.size / 2.0
	_back_tween = create_tween()
	_back_tween.tween_property(back_button, "scale", target, 0.12)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _add_edge_fades() -> void:
	clip_area.add_child(_create_fade_rect(true))
	clip_area.add_child(_create_fade_rect(false))


func _create_fade_rect(is_top: bool) -> TextureRect:
	var rect := TextureRect.new()
	var grad := Gradient.new()
	if is_top:
		grad.colors = PackedColorArray([Color("#152c18", 1.0), Color("#152c18", 0.0)])
		_set_rect_anchors(rect, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 64.0)
	else:
		grad.colors = PackedColorArray([Color("#152c18", 0.0), Color("#152c18", 1.0)])
		_set_rect_anchors(rect, 0.0, 1.0, 1.0, 1.0, 0.0, -64.0, 0.0, 0.0)

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)

	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _set_rect_anchors(
	node: Control,
	left: float,
	top: float,
	right: float,
	bottom: float,
	off_left: float = 0.0,
	off_top: float = 0.0,
	off_right: float = 0.0,
	off_bottom: float = 0.0
) -> void:
	node.set_anchor_and_offset(SIDE_LEFT, left, off_left, true)
	node.set_anchor_and_offset(SIDE_RIGHT, right, off_right, true)
	node.set_anchor_and_offset(SIDE_TOP, top, off_top, true)
	node.set_anchor_and_offset(SIDE_BOTTOM, bottom, off_bottom, true)


func _setup_credits_content() -> void:
	# Tempel ulang isi kreditmu sendiri (termasuk nama tim & Google Flow Audio) di sini
	credits_text.text = """[center][color=#e0c167][b]ARCHER MATH[/b][/color]
Petualangan Matematika di Hutan Kartesius

[color=#e0c167][b]TIM PEMBUAT[/b][/color]
Agung Nugroho
Pendidikan Matematika, Universitas Sebelas Maret

Bihamd Meyleandro Arifina Aziz
Pendidikan Matematika, Universitas Sebelas Maret

Bunga Tania Noviandira
Pendidikan Matematika, Universitas Sebelas Maret

[color=#e0c167][b]ASET VISUAL & UI[/b][/color]
Karakter Pemanah & Latar Hutan — Gemini Ai
Tombol Menu, Ikon & Tata Letak UI — Gemini ai & Canva 

[color=#e0c167][b]BACKSOUND & EFEK SUARA[/b][/color]
Musik Latar Hutan (bgm_forest.wav) — Google Flow Audio
Efek Suara Tombol & Klik — Google Flow Audio

[color=#e0c167][b]PERANGKAT & TEKNOLOGI[/b][/color]
Game Engine — Godot Engine 4
Kontrol Versi — GitHub Desktop

[color=#e0c167][b]TERIMA KASIH[/b][/color]
Terima kasih sudah memainkan Archer Math!
Tahan klik di layar untuk mempercepat teks.[/center]"""


func _on_back_button_pressed() -> void:
	if _is_changing_scene:
		return

	if click_sound.stream != null:
		click_sound.play()

	if not ResourceLoader.exists(main_menu_path):
		push_error("InfoScreen: main_menu tidak ditemukan di -> " + main_menu_path)
		return

	_is_changing_scene = true
	var tree := get_tree()
	if tree == null:
		_is_changing_scene = false
		return
	await tree.create_timer(0.1).timeout
	tree.paused = false
	tree.call_deferred("change_scene_to_file", main_menu_path)
