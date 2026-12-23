extends Control

@export_file("*.tscn") var main_menu_scene: String = "res://scenes/screens/main_menu.tscn"
@export var click_sound: AudioStream

@onready var background: ColorRect = $Background
@onready var main_margin: MarginContainer = $MainMargin
@onready var root_vbox: VBoxContainer = $MainMargin/RootVBox
@onready var header: HBoxContainer = $MainMargin/RootVBox/Header
@onready var title_label: Label = $MainMargin/RootVBox/Header/TitleLabel
@onready var back_button: Button = $MainMargin/RootVBox/Header/BackButton

@onready var wood_panel: PanelContainer = $MainMargin/RootVBox/CenterArea/WoodPanel
@onready var paper_panel: PanelContainer = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel
@onready var card_vbox: VBoxContainer = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox
@onready var card_title: Label = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/CardTitle
@onready var top_divider: ColorRect = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/TopDivider
@onready var bottom_divider: ColorRect = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/BottomDivider

@onready var bgm_row: VBoxContainer = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/BgmRow
@onready var bgm_label: Label = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/BgmRow/BgmHeader/BgmLabel
@onready var bgm_value_label: Label = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/BgmRow/BgmHeader/BgmValue
@onready var bgm_slider: HSlider = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/BgmRow/BgmSlider

@onready var sfx_row: VBoxContainer = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/SfxRow
@onready var sfx_label: Label = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/SfxRow/SfxHeader/SfxLabel
@onready var sfx_value_label: Label = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/SfxRow/SfxHeader/SfxValue
@onready var sfx_slider: HSlider = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/SfxRow/SfxSlider

@onready var mute_label: Label = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/MuteRow/MuteLabel
@onready var mute_button: Button = $MainMargin/RootVBox/CenterArea/WoodPanel/PaperPanel/CardVBox/MuteRow/MuteButton

const SETTINGS_PATH := "user://audio_settings.cfg"
const DEFAULT_BGM_VOLUME := 80.0
const DEFAULT_SFX_VOLUME := 100.0

var _font_title: Font
var _font_bold: Font
var _click_player: AudioStreamPlayer
var _back_tween: Tween
var _is_leaving: bool = false
var _is_loading: bool = false
var _dirty: bool = false


func _ready() -> void:
	_font_title = _load_font([
		"res://assets/fonts/NewAmsterdam-Regular.ttf",
		"res://assets/fonts/NewAmsterdam - Regular.ttf",
		"res://assets/fonts/Skranji-Bold.ttf",
		"res://assets/fonts/Skranji - Bold.ttf",
	])
	_font_bold = _load_font([
		"res://assets/fonts/Poppins-Bold.ttf",
		"res://assets/fonts/Poppins - Bold.ttf",
	])

	_setup_audio_player()
	_apply_theme()

	background.draw.connect(_draw_forest_bg)
	wood_panel.draw.connect(_draw_wood_panel_decor)

	back_button.pressed.connect(_on_back_pressed)
	back_button.mouse_entered.connect(_on_back_hover.bind(true))
	back_button.mouse_exited.connect(_on_back_hover.bind(false))
	back_button.resized.connect(_update_back_pivot)
	call_deferred("_update_back_pivot")

	mute_button.toggle_mode = true
	bgm_slider.value_changed.connect(_on_bgm_value_changed)
	bgm_slider.drag_ended.connect(_on_slider_drag_ended.bind(false))
	sfx_slider.value_changed.connect(_on_sfx_value_changed)
	sfx_slider.drag_ended.connect(_on_slider_drag_ended.bind(true))
	mute_button.toggled.connect(_on_mute_toggled)

	if AudioServer.get_bus_index("BGM") == -1:
		push_warning("Audio bus 'BGM' belum dibuat di tab Audio.")
	if AudioServer.get_bus_index("SFX") == -1:
		push_warning("Audio bus 'SFX' belum dibuat di tab Audio.")

	_load_and_apply_settings()


func _exit_tree() -> void:
	if _dirty:
		_save_settings()


func _load_font(paths: Array[String]) -> Font:
	for p in paths:
		if ResourceLoader.exists(p):
			var loaded := load(p)
			if loaded is Font:
				return loaded
	return ThemeDB.fallback_font


func _setup_audio_player() -> void:
	if click_sound == null:
		return
	_click_player = AudioStreamPlayer.new()
	_click_player.stream = click_sound
	_click_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(_click_player)


func _play_click() -> void:
	if _click_player != null and _click_player.stream != null:
		_click_player.play()


