extends Control

const LEVELS_DATA_PATH: String = "res://data/levels.json"
const MAIN_MENU_CANDIDATES: Array[String] = [
	"res://scenes/main_menu.tscn",
	"res://scenes/screens/main_menu.tscn",
	"res://scenes/ui/main_menu.tscn"
]

const FOG_SHADER_CODE: String = """
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fog_color : source_color = vec4(0.86, 0.92, 0.89, 1.0);
uniform float speed = 0.14;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.02;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv1 = UV * vec2(2.6, 1.7) + vec2(TIME * speed, TIME * speed * 0.15);
	vec2 uv2 = UV * vec2(4.4, 2.8) - vec2(TIME * speed * 0.45, -TIME * speed * 0.12);
	float n = fbm(uv1) * 0.65 + fbm(uv2) * 0.35;

	float soft_mask = smoothstep(1.0 - progress * 1.35, 1.35 - progress * 1.35, n);
	float alpha = smoothstep(0.0, 0.14, progress) * mix(soft_mask, 1.0, smoothstep(0.75, 1.0, progress));
	vec3 col = mix(fog_color.rgb * 0.88, fog_color.rgb * 1.04, n);
	COLOR = vec4(col, clamp(alpha, 0.0, 1.0) * fog_color.a);
}
"""

@export_group("Pengaturan Halaman & Testing")
@export_range(1, 5, 1) var levels_per_page: int = 5
## Centang saat testing agar seluruh level dan halaman bisa dicoba langsung
@export var unlock_all_for_test: bool = false
## Latar peta per halaman (opsional: jika diisi, menimpa path dari JSON)
@export var page_backgrounds: Array[Texture2D] = []

@export_group("Efek Kabut Antar Bab")
@export var efek_kabut_transisi: bool = true
@export var warna_kabut: Color = Color(0.86, 0.92, 0.89, 1.0)
@export_range(0.2, 1.5, 0.05) var durasi_kabut_masuk: float = 0.45
@export_range(0.3, 2.0, 0.05) var durasi_kabut_hilang: float = 0.75

@export_group("Gambar Pin Custom (Opsional)")
@export var pin_unlocked_tex: Texture2D
@export var pin_completed_tex: Texture2D
@export var pin_locked_tex: Texture2D
@export var click_sfx: AudioStream

@onready var map_background: TextureRect = %MapBackground
@onready var path_line: Line2D = %PathLine
@onready var btn_back: Button = %BtnBack
@onready var chapter_title_label: Label = %ChapterTitleLabel
@onready var btn_replay_story: Button = %BtnReplayStory
@onready var btn_prev_page: Button = %BtnPrevPage
@onready var page_info_label: Label = %PageInfoLabel
@onready var btn_next_page: Button = %BtnNextPage
@onready var quest_overlay: CanvasLayer = %QuestPanelOverlay
@onready var story_overlay: CanvasLayer = %StoryDialogueOverlay

# Disimpan secara static agar prolog bab tidak terus berulang setiap balik dari level
static var _watched_chapters: Dictionary = {}

var _chapters: Array = []
var _levels: Array = []
var _pins: Array[Button] = []
var _current_page: int = 0
var _total_pages: int = 1
var _pending_scene_path: String = ""
var _sfx_player: AudioStreamPlayer

var _fog_rect: ColorRect
var _fog_material: ShaderMaterial
var _fog_tween: Tween
var _current_fog_progress: float = 0.0
var _is_transitioning: bool = false


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	for i in range(1, 6):
		var pin := find_child("Pin%d" % i, true, false) as Button
		if pin != null:
			_pins.append(pin)
			var slot_idx: int = i - 1
			pin.pressed.connect(func(): _on_pin_pressed(slot_idx))

	btn_back.pressed.connect(_on_back_pressed)
	btn_replay_story.pressed.connect(_on_replay_story_pressed)
	btn_prev_page.pressed.connect(_on_prev_page_pressed)
	btn_next_page.pressed.connect(_on_next_page_pressed)

	quest_overlay.start_mission_requested.connect(_on_start_mission_requested)
	story_overlay.dialogue_finished.connect(_on_story_dialogue_finished)

	_setup_fog_overlay()
	_load_json()
	_refresh_page(true)


