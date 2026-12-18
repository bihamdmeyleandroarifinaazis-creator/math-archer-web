extends VBoxContainer

signal token_pressed(token: String)
signal backspace_pressed()
signal clear_pressed()
signal submit_pressed()

@onready var keys_grid: GridContainer = $KeysGrid
@onready var btn_equal: Button = $BottomRow/BtnEqual
@onready var btn_tembak: Button = $BottomRow/BtnTembak


func _ready() -> void:
	for child in keys_grid.get_children():
		if child is Button:
			var btn := child as Button
			btn.focus_mode = Control.FOCUS_NONE
			btn.pressed.connect(_on_grid_button_pressed.bind(btn))

	btn_equal.focus_mode = Control.FOCUS_NONE
	btn_equal.pressed.connect(func(): token_pressed.emit("="))

	btn_tembak.focus_mode = Control.FOCUS_NONE
	btn_tembak.pressed.connect(func(): submit_pressed.emit())


func _on_grid_button_pressed(btn: Button) -> void:
	var label: String = btn.text.strip_edges()
	if btn.name == "BtnDel" or label == "DEL" or label == "⌫":
		backspace_pressed.emit()
	elif btn.name == "BtnClear" or label == "C":
		clear_pressed.emit()
	else:
		token_pressed.emit(label)
