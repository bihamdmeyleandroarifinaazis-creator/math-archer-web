extends PanelContainer

signal equation_enter_pressed(equation_text: String)

@onready var title_label: Label = $MarginContainer/VBoxContainer/TitleLabel
@onready var question_label: Label = $MarginContainer/VBoxContainer/ScrollContainer/QuestionLabel
@onready var equation_input: LineEdit = $MarginContainer/VBoxContainer/EquationInput
@onready var error_label: Label = $MarginContainer/VBoxContainer/ErrorLabel


func _ready() -> void:
	error_label.text = ""
	equation_input.text_submitted.connect(_on_text_submitted)

	# Langsung tersambung ke EventBus agar otomatis update saat level berubah atau rumus salah
	EventBus.level_loaded.connect(_on_level_loaded)
	EventBus.equation_error.connect(show_error)


func set_question(title_text: String, question_text: String) -> void:
	title_label.text = title_text
	question_label.text = question_text
	clear_input()
	clear_error()


func append_token(token: String) -> void:
	equation_input.text += token
	clear_error()


func backspace() -> void:
	var txt: String = equation_input.text
	if txt.length() > 0:
		equation_input.text = txt.substr(0, txt.length() - 1)
	clear_error()


func clear_input() -> void:
	equation_input.text = ""
	clear_error()


func get_equation_text() -> String:
	return equation_input.text.strip_edges()


func show_error(message: String) -> void:
	error_label.text = message


func clear_error() -> void:
	error_label.text = ""


func release_input_focus() -> void:
	if equation_input.has_focus():
		equation_input.release_focus()


func has_input_focus() -> bool:
	return equation_input.has_focus()


func _on_text_submitted(new_text: String) -> void:
	release_input_focus()
	equation_enter_pressed.emit(new_text.strip_edges())


func _on_level_loaded(level_data: Dictionary) -> void:
	var judul: String = str(level_data.get("title", "Soal"))
	var teks_soal: String = str(level_data.get("question", "Masukkan persamaan yang tepat!"))
	set_question(judul, teks_soal)
	
func set_question_content(title_text: String, question_text: String, placeholder_text: String = "") -> void:
	if title_label != null and not title_text.is_empty():
		title_label.text = title_text

	if question_label != null and not question_text.is_empty():
		question_label.text = question_text

	if equation_input != null and not placeholder_text.is_empty():
		equation_input.placeholder_text = placeholder_text

	# Pastikan teks error placeholder ("erorrroro") bersih saat level baru mulai
	if error_label != null:
		error_label.text = ""
