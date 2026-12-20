extends CanvasLayer

signal start_mission_requested(level_data: Dictionary)
signal closed()

@export var click_sfx: AudioStream

@onready var panel_card: PanelContainer = %PanelCard
@onready var btn_close: Button = %BtnClose
@onready var level_badge_label: Label = %LevelBadgeLabel
@onready var title_label: Label = %TitleLabel
@onready var target_icon: TextureRect = %TargetIcon
@onready var target_name_label: Label = %TargetNameLabel
@onready var materi_label: Label = %MateriLabel
@onready var story_label: Label = %StoryLabel
@onready var btn_start: Button = %BtnStart

var _current_level_data: Dictionary = {}
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS

	if get_tree().current_scene != self:
		visible = false

	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	btn_close.pressed.connect(_on_close_pressed)
	btn_start.pressed.connect(_on_start_pressed)


func open_quest(level_data: Dictionary, is_unlocked: bool) -> void:
	_current_level_data = level_data

	var lv_id: int = int(level_data.get("id", 1))
	level_badge_label.text = "MISI LEVEL %d" % lv_id
	title_label.text = str(level_data.get("title", "Level %d" % lv_id))
	target_name_label.text = "Target: " + str(level_data.get("target_name", "-"))
	materi_label.text = "Materi: " + str(level_data.get("materi", "-"))
	story_label.text = str(level_data.get("story_before", ""))

	var icon_path: String = str(level_data.get("target_icon", ""))
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		target_icon.texture = load(icon_path) as Texture2D
		target_icon.visible = true
	else:
		target_icon.texture = null
		target_icon.visible = false

	btn_start.disabled = not is_unlocked
	btn_start.text = "MULAI MISI" if is_unlocked else "TERKUNCI"

	visible = true
	_animate_open()


func _animate_open() -> void:
	await get_tree().process_frame
	if not is_instance_valid(panel_card):
		return
	panel_card.pivot_offset = panel_card.size * 0.5
	panel_card.scale = Vector2(0.86, 0.86)
	var tw := create_tween()
	tw.tween_property(panel_card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_close_pressed() -> void:
	_play_click()
	visible = false
	closed.emit()


func _on_start_pressed() -> void:
	_play_click()
	visible = false
	start_mission_requested.emit(_current_level_data)


func _play_click() -> void:
	if click_sfx != null and _sfx_player != null:
		_sfx_player.stream = click_sfx
		_sfx_player.play()
