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
