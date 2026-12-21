extends CanvasLayer

signal resumed()
signal restart_requested()
signal main_menu_requested()
signal world_map_requested()

@export var click_sfx: AudioStream

@onready var panel_card: PanelContainer = %PanelCard
@onready var volume_slider: HSlider = %VolumeSlider
@onready var btn_mute: Button = %BtnMute
@onready var btn_resume: Button = %BtnResume
@onready var btn_restart: Button = %BtnRestart
@onready var btn_main_menu: Button = %BtnMainMenu
@onready var btn_world_map: BaseButton = find_child("BtnWorldMap", true, false) as BaseButton

var _sfx_player: AudioStreamPlayer
var _master_bus: int = 0
var _last_volume: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	# Tetap terlihat saat dibuka di editor atau dites F6 sendirian, otomatis sembunyi saat masuk game
	if get_tree().current_scene != self:
		visible = false

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx_player)

	_master_bus = maxi(0, AudioServer.get_bus_index("Master"))
	_sync_audio_ui()

	volume_slider.value_changed.connect(_on_volume_changed)
	btn_mute.pressed.connect(_on_mute_pressed)
	btn_resume.pressed.connect(_on_resume_pressed)
	btn_restart.pressed.connect(_on_restart_pressed)
	btn_main_menu.pressed.connect(_on_main_menu_pressed)

	if btn_world_map != null:
		btn_world_map.pressed.connect(_on_world_map_pressed)
	else:
		push_warning("PauseOverlay: Node 'BtnWorldMap' tidak ditemukan! Cek nama node di pause_overlay.tscn.")


func open_pause() -> void:
	_sync_audio_ui()
	visible = true
	_set_game_paused(true)
	_animate_popup()


func close_pause() -> void:
	visible = false
	_set_game_paused(false)


func _set_game_paused(paused: bool) -> void:
	if GameManager.has_method("set_paused"):
		GameManager.set_paused(paused)
	else:
		get_tree().paused = paused


func _sync_audio_ui() -> void:
	var muted: bool = AudioServer.is_bus_mute(_master_bus)
	var db: float = AudioServer.get_bus_volume_db(_master_bus)
	var linear: float = 0.0 if muted else clampf(db_to_linear(db), 0.0, 1.0)
	if linear > 0.0:
		_last_volume = linear
	volume_slider.set_value_no_signal(linear)
	btn_mute.text = "OFF" if muted or linear <= 0.001 else "ON"


func _play_click() -> void:
	if click_sfx != null and _sfx_player != null:
		_sfx_player.stream = click_sfx
		_sfx_player.play()


func _animate_popup() -> void:
	await get_tree().process_frame
	if not is_instance_valid(panel_card):
		return
	panel_card.pivot_offset = panel_card.size * 0.5
	panel_card.scale = Vector2(0.88, 0.88)
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(panel_card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_volume_changed(val: float) -> void:
	if val <= 0.001:
		AudioServer.set_bus_mute(_master_bus, true)
		btn_mute.text = "OFF"
	else:
		_last_volume = val
		AudioServer.set_bus_mute(_master_bus, false)
		AudioServer.set_bus_volume_db(_master_bus, linear_to_db(val))
		btn_mute.text = "ON"


func _on_mute_pressed() -> void:
	_play_click()
	if AudioServer.is_bus_mute(_master_bus) or volume_slider.value <= 0.001:
		AudioServer.set_bus_mute(_master_bus, false)
		var restore: float = _last_volume if _last_volume > 0.05 else 0.8
		AudioServer.set_bus_volume_db(_master_bus, linear_to_db(restore))
		volume_slider.set_value_no_signal(restore)
		btn_mute.text = "ON"
	else:
		AudioServer.set_bus_mute(_master_bus, true)
		volume_slider.set_value_no_signal(0.0)
		btn_mute.text = "OFF"


func _on_resume_pressed() -> void:
	_play_click()
	close_pause()
	resumed.emit()


func _on_restart_pressed() -> void:
	_play_click()
	close_pause()
	restart_requested.emit()


func _on_main_menu_pressed() -> void:
	_play_click()
	close_pause()
	main_menu_requested.emit()


func _on_world_map_pressed() -> void:
	_play_click()
	close_pause()
	if world_map_requested.get_connections().size() > 0:
		world_map_requested.emit()
	else:
		for path in ["res://scenes/ui/roadmap_screen.tscn", "res://scenes/screens/roadmap_screen.tscn"]:
			if ResourceLoader.exists(path):
				get_tree().call_deferred("change_scene_to_file", path)
				return
		push_error("PauseOverlay: roadmap_screen.tscn tidak ditemukan di scenes/ui/ maupun scenes/screens/.")
