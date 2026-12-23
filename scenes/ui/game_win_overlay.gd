extends CanvasLayer

signal next_level_clicked()
signal replay_clicked()
signal main_menu_clicked()

@export var click_sfx: AudioStream

@onready var panel_card: PanelContainer = %PanelCard
@onready var title_label: Label = %TitleLabel
@onready var message_label: Label = %MessageLabel
@onready var btn_next_level: Button = %BtnNextLevel
@onready var btn_replay: Button = %BtnReplay
@onready var btn_main_menu: Button = %BtnMainMenu

var _sfx_player: AudioStreamPlayer
var _story_after_text: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	if get_tree().current_scene != self:
		visible = false

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx_player)

	btn_next_level.pressed.connect(_on_next_pressed)
	btn_replay.pressed.connect(_on_replay_pressed)
	btn_main_menu.pressed.connect(_on_main_menu_pressed)

	if EventBus.has_signal("level_won"):
		EventBus.level_won.connect(show_game_win)


func _exit_tree() -> void:
	if EventBus.has_signal("level_won") and EventBus.level_won.is_connected(show_game_win):
		EventBus.level_won.disconnect(show_game_win)


func set_story_after(text: String) -> void:
	_story_after_text = text.strip_edges()


func show_game_win() -> void:
	var has_next: bool = GameManager.current_level < GameManager.total_levels
	btn_next_level.visible = true

	if has_next:
		title_label.text = "GAME WIN!"
		message_label.text = _story_after_text if not _story_after_text.is_empty() else "Tepat sasaran! Persamaanmu berhasil mengenai target dengan akurat."
		btn_next_level.text = "LANJUT KE PETA"
	else:
		title_label.text = "MISI SELESAI!"
		message_label.text = _story_after_text if not _story_after_text.is_empty() else "Hebat! Seluruh tantangan panahan matematika berhasil ditaklukkan."
		btn_next_level.text = "KEMBALI KE PETA"

	visible = true
	_animate_popup()


func _on_next_pressed() -> void:
	_play_click()
	visible = false
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	next_level_clicked.emit()


func _on_replay_pressed() -> void:
	_play_click()
	visible = false
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	replay_clicked.emit()


func _on_main_menu_pressed() -> void:
	_play_click()
	visible = false
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	main_menu_clicked.emit()


func _play_click() -> void:
	if click_sfx != null and _sfx_player != null:
		_sfx_player.stream = click_sfx
		_sfx_player.play()


func _animate_popup() -> void:
	await get_tree().process_frame
	if not is_instance_valid(panel_card):
		return
	panel_card.pivot_offset = panel_card.size * 0.5
	panel_card.scale = Vector2(0.86, 0.86)
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(panel_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
