extends CanvasLayer

signal pause_requested()
signal home_requested()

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


func _on_pause_pressed() -> void:
	pause_requested.emit()
	GameManager.set_paused(not get_tree().paused)


func _on_home_pressed() -> void:
	home_requested.emit()
	GameManager.go_to_main_menu()
	
	