func _apply_theme() -> void:
	background.color = Color("152c18")

	main_margin.add_theme_constant_override("margin_left", 48)
	main_margin.add_theme_constant_override("margin_right", 48)
	main_margin.add_theme_constant_override("margin_top", 24)
	main_margin.add_theme_constant_override("margin_bottom", 28)

	root_vbox.add_theme_constant_override("separation", 16)
	header.custom_minimum_size = Vector2(0, 96)

	title_label.add_theme_font_override("font", _font_title)
	title_label.add_theme_font_size_override("font_size", 48)
	title_label.add_theme_color_override("font_color", Color("f7f3e3"))
	title_label.add_theme_color_override("font_outline_color", Color("1f1508"))
	title_label.add_theme_constant_override("outline_size", 6)

	wood_panel.custom_minimum_size = Vector2(580, 0)
	var wood_sb := StyleBoxFlat.new()
	wood_sb.bg_color = Color("58361c")
	wood_sb.border_color = Color("2e1b0e")
	wood_sb.set_border_width_all(10)
	wood_sb.set_corner_radius_all(14)
	wood_sb.content_margin_left = 20
	wood_sb.content_margin_right = 20
	wood_sb.content_margin_top = 20
	wood_sb.content_margin_bottom = 20
	wood_panel.add_theme_stylebox_override("panel", wood_sb)

	var paper_sb := StyleBoxFlat.new()
	paper_sb.bg_color = Color("f5ebd1")
	paper_sb.border_color = Color("dccba5")
	paper_sb.set_border_width_all(3)
	paper_sb.set_corner_radius_all(8)
	paper_sb.content_margin_left = 30
	paper_sb.content_margin_right = 30
	paper_sb.content_margin_top = 26
	paper_sb.content_margin_bottom = 28
	paper_panel.add_theme_stylebox_override("panel", paper_sb)

	card_vbox.add_theme_constant_override("separation", 18)
	bgm_row.add_theme_constant_override("separation", 6)
	sfx_row.add_theme_constant_override("separation", 6)

	card_title.add_theme_font_override("font", _font_bold)
	card_title.add_theme_font_size_override("font_size", 24)
	card_title.add_theme_color_override("font_color", Color("2e5c31"))

	for div in [top_divider, bottom_divider]:
		div.custom_minimum_size = Vector2(0, 2)
		div.color = Color("dccba5")
		div.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for lbl in [bgm_label, sfx_label, mute_label]:
		lbl.add_theme_font_override("font", _font_bold)
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color("2d2a22"))

	for val_lbl in [bgm_value_label, sfx_value_label]:
		val_lbl.custom_minimum_size = Vector2(60, 0)
		val_lbl.add_theme_font_override("font", _font_bold)
		val_lbl.add_theme_font_size_override("font_size", 18)
		val_lbl.add_theme_color_override("font_color", Color("2e5c31"))

	_style_slider(bgm_slider)
	_style_slider(sfx_slider)

	mute_button.custom_minimum_size = Vector2(150, 44)
	mute_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mute_button.add_theme_font_override("font", _font_bold)
	mute_button.add_theme_font_size_override("font_size", 16)


func _style_slider(slider: HSlider) -> void:
	slider.custom_minimum_size = Vector2(0, 32)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0

	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = Color("dccba5")
	track_sb.border_color = Color("b69d6d")
	track_sb.set_border_width_all(1)
	track_sb.set_corner_radius_all(7)
	track_sb.content_margin_top = 6
	track_sb.content_margin_bottom = 6
	slider.add_theme_stylebox_override("slider", track_sb)

	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("6b7f32")
	fill_sb.set_corner_radius_all(7)
	fill_sb.content_margin_top = 6
	fill_sb.content_margin_bottom = 6
	slider.add_theme_stylebox_override("grabber_area", fill_sb)

	var fill_hover_sb := fill_sb.duplicate() as StyleBoxFlat
	fill_hover_sb.bg_color = Color("7b923b")
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hover_sb)

	var knob_normal := _make_grabber_texture(Color("f4d06f"), Color("58361c"), 26)
	var knob_hover := _make_grabber_texture(Color("ffe38f"), Color("2e1b0e"), 28)
	slider.add_theme_icon_override("grabber", knob_normal)
	slider.add_theme_icon_override("grabber_highlight", knob_hover)


