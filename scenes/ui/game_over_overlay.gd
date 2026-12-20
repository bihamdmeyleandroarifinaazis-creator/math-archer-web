extends CanvasLayer

signal retry_clicked()
signal main_menu_clicked()

@export var click_sfx: AudioStream

@onready var panel_card: PanelContainer = %PanelCard
@onready var title_label: Label = %TitleLabel
@onready var message_label: Label = %MessageLabel
@onready var btn_retry: Button = %BtnRetry
@onready var btn_main_menu: Button = %BtnMainMenu

const PESAN_PENYEMANGAT: Array[String] = [
	"Jangan menyerah! Perhatikan tepi pijakan dan coba susun strategi lagi.",
	"Hampir berhasil! Cek kembali langkah pemanah sebelum melompat.",
	"Gagal itu bagian dari belajar. Ayo coba sekali lagi, pasti bisa!"
]

var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	if get_tree().current_scene != self:
		visible = false

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx_player)

	btn_retry.pressed.connect(_on_retry_pressed)
	btn_main_menu.pressed.connect(_on_main_menu_pressed)

	if EventBus.has_signal("game_over_triggered"):
		EventBus.game_over_triggered.connect(show_game_over)
		

func _exit_tree() -> void:
	if EventBus.has_signal("game_over_triggered") and EventBus.game_over_triggered.is_connected(show_game_over):
		EventBus.game_over_triggered.disconnect(show_game_over)


func _on_retry_pressed() -> void:
	_play_click()
	visible = false
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	retry_clicked.emit()


func _on_main_menu_pressed() -> void:
	_play_click()
	visible = false
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	main_menu_clicked.emit()


func show_game_over(reason: String = "") -> void:
	title_label.text = "GAME OVER"
	var penyemangat: String = PESAN_PENYEMANGAT[randi() % PESAN_PENYEMANGAT.size()]
	if reason.strip_edges().is_empty():
		message_label.text = penyemangat
	else:
		message_label.text = "Pemanah %s.\n%s" % [reason, penyemangat]

	visible = true
	_animate_popup()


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
	tween.tween_property(panel_card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
