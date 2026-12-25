extends CanvasLayer

signal dialogue_finished()

@export_group("Potret Default (Jika JSON Tidak Menyebut Path)")
@export var default_left_portrait: Texture2D
@export var default_right_portrait: Texture2D

@export_group("Pengaturan Ketik & Auto")
@export_range(0.01, 0.08, 0.005) var char_delay: float = 0.025
@export_range(0.8, 4.0, 0.2) var auto_wait_seconds: float = 1.8
@export var start_with_auto: bool = true
@export var click_sfx: AudioStream

@onready var left_portrait: TextureRect = %LeftPortrait
@onready var right_portrait: TextureRect = %RightPortrait
@onready var speaker_label: Label = %SpeakerLabel
@onready var dialogue_text: RichTextLabel = %DialogueText
@onready var btn_next: Button = %BtnNext
@onready var btn_auto: Button = %BtnAuto
@onready var btn_skip: Button = %BtnSkip

var _lines: Array = []
var _index: int = 0
var _is_typing: bool = false
var _auto_play: bool = true
var _line_token: int = 0
var _type_tween: Tween
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_auto_play = start_with_auto

	if get_tree().current_scene != self:
		visible = false

	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	btn_next.pressed.connect(_on_next_pressed)
	btn_auto.pressed.connect(_on_auto_pressed)
	btn_skip.pressed.connect(_on_skip_pressed)
	_update_auto_button()


func play_dialogue(lines: Array) -> void:
	if lines.is_empty():
		dialogue_finished.emit()
		return

	_lines = lines
	_index = 0

	var fallback_left := _resolve_portrait_texture("res://assets/sprites/characters/archer_normal.png", default_left_portrait)
	var fallback_right := _resolve_portrait_texture("res://assets/sprites/characters/guardian_normal.png", default_right_portrait)

	left_portrait.texture = default_left_portrait if default_left_portrait != null else fallback_left
	right_portrait.texture = default_right_portrait if default_right_portrait != null else fallback_right
	left_portrait.visible = left_portrait.texture != null
	right_portrait.visible = right_portrait.texture != null
	left_portrait.self_modulate = Color.WHITE
	right_portrait.self_modulate = Color.WHITE

	visible = true
	call_deferred("_ensure_right_portrait_on_screen")
	_show_current_line()


func _ensure_right_portrait_on_screen() -> void:
	if right_portrait == null or left_portrait == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	var r_rect: Rect2 = right_portrait.get_global_rect()
	var keluar_layar: bool = (
		r_rect.size.x < 20.0
		or r_rect.size.y < 20.0
		or r_rect.position.x >= vp_size.x - 10.0
		or r_rect.end.x <= 10.0
		or r_rect.position.y >= vp_size.y - 10.0
		or r_rect.end.y <= 10.0
	)
	if keluar_layar:
		var l_rect: Rect2 = left_portrait.get_global_rect()
		if l_rect.size.x >= 20.0 and l_rect.size.y >= 20.0:
			right_portrait.set_anchors_preset(Control.PRESET_TOP_LEFT)
			right_portrait.size = l_rect.size
			right_portrait.global_position = Vector2(vp_size.x - l_rect.position.x - l_rect.size.x, l_rect.position.y)


func _show_current_line() -> void:
	_line_token += 1
	var my_token: int = _line_token

	var item: Dictionary = _lines[_index]
	var speaker: String = str(item.get("speaker", "Narator"))
	var side: String = str(item.get("side", "left")).to_lower()
	var portrait_path: String = str(item.get("portrait", ""))
	var text_str: String = str(item.get("text", ""))

	speaker_label.text = speaker
	_update_portraits(side, portrait_path)

	dialogue_text.text = text_str
	dialogue_text.visible_ratio = 0.0
	_is_typing = true
	btn_next.text = "SELESAI" if _index == _lines.size() - 1 else "LANJUT >"

	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()

	var duration: float = maxf(0.25, float(text_str.length()) * char_delay)
	_type_tween = create_tween()
	_type_tween.tween_property(dialogue_text, "visible_ratio", 1.0, duration)
	_type_tween.finished.connect(func():
		if my_token != _line_token:
			return
		_is_typing = false
		if _auto_play and visible:
			_schedule_auto_next(my_token)
	)


func _schedule_auto_next(token: int) -> void:
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(auto_wait_seconds).timeout
	if token == _line_token and _auto_play and visible and not _is_typing:
		_advance()


func _resolve_portrait_texture(portrait_path: String, fallback_tex: Texture2D) -> Texture2D:
	if not portrait_path.is_empty():
		if ResourceLoader.exists(portrait_path):
			return load(portrait_path) as Texture2D

		var file_name: String = portrait_path.get_file()
		for path in [
			"res://assets/sprites/characters/" + file_name,
			"res://assets/sprites/" + file_name
		]:
			if ResourceLoader.exists(path):
				return load(path) as Texture2D

	return fallback_tex


func _update_portraits(side: String, portrait_path: String) -> void:
	var active_color := Color.WHITE
	var dim_color := Color(0.55, 0.55, 0.55, 0.92)

	if side == "left":
		var loaded_tex := _resolve_portrait_texture(portrait_path, left_portrait.texture)
		if loaded_tex != null:
			left_portrait.texture = loaded_tex
		left_portrait.visible = left_portrait.texture != null
		left_portrait.modulate = active_color
		right_portrait.modulate = dim_color
		_bounce_portrait(left_portrait)
	elif side == "right":
		var loaded_tex := _resolve_portrait_texture(portrait_path, right_portrait.texture)
		if loaded_tex != null:
			right_portrait.texture = loaded_tex
		right_portrait.visible = right_portrait.texture != null
		right_portrait.modulate = active_color
		left_portrait.modulate = dim_color
		_bounce_portrait(right_portrait)
	else:
		left_portrait.modulate = dim_color
		right_portrait.modulate = dim_color


func _bounce_portrait(rect: TextureRect) -> void:
	if not rect.visible:
		return
	rect.pivot_offset = rect.size * 0.5
	var tw := create_tween()
	tw.tween_property(rect, "scale", Vector2(1.04, 1.04), 0.08)
	tw.tween_property(rect, "scale", Vector2.ONE, 0.1)


func _on_next_pressed() -> void:
	_play_click()
	if _is_typing:
		if _type_tween != null and _type_tween.is_valid():
			_type_tween.kill()
		dialogue_text.visible_ratio = 1.0
		_is_typing = false
		if _auto_play:
			_schedule_auto_next(_line_token)
		return
	_advance()


func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		_finish_dialogue()
	else:
		_show_current_line()


func _on_auto_pressed() -> void:
	_play_click()
	_auto_play = not _auto_play
	_update_auto_button()
	if _auto_play and not _is_typing and visible:
		_schedule_auto_next(_line_token)


func _update_auto_button() -> void:
	btn_auto.text = "AUTO: ON" if _auto_play else "AUTO: OFF"


func _on_skip_pressed() -> void:
	_play_click()
	_finish_dialogue()


func _finish_dialogue() -> void:
	_line_token += 1
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	visible = false
	dialogue_finished.emit()


func _play_click() -> void:
	if click_sfx != null and _sfx_player != null:
		_sfx_player.stream = click_sfx
		_sfx_player.play()