func _setup_fog_overlay() -> void:
	var shader := Shader.new()
	shader.code = FOG_SHADER_CODE

	_fog_material = ShaderMaterial.new()
	_fog_material.shader = shader
	_fog_material.set_shader_parameter("fog_color", warna_kabut)
	_fog_material.set_shader_parameter("progress", 0.0)

	_fog_rect = ColorRect.new()
	_fog_rect.name = "ChapterFogOverlay"
	_fog_rect.material = _fog_material
	_fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_rect.z_index = 50
	_fog_rect.visible = false
	add_child(_fog_rect)
	_fog_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _set_fog_progress(val: float) -> void:
	_current_fog_progress = clampf(val, 0.0, 1.0)
	if _fog_material != null:
		_fog_material.set_shader_parameter("progress", _current_fog_progress)
	if _fog_rect != null:
		_fog_rect.visible = _current_fog_progress > 0.002


func _transition_to_page(target_page: int) -> void:
	if _is_transitioning or target_page == _current_page:
		return
	if target_page < 0 or target_page >= _total_pages:
		return

	if not efek_kabut_transisi or _fog_rect == null:
		_current_page = target_page
		_refresh_page(true)
		return

	_is_transitioning = true
	if _fog_tween != null and _fog_tween.is_valid():
		_fog_tween.kill()

	# 1. Kabut menggulung halus menutup peta lama
	_fog_tween = create_tween()
	_fog_tween.tween_method(_set_fog_progress, _current_fog_progress, 1.0, durasi_kabut_masuk)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _fog_tween.finished
	if not is_inside_tree():
		return

	# 2. Ganti latar & pin ke bab tujuan saat layar tertutup kabut
	_current_page = target_page
	_refresh_page(false)

	# Jeda singkat agar pergantian terasa lembut, bukan kaget
	await get_tree().create_timer(0.08).timeout
	if not is_inside_tree():
		return

	# 3. Kabut perlahan menghilang sampai benar-benar bersih (0.0)
	_fog_tween = create_tween()
	_fog_tween.tween_method(_set_fog_progress, 1.0, 0.0, durasi_kabut_hilang)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _fog_tween.finished
	if not is_inside_tree():
		return

	_set_fog_progress(0.0)
	_is_transitioning = false
	_try_play_chapter_intro()


func _load_json() -> void:
	if not FileAccess.file_exists(LEVELS_DATA_PATH):
		push_error("[ROADMAP] data/levels.json tidak ditemukan di: " + LEVELS_DATA_PATH)
		return

	var json := JSON.new()
	var err := json.parse(FileAccess.get_file_as_string(LEVELS_DATA_PATH))
	if err != OK:
		push_error("[ROADMAP] Error sintaks di levels.json baris %d: %s" % [json.get_error_line(), json.get_error_message()])
		return

	var parsed = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("[ROADMAP] Format root levels.json tidak valid.")
		return

	levels_per_page = clampi(int(parsed.get("levels_per_page", levels_per_page)), 1, 5)
	_chapters = parsed.get("chapters", [])
	_levels = parsed.get("levels", [])
	_total_pages = maxi(1, int(ceil(float(_levels.size()) / float(levels_per_page))))

	# Langsung buka halaman tempat progres level pemain saat ini berada
	var max_unlocked: int = _get_max_unlocked_level()
	var target_page: int = int(floor(float(maxi(0, max_unlocked - 1)) / float(levels_per_page)))
	_current_page = clampi(target_page, 0, _total_pages - 1)


func _get_max_unlocked_level() -> int:
	if unlock_all_for_test:
		return maxi(99, _levels.size())

	var max_lv: int = 1
	var save_node := get_node_or_null("/root/SaveSystem")
	if save_node != null and save_node.has_method("get_max_unlocked_level"):
		max_lv = maxi(max_lv, int(save_node.get_max_unlocked_level()))

	var tree := get_tree()
	if tree != null:
		max_lv = maxi(max_lv, int(tree.get_meta("max_unlocked_level", 1)))

	return max_lv


