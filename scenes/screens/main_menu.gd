extends Control

@export_file("*.tscn") var info_scene_path: String = "res://scenes/screens/info_screen.tscn"
@export_file("*.tscn") var roadmap_scene_path: String = "res://scenes/screens/roadmap_screen.tscn"
@export_file("*.tscn") var library_scene_path: String = "res://scenes/screens/library_screen.tscn"
@export_file("*.tscn") var settings_scene_path: String = "res://scenes/screens/settings_menu.tscn"

@onready var play_button: TextureButton = $PlayButton
@onready var library_button: TextureButton = $LibraryButton
@onready var settings_button: TextureButton = $SettingsButton
@onready var info_button: TextureButton = $InfoButton
@onready var click_sound: AudioStreamPlayer = $ClickSound

var _button_tweens: Dictionary = {}
var _is_changing_scene: bool = false


func _ready() -> void:
	var buttons: Array[TextureButton] = [
		play_button,
		library_button,
		settings_button,
		info_button,
	]
	for btn in buttons:
		_set_center_pivot(btn)
		btn.mouse_entered.connect(_on_btn_hover.bind(btn))
		btn.mouse_exited.connect(_on_btn_unhover.bind(btn))
		btn.button_down.connect(_on_btn_down.bind(btn))
		btn.button_up.connect(_on_btn_up.bind(btn))

	play_button.pressed.connect(_on_btn_play_pressed)
	library_button.pressed.connect(_on_library_button_pressed)
	settings_button.pressed.connect(_on_settings_button_pressed)
	info_button.pressed.connect(_on_info_button_pressed)


	# Mulai muat World Map diam-diam di background sejak Main Menu tampil
	if ResourceLoader.exists(roadmap_scene_path):
		ResourceLoader.load_threaded_request(roadmap_scene_path)


func _on_btn_play_pressed() -> void:
	if _is_changing_scene:
		return

	_play_click_sound()

	if not ResourceLoader.exists(roadmap_scene_path):
		push_error("MainMenu: File World Map tidak ditemukan di -> " + roadmap_scene_path)
		return

	_is_changing_scene = true

	var tree := get_tree()
	if tree == null:
		_is_changing_scene = false
		return
	await tree.create_timer(0.1).timeout

	var status := ResourceLoader.load_threaded_get_status(roadmap_scene_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var packed := ResourceLoader.load_threaded_get(roadmap_scene_path) as PackedScene
		tree.paused = false
		tree.call_deferred("change_scene_to_packed", packed)
	else:
		tree.paused = false
		tree.call_deferred("change_scene_to_file", roadmap_scene_path)


func _set_center_pivot(btn: Control) -> void:
	var old_pivot := btn.pivot_offset
	var new_pivot := btn.size / 2.0
	var delta := new_pivot - old_pivot
	btn.position += btn.get_transform().basis_xform(delta) - delta
	btn.pivot_offset = new_pivot


func _on_library_button_pressed() -> void:
	_change_scene_with_click(library_scene_path, "Library")


func _on_settings_button_pressed() -> void:
	_change_scene_with_click(settings_scene_path, "Settings")
	
func _on_info_button_pressed() -> void:
	_change_scene_with_click(info_scene_path, "Info")



func _change_scene_with_click(target_path: String, scene_label: String) -> void:
	if _is_changing_scene:
		return

	_play_click_sound()

	if not ResourceLoader.exists(target_path):
		push_error("MainMenu: File %s tidak ditemukan di -> %s" % [scene_label, target_path])
		return

	_is_changing_scene = true

	var tree := get_tree()
	if tree == null:
		_is_changing_scene = false
		return
	await tree.create_timer(0.1).timeout

	tree.paused = false
	tree.call_deferred("change_scene_to_file", target_path)


func _play_click_sound() -> void:
	if click_sound.stream != null:
		click_sound.play()


func _on_btn_hover(btn: TextureButton) -> void:
	_animate_button(btn, Vector2(0.95, 0.95), Color(0.88, 0.88, 0.88))


func _on_btn_unhover(btn: TextureButton) -> void:
	_animate_button(btn, Vector2(1.0, 1.0), Color(1.0, 1.0, 1.0))


func _on_btn_down(btn: TextureButton) -> void:
	_animate_button(btn, Vector2(0.88, 0.88), Color(0.75, 0.75, 0.75))


func _on_btn_up(btn: TextureButton) -> void:
	if btn.is_hovered():
		_on_btn_hover(btn)
	else:
		_on_btn_unhover(btn)


func _animate_button(btn: TextureButton, target_scale: Vector2, target_color: Color) -> void:
	if _button_tweens.has(btn):
		var old_tween: Tween = _button_tweens[btn]
		if old_tween and old_tween.is_valid():
			old_tween.kill()

	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(btn, "scale", target_scale, 0.08)
	tween.tween_property(btn, "modulate", target_color, 0.08)
	_button_tweens[btn] = tween
