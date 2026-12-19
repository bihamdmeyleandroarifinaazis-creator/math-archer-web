@tool
extends EditorScript


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/ui"))
	_build_pause_overlay()
	_build_game_over_overlay()
	_build_game_win_overlay()
	EditorInterface.get_resource_filesystem().scan()
	print("SELESAI! 3 scene overlay + seluruh child node sudah dibuat di res://scenes/ui/")


func _add(parent: Node, node: Node, node_name: String, root: Node, unique: bool = false) -> Node:
	node.name = node_name
	parent.add_child(node)
	node.owner = root
	if unique:
		node.unique_name_in_owner = true
	return node


func _make_full_rect(ctrl: Control) -> void:
	ctrl.anchor_left = 0.0
	ctrl.anchor_top = 0.0
	ctrl.anchor_right = 1.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0


func _create_base_shell(root_name: String, script_path: String, panel_size: Vector2) -> Dictionary:
	var root := CanvasLayer.new()
	root.name = root_name
	root.layer = 20
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(script_path):
		root.set_script(load(script_path))

	var dim := ColorRect.new()
	_make_full_rect(dim)
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_add(root, dim, "DimBackground", root)

	var center := CenterContainer.new()
	_make_full_rect(center)
	_add(dim, center, "CenterContainer", root)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = panel_size
	_add(center, panel, "PanelCard", root, true)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 34)
	_add(panel, margin, "MarginContainer", root)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	_add(margin, vbox, "VBoxContainer", root)

	return {"root": root, "vbox": vbox}


func _make_icon_slot(vbox: VBoxContainer, icon_name: String, min_sz: Vector2, root: Node) -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = min_sz
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_add(vbox, icon, icon_name, root)
	return icon


func _make_button(parent: Node, btn_name: String, txt: String, min_sz: Vector2, root: Node) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	_add(parent, btn, btn_name, root, true)
	return btn


func _save_scene(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		ResourceSaver.save(packed, path)
		print("Tersimpan: ", path)
	else:
		push_error("Gagal menyimpan %s (error %d)" % [path, err])
	root.free()


func _build_pause_overlay() -> void:
	var shell := _create_base_shell("PauseOverlay", "res://scenes/ui/pause_overlay.gd", Vector2(440, 420))
	var root: CanvasLayer = shell["root"]
	var vbox: VBoxContainer = shell["vbox"]

	_make_icon_slot(vbox, "BadgeIcon", Vector2(80, 80), root)

	var title := Label.new()
	title.text = "PERMAINAN DIJEDA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add(vbox, title, "TitleLabel", root, true)

	var sound_row := HBoxContainer.new()
	sound_row.add_theme_constant_override("separation", 10)
	_add(vbox, sound_row, "SoundRow", root)

	var sound_lbl := Label.new()
	sound_lbl.text = "Suara"
	_add(sound_row, sound_lbl, "SoundLabel", root)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	_add(sound_row, slider, "VolumeSlider", root, true)

	_make_button(sound_row, "BtnMute", "ON", Vector2(60, 34), root)
	_make_button(vbox, "BtnResume", "LANJUT", Vector2(0, 48), root)
	_make_button(vbox, "BtnRestart", "ULANGI LEVEL", Vector2(0, 46), root)
	_make_button(vbox, "BtnMainMenu", "MAIN MENU", Vector2(0, 46), root)

	_save_scene(root, "res://scenes/ui/pause_overlay.tscn")


func _build_game_over_overlay() -> void:
	var shell := _create_base_shell("GameOverOverlay", "res://scenes/ui/game_over_overlay.gd", Vector2(440, 380))
	var root: CanvasLayer = shell["root"]
	var vbox: VBoxContainer = shell["vbox"]

	_make_icon_slot(vbox, "GameOverIcon", Vector2(100, 100), root)

	var title := Label.new()
	title.text = "GAME OVER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add(vbox, title, "TitleLabel", root, true)

	var msg := Label.new()
	msg.text = "Jangan menyerah! Ayo coba sekali lagi."
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(10, 0)
	_add(vbox, msg, "MessageLabel", root, true)

	_make_button(vbox, "BtnRetry", "COBA LAGI", Vector2(0, 48), root)
	_make_button(vbox, "BtnMainMenu", "MAIN MENU", Vector2(0, 46), root)

	_save_scene(root, "res://scenes/ui/game_over_overlay.tscn")


func _build_game_win_overlay() -> void:
	var shell := _create_base_shell("GameWinOverlay", "res://scenes/ui/game_win_overlay.gd", Vector2(440, 420))
	var root: CanvasLayer = shell["root"]
	var vbox: VBoxContainer = shell["vbox"]

	_make_icon_slot(vbox, "WinIcon", Vector2(100, 100), root)

	var title := Label.new()
	title.text = "GAME WIN!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add(vbox, title, "TitleLabel", root, true)

	var msg := Label.new()
	msg.text = "Tepat sasaran! Persamaanmu berhasil mengenai target."
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(10, 0)
	_add(vbox, msg, "MessageLabel", root, true)

	_make_button(vbox, "BtnNextLevel", "LEVEL BERIKUTNYA", Vector2(0, 48), root)
	_make_button(vbox, "BtnReplay", "ULANGI LEVEL", Vector2(0, 44), root)
	_make_button(vbox, "BtnMainMenu", "MAIN MENU", Vector2(0, 44), root)

	_save_scene(root, "res://scenes/ui/game_win_overlay.tscn")