func _get_chapter_info(page_idx: int) -> Dictionary:
	for ch in _chapters:
		if int(ch.get("page", -1)) == page_idx + 1:
			return ch
	return {
		"page": page_idx + 1,
		"title": "Bab %d: Wilayah Petualangan" % (page_idx + 1),
		"map_bg": "",
		"intro_dialogue": []
	}


func _resolve_texture(raw_path: String) -> Texture2D:
	if raw_path.is_empty():
		return null

	if ResourceLoader.exists(raw_path):
		return load(raw_path) as Texture2D

	var base_name: String = raw_path.get_file().get_basename()
	var full_file: String = raw_path.get_file()
	var search_dirs: Array[String] = []
	for d in [
		raw_path.get_base_dir(),
		"res://assets/sprites/map",
		"res://assets/sprites/maps",
		"res://assets/sprites",
		"res://assets/sprites/ui"
	]:
		if not d.is_empty() and not search_dirs.has(d):
			search_dirs.append(d)

	var exts: Array[String] = ["png", "jpg", "jpeg", "webp"]
	for dir_path in search_dirs:
		for ext in exts:
			var candidate: String = "%s/%s.%s" % [dir_path, base_name, ext]
			if ResourceLoader.exists(candidate):
				print("[ROADMAP] '%s' tidak ada, otomatis pakai '%s'" % [raw_path, candidate])
				return load(candidate) as Texture2D

		for ext in exts:
			var double_candidate: String = "%s/%s.%s" % [dir_path, full_file, ext]
			if ResourceLoader.exists(double_candidate):
				print("[ROADMAP] Terdeteksi ekstensi dobel, otomatis pakai '%s'" % double_candidate)
				return load(double_candidate) as Texture2D

	push_warning("[ROADMAP] Background tidak ditemukan untuk path: " + raw_path)
	return null


func _refresh_page(allow_auto_intro: bool) -> void:
	var ch: Dictionary = _get_chapter_info(_current_page)
	chapter_title_label.text = str(ch.get("title", "Bab %d" % (_current_page + 1)))
	page_info_label.text = "Halaman %d / %d" % [_current_page + 1, _total_pages]

	btn_prev_page.disabled = _current_page <= 0
	btn_next_page.disabled = _current_page >= _total_pages - 1
	btn_prev_page.visible = _total_pages > 1
	btn_next_page.visible = _total_pages > 1

	var bg_tex: Texture2D = null
	if _current_page < page_backgrounds.size() and page_backgrounds[_current_page] != null:
		bg_tex = page_backgrounds[_current_page]
	else:
		var bg_path: String = str(ch.get("map_bg", ""))
		bg_tex = _resolve_texture(bg_path)

	if bg_tex != null:
		map_background.texture = bg_tex

	var start_idx: int = _current_page * levels_per_page
	var max_unlocked: int = _get_max_unlocked_level()
	var line_points := PackedVector2Array()

	for slot in range(_pins.size()):
		var pin: Button = _pins[slot]
		var lv_idx: int = start_idx + slot
		if lv_idx >= _levels.size() or slot >= levels_per_page:
			pin.visible = false
			continue

		var lv: Dictionary = _levels[lv_idx]
		var lv_id: int = int(lv.get("id", lv_idx + 1))
		var is_unlocked: bool = lv_id <= max_unlocked
		var is_completed: bool = lv_id < max_unlocked

		pin.visible = true
		pin.text = str(lv_id)
		pin.set_meta("level_data", lv)
		pin.set_meta("is_unlocked", is_unlocked)

		var name_lbl := pin.get_node_or_null("PinLabel") as Label
		if name_lbl != null:
			name_lbl.text = str(lv.get("short_name", "Lv %d" % lv_id))

		_apply_pin_visual(pin, is_unlocked, is_completed)
		line_points.append(pin.position + pin.size * 0.5)

	path_line.points = line_points

	var intro_lines: Array = ch.get("intro_dialogue", [])
	btn_replay_story.visible = not intro_lines.is_empty()
	if allow_auto_intro:
		_try_play_chapter_intro()


