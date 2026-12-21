extends CanvasLayer

signal pause_requested()
signal home_requested()

@onready var pause_overlay: CanvasLayer = find_child("PauseOverlay", true, false)
@onready var game_over_overlay: CanvasLayer = find_child("GameOverOverlay", true, false)
@onready var game_win_overlay: CanvasLayer = find_child("GameWinOverlay", true, false)

@onready var question_panel: PanelContainer = $RootControl/RightPanel/MarginContainer/VBoxContainer/QuestionPanel
@onready var math_keypad: VBoxContainer = $RootControl/RightPanel/MarginContainer/VBoxContainer/MathKeypad

@onready var btn_pause: BaseButton = $RootControl/RightPanel/MarginContainer/VBoxContainer/TopBar/BtnPause
@onready var btn_home: BaseButton = $RootControl/RightPanel/MarginContainer/VBoxContainer/TopBar/BtnHome

@onready var btn_up: BaseButton = $RootControl/DPadContainer/BtnUp
@onready var btn_down: BaseButton = $RootControl/DPadContainer/BtnDown
@onready var btn_left: BaseButton = $RootControl/DPadContainer/BtnLeft
@onready var btn_right: BaseButton = $RootControl/DPadContainer/BtnRight

@export_group("Ikon Penghitung Panah")
@export var arrow_icon_texture: Texture2D
## Opsional: isi jika mau pakai file PNG abu-abu sendiri. Jika kosong, otomatis jadi abu-abu lewat shader.
@export var arrow_used_texture: Texture2D
@export var arrow_icon_size: Vector2 = Vector2(36, 36)
@export_range(0.2, 1.0, 0.05) var used_opacity: float = 0.55

var _gray_material: ShaderMaterial
var _last_shots_left: int = -1

var _hold_left: bool = false
var _hold_right: bool = false
var _hold_up: bool = false
var _hold_down: bool = false


func _ready() -> void:
	# Hubungkan MathKeypad -> QuestionPanel
	math_keypad.token_pressed.connect(question_panel.append_token)
	math_keypad.backspace_pressed.connect(question_panel.backspace)
	math_keypad.clear_pressed.connect(question_panel.clear_input)
	math_keypad.submit_pressed.connect(_on_submit_equation)
	question_panel.equation_enter_pressed.connect(_on_submit_equation)

	# Hubungkan tombol D-Pad (pakai button_down & button_up agar lancar di mouse & layar sentuh)
	_bind_dpad_button(btn_left, "left")
	_bind_dpad_button(btn_right, "right")
	_bind_dpad_button(btn_up, "up")
	_bind_dpad_button(btn_down, "down")

	# Hubungkan tombol Pause & Home
	btn_pause.focus_mode = Control.FOCUS_NONE
	btn_home.focus_mode = Control.FOCUS_NONE
	btn_pause.pressed.connect(_on_pause_pressed)
	btn_home.pressed.connect(_on_home_pressed)

	process_mode = Node.PROCESS_MODE_ALWAYS
	_bind_top_buttons()
	


func _input(event: InputEvent) -> void:
	# Lepas fokus kotak input kalau pemain klik/sentuh area bidang Kartesius di sisi kiri
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		if event.position.x < 880.0:
			question_panel.release_input_focus()


func _bind_dpad_button(btn: BaseButton, dir_name: String) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.button_down.connect(_set_dpad_state.bind(dir_name, true))
	btn.button_up.connect(_set_dpad_state.bind(dir_name, false))


func _set_dpad_state(dir_name: String, is_pressed: bool) -> void:
	match dir_name:
		"left":
			_hold_left = is_pressed
		"right":
			_hold_right = is_pressed
		"up":
			_hold_up = is_pressed
		"down":
			_hold_down = is_pressed

	var dir := Vector2.ZERO
	if _hold_left:
		dir.x -= 1.0
	if _hold_right:
		dir.x += 1.0
	if _hold_up:
		dir.y -= 1.0
	if _hold_down:
		dir.y += 1.0

	EventBus.dpad_direction_changed.emit(dir)


func _on_submit_equation(_ignored_text: String = "") -> void:
	var teks_rumus: String = question_panel.get_equation_text()
	if teks_rumus.is_empty():
		question_panel.show_error("Masukkan persamaan dulu sebelum menembak!")
		return

	question_panel.clear_error()
	question_panel.release_input_focus()
	EventBus.equation_submitted.emit(teks_rumus)
	
	
