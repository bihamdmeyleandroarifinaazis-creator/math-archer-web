extends Control

@onready var play_button: TextureButton = $PlayButton
@onready var library_button: TextureButton = $LibraryButton
@onready var settings_button: TextureButton = $SettingsButton
@onready var click_sound: AudioStreamPlayer = $ClickSound

var _button_tweens: Dictionary = {}


func _ready() -> void:
	var buttons: Array[TextureButton] = [
		play_button,
		library_button,
		settings_button,
	]
	for btn in buttons:
		btn.mouse_entered.connect(_on_btn_hover.bind(btn))
		btn.mouse_exited.connect(_on_btn_unhover.bind(btn))
		btn.button_down.connect(_on_btn_down.bind(btn))
		btn.button_up.connect(_on_btn_up.bind(btn))

	play_button.pressed.connect(_on_play_button_pressed)
	library_button.pressed.connect(_on_library_button_pressed)
	settings_button.pressed.connect(_on_settings_button_pressed)


func _on_play_button_pressed() -> void:
	_play_click_sound()
	# Aktifkan nanti saat scene level sudah siap:
	# await click_sound.finished
	# get_tree().change_scene_to_file("res://scenes/levels/level_01.tscn")


func _on_library_button_pressed() -> void:
	_play_click_sound()
	# Aktifkan nanti saat library_screen sudah siap:
	# await click_sound.finished
	# get_tree().change_scene_to_file("res://scenes/screens/library_screen.tscn")


func _on_settings_button_pressed() -> void:
	_play_click_sound()
	# Aktifkan nanti saat settings_menu sudah siap:
	# await click_sound.finished
	# get_tree().change_scene_to_file("res://scenes/screens/settings_menu.tscn")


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
	btn.pivot_offset = btn.size / 2.0

	if _button_tweens.has(btn):
		var old_tween: Tween = _button_tweens[btn]
		if old_tween and old_tween.is_valid():
			old_tween.kill()

	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(btn, "scale", target_scale, 0.08)
	tween.tween_property(btn, "modulate", target_color, 0.08)
	_button_tweens[btn] = tween