func _try_play_chapter_intro() -> void:
	var ch: Dictionary = _get_chapter_info(_current_page)
	var intro_lines: Array = ch.get("intro_dialogue", [])
	if not intro_lines.is_empty() and not _watched_chapters.has(_current_page):
		_watched_chapters[_current_page] = true
		_pending_scene_path = ""
		story_overlay.play_dialogue(intro_lines)


func _apply_pin_visual(pin: Button, is_unlocked: bool, is_completed: bool) -> void:
	var tex: Texture2D = pin_locked_tex
	if is_completed and pin_completed_tex != null:
		tex = pin_completed_tex
	elif is_unlocked and pin_unlocked_tex != null:
		tex = pin_unlocked_tex

	if tex != null:
		var st := StyleBoxTexture.new()
		st.texture = tex
		var st_hover := st.duplicate() as StyleBoxTexture
		st_hover.modulate_color = Color(1.1, 1.1, 1.1)
		pin.add_theme_stylebox_override("normal", st)
		pin.add_theme_stylebox_override("hover", st_hover)
		pin.add_theme_stylebox_override("pressed", st)

	pin.modulate = Color.WHITE if is_unlocked else Color(0.62, 0.62, 0.62, 0.95)


func _on_pin_pressed(slot_idx: int) -> void:
	if _is_transitioning or slot_idx < 0 or slot_idx >= _pins.size():
		return
	_play_click()
	var pin: Button = _pins[slot_idx]
	if not pin.has_meta("level_data"):
		return
	var lv: Dictionary = pin.get_meta("level_data")
	var unlocked: bool = bool(pin.get_meta("is_unlocked"))
	quest_overlay.open_quest(lv, unlocked)


func _on_start_mission_requested(level_data: Dictionary) -> void:
	var scene_path: String = str(level_data.get("scene_path", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_warning("Roadmap: Scene level belum ada -> " + scene_path)
		return

	var pre_lines: Array = level_data.get("dialogue_before", [])
	if not pre_lines.is_empty():
		_pending_scene_path = scene_path
		story_overlay.play_dialogue(pre_lines)
	else:
		_enter_level(scene_path)


func _on_story_dialogue_finished() -> void:
	if not _pending_scene_path.is_empty():
		var target := _pending_scene_path
		_pending_scene_path = ""
		_enter_level(target)


func _enter_level(scene_path: String) -> void:
	var tree := get_tree()
	if tree != null:
		tree.paused = false
		tree.call_deferred("change_scene_to_file", scene_path)


func _on_prev_page_pressed() -> void:
	if _current_page <= 0 or _is_transitioning:
		return
	_play_click()
	_transition_to_page(_current_page - 1)


func _on_next_page_pressed() -> void:
	if _current_page >= _total_pages - 1 or _is_transitioning:
		return
	_play_click()
	_transition_to_page(_current_page + 1)


func _on_replay_story_pressed() -> void:
	if _is_transitioning:
		return
	_play_click()
	var ch: Dictionary = _get_chapter_info(_current_page)
	var intro_lines: Array = ch.get("intro_dialogue", [])
	if not intro_lines.is_empty():
		_pending_scene_path = ""
		story_overlay.play_dialogue(intro_lines)


func _on_back_pressed() -> void:
	if _is_transitioning:
		return
	_play_click()
	if GameManager.has_method("go_to_main_menu"):
		GameManager.go_to_main_menu()
		return
	var tree := get_tree()
	if tree == null:
		return
	for path in MAIN_MENU_CANDIDATES:
		if ResourceLoader.exists(path):
			tree.call_deferred("change_scene_to_file", path)
			return


func _play_click() -> void:
	if click_sfx != null and _sfx_player != null:
		_sfx_player.stream = click_sfx
		_sfx_player.play()