func set_level_question(title_text: String, question_text: String, placeholder_text: String = "") -> void:
	var q_panel := find_child("QuestionPanel", true, false)
	if q_panel != null and q_panel.has_method("set_question_content"):
		q_panel.set_question_content(title_text, question_text, placeholder_text)

	
func _bind_top_buttons() -> void:
	for pause_name in ["BtnPause", "PauseButton", "PauseBtn", "ButtonPause"]:
		var btn := find_child(pause_name, true, false) as BaseButton
		if btn != null:
			if not btn.pressed.is_connected(_on_pause_pressed):
				btn.pressed.connect(_on_pause_pressed)
			break

	for home_name in ["BtnHome", "HomeButton", "BtnMenu", "MenuButton", "BtnMainMenu"]:
		var btn := find_child(home_name, true, false) as BaseButton
		if btn != null:
			if not btn.pressed.is_connected(_on_home_pressed):
				btn.pressed.connect(_on_home_pressed)
			break


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_on_pause_pressed()


func _on_pause_pressed() -> void:
	if (game_over_overlay != null and game_over_overlay.visible) or (game_win_overlay != null and game_win_overlay.visible):
		return
	pause_requested.emit()
	if pause_overlay == null:
		push_warning("GameHUD: Node PauseOverlay belum dimasukkan ke dalam game_hud.tscn!")
		return
	if pause_overlay.visible:
		pause_overlay.close_pause()
	else:
		pause_overlay.open_pause()


func _on_home_pressed() -> void:
	if pause_overlay != null and pause_overlay.visible:
		pause_overlay.close_pause()
	home_requested.emit()
	
func set_shots_left(current: int, max_val: int) -> void:
	var container := find_child("ShotsContainer", true, false) as BoxContainer
	if container != null and arrow_icon_texture != null:
		# Buat ulang ikon kalau jumlah maksimal panah berubah (misal level 3 vs 5 panah)
		if container.get_child_count() != max_val:
			for child in container.get_children():
				container.remove_child(child)
				child.queue_free()

			for i in range(max_val):
				var icon := TextureRect.new()
				icon.texture = arrow_icon_texture
				icon.custom_minimum_size = arrow_icon_size
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				icon.pivot_offset = arrow_icon_size * 0.5
				container.add_child(icon)

		var icons := container.get_children()
		for i in range(icons.size()):
			var icon := icons[i] as TextureRect
			if icon == null:
				continue

			var is_available: bool = i < current
			if is_available:
				icon.texture = arrow_icon_texture
				icon.material = null
				icon.modulate = Color.WHITE
			else:
				if arrow_used_texture != null:
					icon.texture = arrow_used_texture
					icon.material = null
					icon.modulate = Color(1.0, 1.0, 1.0, used_opacity)
				else:
					icon.texture = arrow_icon_texture
					icon.material = _get_grayscale_material()
					icon.modulate = Color.WHITE

				# Efek memantul kecil khusus panah yang baru saja terpakai
				if _last_shots_left > current and i >= current and i < _last_shots_left:
					_animate_icon_used(icon)

		_last_shots_left = current

	# Tetap jalan kalau ShotsLabel masih ada di scene
	var lbl := find_child("ShotsLabel", true, false) as Label
	if lbl != null:
		lbl.text = "%d / %d" % [current, max_val]


func _get_grayscale_material() -> ShaderMaterial:
	if _gray_material == null:
		var sh := Shader.new()
		sh.code = """
shader_type canvas_item;
uniform float opacity : hint_range(0.0, 1.0) = 0.55;
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float gray = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(gray * 0.8), tex.a * opacity);
}
"""
		_gray_material = ShaderMaterial.new()
		_gray_material.shader = sh
	_gray_material.set_shader_parameter("opacity", used_opacity)
	return _gray_material


func _animate_icon_used(icon: TextureRect) -> void:
	icon.pivot_offset = icon.size * 0.5 if icon.size != Vector2.ZERO else arrow_icon_size * 0.5
	var tw := create_tween()
	tw.tween_property(icon, "scale", Vector2(0.72, 0.72), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(icon, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
