extends Control

const LEVELS_DATA_PATH: String = "res://data/levels.json"
const MAIN_MENU_CANDIDATES: Array[String] = [
	"res://scenes/main_menu.tscn",
	"res://scenes/screens/main_menu.tscn",
	"res://scenes/ui/main_menu.tscn"
]

@export_group("Pengaturan Halaman & Testing")
@export_range(1, 5, 1) var levels_per_page: int = 5
## Centang saat testing agar seluruh level dan halaman bisa dicoba langsung
@export var unlock_all_for_test: bool = false
## Latar peta per halaman (opsional: jika diisi, menimpa path dari JSON)
@export var page_backgrounds: Array[Texture2D] = []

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

	_load_json()
	_refresh_page(true)


func _load_json() -> void:
	if not FileAccess.file_exists(LEVELS_DATA_PATH):
		push_warning("Roadmap: data/levels.json tidak ditemukan.")
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_DATA_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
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


func _refresh_page(allow_auto_intro: bool) -> void:
	var ch: Dictionary = _get_chapter_info(_current_page)
	chapter_title_label.text = str(ch.get("title", "Bab %d" % (_current_page + 1)))
	page_info_label.text = "Halaman %d / %d" % [_current_page + 1, _total_pages]

	btn_prev_page.disabled = _current_page <= 0
	btn_next_page.disabled = _current_page >= _total_pages - 1
	btn_prev_page.visible = _total_pages > 1
	btn_next_page.visible = _total_pages > 1

	# Atur background peta sesuai halaman
	var bg_tex: Texture2D = null
	if _current_page < page_backgrounds.size() and page_backgrounds[_current_page] != null:
		bg_tex = page_backgrounds[_current_page]
	else:
		var bg_path: String = str(ch.get("map_bg", ""))
		if not bg_path.is_empty() and ResourceLoader.exists(bg_path):
			bg_tex = load(bg_path) as Texture2D
	if bg_tex != null:
		map_background.texture = bg_tex

	# Isi 5 slot pin dengan data level pada halaman aktif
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

	# Putar prolog bab otomatis jika belum pernah ditonton
	var intro_lines: Array = ch.get("intro_dialogue", [])
	btn_replay_story.visible = not intro_lines.is_empty()
	if allow_auto_intro and not intro_lines.is_empty() and not _watched_chapters.has(_current_page):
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
	if slot_idx < 0 or slot_idx >= _pins.size():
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
	if _current_page <= 0:
		return
	_play_click()
	_current_page -= 1
	_refresh_page(true)


func _on_next_page_pressed() -> void:
	if _current_page >= _total_pages - 1:
		return
	_play_click()
	_current_page += 1
	_refresh_page(true)


func _on_replay_story_pressed() -> void:
	_play_click()
	var ch: Dictionary = _get_chapter_info(_current_page)
	var intro_lines: Array = ch.get("intro_dialogue", [])
	if not intro_lines.is_empty():
		_pending_scene_path = ""
		story_overlay.play_dialogue(intro_lines)


func _on_back_pressed() -> void:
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