func _make_grabber_texture(fill_color: Color, border_color: Color, diameter: int) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.66, 0.72, 0.88, 0.96, 1.0])
	grad.colors = PackedColorArray([
		fill_color,
		fill_color,
		border_color,
		border_color,
		Color(border_color.r, border_color.g, border_color.b, 0.0),
		Color(border_color.r, border_color.g, border_color.b, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = diameter
	tex.height = diameter
	return tex


func _refresh_mute_button_visual(is_muted: bool) -> void:
	var normal_sb := StyleBoxFlat.new()
	normal_sb.set_corner_radius_all(10)
	normal_sb.border_width_left = 2
	normal_sb.border_width_top = 2
	normal_sb.border_width_right = 2
	normal_sb.border_width_bottom = 4

	var hover_sb := normal_sb.duplicate() as StyleBoxFlat
	var pressed_sb := normal_sb.duplicate() as StyleBoxFlat
	pressed_sb.border_width_bottom = 2

	if is_muted:
		mute_button.text = "SENYAP"
		normal_sb.bg_color = Color("9b342a")
		normal_sb.border_color = Color("5a1b15")
		hover_sb.bg_color = Color("b23d32")
		hover_sb.border_color = Color("5a1b15")
		pressed_sb.bg_color = Color("7c2820")
		pressed_sb.border_color = Color("5a1b15")
	else:
		mute_button.text = "AKTIF"
		normal_sb.bg_color = Color("4f772d")
		normal_sb.border_color = Color("243b13")
		hover_sb.bg_color = Color("5f8e36")
		hover_sb.border_color = Color("243b13")
		pressed_sb.bg_color = Color("3f6123")
		pressed_sb.border_color = Color("243b13")

	mute_button.add_theme_stylebox_override("normal", normal_sb)
	mute_button.add_theme_stylebox_override("hover", hover_sb)
	mute_button.add_theme_stylebox_override("pressed", pressed_sb)
	mute_button.add_theme_stylebox_override("hover_pressed", hover_sb)
	mute_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	mute_button.add_theme_color_override("font_color", Color("ffffff"))
	mute_button.add_theme_color_override("font_hover_color", Color("ffffff"))
	mute_button.add_theme_color_override("font_pressed_color", Color("fff3d6"))

	var row_mod := Color(1, 1, 1, 0.55) if is_muted else Color(1, 1, 1, 1.0)
	bgm_row.modulate = row_mod
	sfx_row.modulate = row_mod


func _set_bus_volume_percent(bus_name: String, percent: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(percent, 0.0, 100.0)
	if clamped <= 0.01:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped / 100.0))


func _set_master_mute(is_muted: bool) -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, is_muted)


func _load_and_apply_settings() -> void:
	_is_loading = true
	var bgm_vol := DEFAULT_BGM_VOLUME
	var sfx_vol := DEFAULT_SFX_VOLUME
	var is_muted := false

	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		bgm_vol = clampf(float(cfg.get_value("audio", "bgm_volume", DEFAULT_BGM_VOLUME)), 0.0, 100.0)
		sfx_vol = clampf(float(cfg.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 100.0)
		is_muted = bool(cfg.get_value("audio", "muted", false))

	bgm_slider.set_value_no_signal(bgm_vol)
	sfx_slider.set_value_no_signal(sfx_vol)
	mute_button.set_pressed_no_signal(is_muted)

	bgm_value_label.text = "%d%%" % int(round(bgm_vol))
	sfx_value_label.text = "%d%%" % int(round(sfx_vol))

	_set_bus_volume_percent("BGM", bgm_vol)
	_set_bus_volume_percent("SFX", sfx_vol)
	_set_master_mute(is_muted)
	_refresh_mute_button_visual(is_muted)
	_is_loading = false


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "bgm_volume", bgm_slider.value)
	cfg.set_value("audio", "sfx_volume", sfx_slider.value)
	cfg.set_value("audio", "muted", mute_button.button_pressed)
	var err := cfg.save(SETTINGS_PATH)
	if err == OK:
		_dirty = false


func _on_bgm_value_changed(val: float) -> void:
	bgm_value_label.text = "%d%%" % int(round(val))
	_set_bus_volume_percent("BGM", val)
	if not _is_loading:
		_dirty = true


func _on_sfx_value_changed(val: float) -> void:
	sfx_value_label.text = "%d%%" % int(round(val))
	_set_bus_volume_percent("SFX", val)
	if not _is_loading:
		_dirty = true


func _on_slider_drag_ended(_value_changed: bool, play_preview: bool) -> void:
	_save_settings()
	if play_preview and not mute_button.button_pressed and sfx_slider.value > 0.0:
		_play_click()


func _on_mute_toggled(is_muted: bool) -> void:
	_set_master_mute(is_muted)
	_refresh_mute_button_visual(is_muted)
	_save_settings()
	if not is_muted:
		_play_click()


func _update_back_pivot() -> void:
	back_button.pivot_offset = back_button.size * 0.5


func _on_back_hover(hovered: bool) -> void:
	if _is_leaving:
		return
	if _back_tween != null:
		_back_tween.kill()
	_update_back_pivot()
	var target_scale := Vector2(1.06, 1.06) if hovered else Vector2.ONE
	_back_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_back_tween.tween_property(back_button, "scale", target_scale, 0.12)


func _on_back_pressed() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	back_button.disabled = true
	if _dirty:
		_save_settings()
	_play_click()
	await get_tree().create_timer(0.12).timeout
	if ResourceLoader.exists(main_menu_scene):
		get_tree().change_scene_to_file(main_menu_scene)
	else:
		push_error("Scene main menu tidak ditemukan di: " + main_menu_scene)
		_is_leaving = false
		back_button.disabled = false


func _draw_forest_bg() -> void:
	var w := background.size.x
	var h := background.size.y
	if w <= 0.0 or h <= 0.0:
		return

	var far_hill := PackedVector2Array([
		Vector2(0, h),
		Vector2(0, h * 0.24),
		Vector2(w * 0.18, h * 0.13),
		Vector2(w * 0.36, h * 0.22),
		Vector2(w * 0.58, h * 0.11),
		Vector2(w * 0.80, h * 0.20),
		Vector2(w, h * 0.12),
		Vector2(w, h),
	])
	background.draw_colored_polygon(far_hill, Color("1c3820"))

	var mid_hill := PackedVector2Array([
		Vector2(0, h),
		Vector2(0, h * 0.42),
		Vector2(w * 0.24, h * 0.30),
		Vector2(w * 0.48, h * 0.40),
		Vector2(w * 0.74, h * 0.28),
		Vector2(w, h * 0.38),
		Vector2(w, h),
	])
	background.draw_colored_polygon(mid_hill, Color("172f1b"))

	background.draw_circle(Vector2(w * 0.04, h * 0.02), w * 0.09, Color("1f3f23", 0.55))
	background.draw_circle(Vector2(w * 0.96, h * 0.03), w * 0.10, Color("1f3f23", 0.55))


func _draw_wood_panel_decor() -> void:
	var w := wood_panel.size.x
	var h := wood_panel.size.y
	if w < 40.0 or h < 40.0:
		return

	var grain_color := Color("3b2312", 0.42)
	var y := 24.0
	var idx := 0
	while y < h - 18.0:
		var x_offset := float((idx * 37) % 60)
		var seg_w := w - 40.0 - x_offset * 0.5
		wood_panel.draw_line(
			Vector2(14.0 + x_offset * 0.25, y),
			Vector2(14.0 + seg_w, y + sin(float(idx)) * 1.5),
			grain_color,
			1.5,
			true
		)
		y += 28.0 + float((idx * 13) % 14)
		idx += 1

	var bolt_offset := 12.0
	for pos in [
		Vector2(bolt_offset, bolt_offset),
		Vector2(w - bolt_offset, bolt_offset),
		Vector2(bolt_offset, h - bolt_offset),
		Vector2(w - bolt_offset, h - bolt_offset),
	]:
		wood_panel.draw_circle(pos + Vector2(0, 1.5), 5.5, Color("24140a"))
		wood_panel.draw_circle(pos, 5.2, Color("d4a84f"))
		wood_panel.draw_circle(pos + Vector2(-1.4, -1.4), 2.0, Color("f6dc8d"))

	_draw_leaf(wood_panel, Vector2(6, 7), -2.4, 1.0)
	_draw_leaf(wood_panel, Vector2(9, 10), -1.75, 0.72)
	_draw_leaf(wood_panel, Vector2(w - 6, 7), -0.75, 1.0)
	_draw_leaf(wood_panel, Vector2(w - 9, 10), -1.35, 0.72)


func _draw_leaf(canvas: Control, origin: Vector2, angle_rad: float, scale_f: float) -> void:
	var shape: Array[Vector2] = [
		Vector2(0, 0),
		Vector2(10, -7),
		Vector2(22, -4),
		Vector2(29, 0),
		Vector2(22, 5),
		Vector2(10, 7),
	]
	var pts := PackedVector2Array()
	for p in shape:
		pts.append(origin + p.rotated(angle_rad) * scale_f)
	canvas.draw_colored_polygon(pts, Color("568831"))
	var tip := origin + Vector2(26, 0).rotated(angle_rad) * scale_f
	canvas.draw_line(origin, tip, Color("2e4e18"), 1.6, true)
	var border_pts: PackedVector2Array = pts.duplicate()
	border_pts.append(pts[0])
	canvas.draw_polyline(border_pts, Color("2b4717"), 1.5, true)
