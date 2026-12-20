extends Control

@export_file("*.json") var json_path: String = "res://data/library_content.json"
@export_file("*.tscn") var main_menu_scene: String = "res://scenes/screens/main_menu.tscn"
@export var click_sound: AudioStream

@onready var background: ColorRect = $Background
@onready var back_button: Button = $MainMargin/RootVBox/Header/BackButton
@onready var left_panel: PanelContainer = $MainMargin/RootVBox/BodyHBox/LeftPanel
@onready var right_panel: PanelContainer = $MainMargin/RootVBox/BodyHBox/RightPanel
@onready var count_label: Label = get_node_or_null("MainMargin/RootVBox/BodyHBox/LeftPanel/LeftVBox/LeftHeader/CountBadge/CountLabel")
@onready var chapter_list: VBoxContainer = $MainMargin/RootVBox/BodyHBox/LeftPanel/LeftVBox/ChapterScroll/ChapterList
@onready var graph_canvas: Control = $MainMargin/RootVBox/BodyHBox/RightPanel/PaperPanel/RightVBox/GraphBox/GraphCanvas
@onready var graph_caption: Label = get_node_or_null("MainMargin/RootVBox/BodyHBox/RightPanel/PaperPanel/RightVBox/GraphCaption")
@onready var content_text: RichTextLabel = $MainMargin/RootVBox/BodyHBox/RightPanel/PaperPanel/RightVBox/ContentText

var _chapters: Array = []
var _card_panels: Array[PanelContainer] = []
var _card_badges: Array[PanelContainer] = []
var _card_badge_labels: Array[Label] = []
var _card_titles: Array[Label] = []
var _selected_index: int = -1
var _hovered_index: int = -1

var _font_bold: Font
var _font_regular: Font
var _click_player: AudioStreamPlayer
var _back_tween: Tween
var _is_leaving: bool = false

# Pola warna tombol kartu bab (selaras dengan tema hutan & perkamen)
const CARD_ACTIVE_BG := Color("6b7f32")
const CARD_ACTIVE_HOVER_BG := Color("788e3a")
const CARD_ACTIVE_BORDER := Color("203011")
const CARD_INACTIVE_BG := Color("3b4e20")
const CARD_INACTIVE_HOVER_BG := Color("4b6129")
const CARD_INACTIVE_BORDER := Color("1c2a0f")

const BADGE_ACTIVE_BG := Color("f4d06f")
const BADGE_ACTIVE_TEXT := Color("2d2209")
const BADGE_INACTIVE_BG := Color("263615")
const BADGE_INACTIVE_TEXT := Color("f5f3e7")
const ACCENT_GOLD := Color("f4d06f")

const GRAPH_COLORS: Array[Color] = [
	Color("2e6f40"), # hijau hutan
	Color("c0392b"), # merah aksen
	Color("1c5d8a"), # biru aksen
]


func _ready() -> void:
	_font_bold = _load_font([
		"res://assets/fonts/Poppins - Bold.ttf",
		"res://assets/fonts/Poppins-Bold.ttf",
	])
	_font_regular = _load_font([
		"res://assets/fonts/Poppins - Regular.ttf",
		"res://assets/fonts/Poppins-Regular.ttf",
	])

	if click_sound != null:
		_click_player = AudioStreamPlayer.new()
		_click_player.stream = click_sound
		add_child(_click_player)

	# Gambar dekorasi prosedural (tanpa PNG tambahan)
	background.draw.connect(_draw_forest_bg)
	left_panel.draw.connect(_draw_wood_panel_decor.bind(left_panel, true))
	right_panel.draw.connect(_draw_wood_panel_decor.bind(right_panel, false))
	graph_canvas.draw.connect(_draw_graph)

	# Sambungkan tombol kembali & animasi hover
	back_button.pressed.connect(_on_back_pressed)
	back_button.mouse_entered.connect(_on_back_hover.bind(true))
	back_button.mouse_exited.connect(_on_back_hover.bind(false))
	back_button.resized.connect(_update_back_pivot)
	call_deferred("_update_back_pivot")

	# Muat data JSON dan bangun daftar bab
	_load_chapters()
	_build_chapter_cards()
	if not _chapters.is_empty():
		_select_chapter(0, false)


func _load_font(paths: Array[String]) -> Font:
	for p in paths:
		if ResourceLoader.exists(p):
			var loaded := load(p)
			if loaded is Font:
				return loaded
	return ThemeDB.fallback_font


func _play_click() -> void:
	if _click_player != null and _click_player.stream != null:
		_click_player.play()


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
	_play_click()
	await get_tree().create_timer(0.12).timeout
	if ResourceLoader.exists(main_menu_scene):
		get_tree().change_scene_to_file(main_menu_scene)
	else:
		push_error("Scene main menu tidak ditemukan di: " + main_menu_scene)
		_is_leaving = false
		back_button.disabled = false


# ============================================================
# FORMAT SIMBOL MATEMATIKA OTOMATIS (AMAN UNTUK BBCODE)
# ============================================================
func _prettify_math_bbcode(raw: String) -> String:
	var tag_re := RegEx.new()
	tag_re.compile("\\[[^\\]]*\\]")
	var matches := tag_re.search_all(raw)
	if matches.is_empty():
		return _prettify_math_chunk(raw)

	var out := ""
	var cursor := 0
	for m in matches:
		var start := m.get_start()
		var end := m.get_end()
		if start > cursor:
			out += _prettify_math_chunk(raw.substr(cursor, start - cursor))
		out += m.get_string()
		cursor = end
	if cursor < raw.length():
		out += _prettify_math_chunk(raw.substr(cursor))
	return out


func _prettify_math_chunk(chunk: String) -> String:
	var s := chunk

	# Ubah operator pengurangan & tanda negatif matematika ke simbol minus asli (−)
	var sub_re := RegEx.new()
	sub_re.compile("([xy\\d\\)])\\s+-\\s+([xy\\d\\(])")
	s = sub_re.sub(s, "$1 − $2", true)

	var neg_re := RegEx.new()
	neg_re.compile("([=×÷(,;:]\\s*)-([\\dxy])")
	s = neg_re.sub(s, "$1−$2", true)

	# Ubah pangkat & subskrip variabel yang umum dipakai
	var sup2_re := RegEx.new()
	sup2_re.compile("\\^2(?![\\d])")
	s = sup2_re.sub(s, "²", true)

	var sup3_re := RegEx.new()
	sup3_re.compile("\\^3(?![\\d])")
	s = sup3_re.sub(s, "³", true)

	for pair in [
		["m1", "m₁"], ["m2", "m₂"],
		["x1", "x₁"], ["x2", "x₂"],
		["y1", "y₁"], ["y2", "y₂"],
	]:
		var idx_re := RegEx.new()
		idx_re.compile("\\b" + pair[0] + "\\b")
		s = idx_re.sub(s, pair[1], true)

	s = s.replace(" != ", " ≠ ").replace(" >= ", " ≥ ").replace(" <= ", " ≤ ").replace(" -> ", " → ")
	return s


# ============================================================
# LOAD JSON & DAFTAR BAB
# ============================================================
func _load_chapters() -> void:
	_chapters.clear()
	if not FileAccess.file_exists(json_path):
		push_error("File JSON tidak ditemukan di: " + json_path)
		content_text.text = "[b][color=#9b1c1c]File materi belum ditemukan.[/color][/b]\nCek path [b]Json Path[/b] di Inspector node LibraryScreen:\n" + json_path
		return

	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("Gagal membuka file JSON: " + json_path)
		return

	var raw_text := file.get_as_text()
	file.close()

	var json := JSON.new()
	var err := json.parse(raw_text)
	if err != OK:
		push_error("Error JSON baris %d: %s" % [json.get_error_line(), json.get_error_message()])
		content_text.text = "[b][color=#9b1c1c]Format JSON bermasalah.[/color][/b]\nBaris %d: %s" % [json.get_error_line(), json.get_error_message()]
		return

	if not (json.data is Array):
		push_error("Isi library_content.json harus berupa Array [...].")
		return

	_chapters = json.data
	if count_label != null:
		count_label.text = "%d Bab" % _chapters.size()


func _build_chapter_cards() -> void:
	for child in chapter_list.get_children():
		child.queue_free()
	_card_panels.clear()
	_card_badges.clear()
	_card_badge_labels.clear()
	_card_titles.clear()

	var num_prefix_re := RegEx.new()
	num_prefix_re.compile("^\\s*\\d+\\s*[.)\\-]\\s*")

	for i in range(_chapters.size()):
		var item: Dictionary = _chapters[i] if _chapters[i] is Dictionary else {}
		var raw_title := str(item.get("title", "Bab %d" % (i + 1)))
		var clean_title := num_prefix_re.sub(raw_title, "")

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 18)
		margin.add_theme_constant_override("margin_right", 12)
		margin.add_theme_constant_override("margin_top", 10)
		margin.add_theme_constant_override("margin_bottom", 12)
		card.add_child(margin)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		margin.add_child(row)

		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(34, 34)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(badge)

		var badge_lbl := Label.new()
		badge_lbl.text = str(i + 1)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.add_theme_font_override("font", _font_bold)
		badge_lbl.add_theme_font_size_override("font_size", 15)
		badge.add_child(badge_lbl)

		var title_lbl := Label.new()
		title_lbl.text = clean_title
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.add_theme_font_override("font", _font_bold)
		title_lbl.add_theme_font_size_override("font_size", 15)
		row.add_child(title_lbl)

		card.gui_input.connect(_on_card_gui_input.bind(i))
		card.mouse_entered.connect(_on_card_hover.bind(i, true))
		card.mouse_exited.connect(_on_card_hover.bind(i, false))
		card.draw.connect(_draw_card_accent.bind(card, i))

		chapter_list.add_child(card)
		_card_panels.append(card)
		_card_badges.append(badge)
		_card_badge_labels.append(badge_lbl)
		_card_titles.append(title_lbl)


func _on_card_gui_input(event: InputEvent, idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_select_chapter(idx, true)


func _on_card_hover(idx: int, entered: bool) -> void:
	if entered:
		_hovered_index = idx
	elif _hovered_index == idx:
		_hovered_index = -1
	_refresh_card_styles()


func _select_chapter(idx: int, play_sfx: bool) -> void:
	if idx < 0 or idx >= _chapters.size():
		return
	if play_sfx:
		_play_click()
	_selected_index = idx
	_refresh_card_styles()

	var item: Dictionary = _chapters[idx] if _chapters[idx] is Dictionary else {}
	content_text.text = _prettify_math_bbcode(str(item.get("content", "")))
	content_text.scroll_to_line(0)

	if graph_caption != null:
		var eq := str(item.get("equation_preview", "")).strip_edges()
		graph_caption.text = "Grafik: " + _prettify_math_chunk(eq) if eq != "" else "Pratinjau grafik persamaan"

	graph_canvas.queue_redraw()


func _refresh_card_styles() -> void:
	for i in range(_card_panels.size()):
		var is_active := (i == _selected_index)
		var is_hover := (i == _hovered_index)

		var card_style := StyleBoxFlat.new()
		if is_active:
			card_style.bg_color = CARD_ACTIVE_HOVER_BG if is_hover else CARD_ACTIVE_BG
			card_style.border_color = CARD_ACTIVE_BORDER
		else:
			card_style.bg_color = CARD_INACTIVE_HOVER_BG if is_hover else CARD_INACTIVE_BG
			card_style.border_color = CARD_INACTIVE_BORDER
		card_style.border_width_left = 2
		card_style.border_width_top = 2
		card_style.border_width_right = 2
		card_style.border_width_bottom = 5
		card_style.set_corner_radius_all(10)
		_card_panels[i].add_theme_stylebox_override("panel", card_style)

		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = BADGE_ACTIVE_BG if is_active else BADGE_INACTIVE_BG
		badge_style.set_corner_radius_all(8)
		if is_active:
			badge_style.border_width_bottom = 2
			badge_style.border_color = Color("b89432")
		_card_badges[i].add_theme_stylebox_override("panel", badge_style)

		_card_badge_labels[i].add_theme_color_override(
			"font_color",
			BADGE_ACTIVE_TEXT if is_active else BADGE_INACTIVE_TEXT
		)
		_card_titles[i].add_theme_color_override(
			"font_color",
			Color("ffffff") if is_active else Color("e0e4d6")
		)
		_card_panels[i].queue_redraw()


func _draw_card_accent(card: PanelContainer, idx: int) -> void:
	if idx != _selected_index:
		return
	var s := card.size
	var strip_rect := Rect2(Vector2(6, 7), Vector2(5, maxf(10.0, s.y - 17.0)))
	card.draw_rect(strip_rect, ACCENT_GOLD, true)


# ============================================================
# DEKORASI HUTAN, SERAT KAYU, BAUT KUNINGAN & DAUN
# ============================================================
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


func _draw_wood_panel_decor(panel: PanelContainer, is_left: bool) -> void:
	var w := panel.size.x
	var h := panel.size.y
	if w < 40.0 or h < 40.0:
		return

	var grain_color := Color("3b2312", 0.42)
	var y := 24.0
	var idx := 0
	while y < h - 18.0:
		var x_offset := float((idx * 37) % 60)
		var seg_w := w - 40.0 - x_offset * 0.5
		panel.draw_line(
			Vector2(14.0 + x_offset * 0.25, y),
			Vector2(14.0 + seg_w, y + sin(float(idx)) * 1.5),
			grain_color,
			1.5,
			true
		)
		y += 28.0 + float((idx * 13) % 14)
		idx += 1

	var bolt_offset := 12.0
	var corners: Array[Vector2] = [
		Vector2(bolt_offset, bolt_offset),
		Vector2(w - bolt_offset, bolt_offset),
		Vector2(bolt_offset, h - bolt_offset),
		Vector2(w - bolt_offset, h - bolt_offset),
	]
	for pos in corners:
		panel.draw_circle(pos + Vector2(0, 1.5), 5.5, Color("24140a"))
		panel.draw_circle(pos, 5.2, Color("d4a84f"))
		panel.draw_circle(pos + Vector2(-1.4, -1.4), 2.0, Color("f6dc8d"))

	if is_left:
		_draw_leaf(panel, Vector2(6, 7), -2.4, 1.0)
		_draw_leaf(panel, Vector2(9, 10), -1.75, 0.72)
	else:
		_draw_leaf(panel, Vector2(w - 6, 7), -0.75, 1.0)
		_draw_leaf(panel, Vector2(w - 9, 10), -1.35, 0.72)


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
	var border_pts := pts.duplicate()
	border_pts.append(pts[0])
	canvas.draw_polyline(border_pts, Color("2b4717"), 1.5, true)


# ============================================================
# GRAFIK KARTESIUS OTOMATIS (EKSPLISIT & IMPLISIT)
# ============================================================
func _format_num(v: float) -> String:
	if absf(v) < 0.005:
		return "0"
	if absf(v - roundf(v)) < 0.01:
		return str(int(roundf(v))).replace("-", "−")
	return ("%.1f" % v).replace("-", "−")


func _draw_graph() -> void:
	var w := graph_canvas.size.x
	var h := graph_canvas.size.y
	if w < 40.0 or h < 40.0:
		return

	var pad := 16.0
	var inner_h := h - pad * 2.0
	# Skala 1:1 seragam agar kemiringan & sudut siku-siku tetap akurat
	var ppu := clampf(inner_h / 10.6, 15.0, 32.0)
	var origin := Vector2(w * 0.5, h * 0.5)

	var minor_grid := Color("f1f3f5")
	var major_grid := Color("dce1e7")
	var axis_color := Color("22292f")
	var tick_color := Color("5b6570")

	var x_min_val := (pad - origin.x) / ppu
	var x_max_val := (w - pad - origin.x) / ppu
	var y_min_val := (origin.y - (h - pad)) / ppu
	var y_max_val := (origin.y - pad) / ppu

	var x_min_i := int(floor(x_min_val))
	var x_max_i := int(ceil(x_max_val))
	var y_min_i := int(floor(y_min_val))
	var y_max_i := int(ceil(y_max_val))

	# Grid vertikal
	for xi in range(x_min_i, x_max_i + 1):
		var px := origin.x + float(xi) * ppu
		if px >= pad and px <= w - pad:
			var is_major := (xi % 2 == 0)
			graph_canvas.draw_line(
				Vector2(px, pad),
				Vector2(px, h - pad),
				major_grid if is_major else minor_grid,
				1.0
			)

	# Grid horizontal
	for yi in range(y_min_i, y_max_i + 1):
		var py := origin.y - float(yi) * ppu
		if py >= pad and py <= h - pad:
			var is_major := (yi % 2 == 0)
			graph_canvas.draw_line(
				Vector2(pad, py),
				Vector2(w - pad, py),
				major_grid if is_major else minor_grid,
				1.0
			)

	# Sumbu X & Y + panah ujung
	graph_canvas.draw_line(Vector2(pad, origin.y), Vector2(w - pad, origin.y), axis_color, 1.8)
	graph_canvas.draw_line(Vector2(origin.x, h - pad), Vector2(origin.x, pad), axis_color, 1.8)

	graph_canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(w - pad + 5.0, origin.y),
		Vector2(w - pad - 4.0, origin.y - 4.0),
		Vector2(w - pad - 4.0, origin.y + 4.0),
	]), axis_color)
	graph_canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(origin.x, pad - 5.0),
		Vector2(origin.x - 4.0, pad + 4.0),
		Vector2(origin.x + 4.0, pad + 4.0),
	]), axis_color)

	# Garis tick & angka sumbu X
	for xi in range(x_min_i, x_max_i + 1):
		if xi == 0 or xi % 2 != 0:
			continue
		var px := origin.x + float(xi) * ppu
		if px >= pad + 8.0 and px <= w - pad - 12.0:
			graph_canvas.draw_line(Vector2(px, origin.y - 3.0), Vector2(px, origin.y + 3.0), axis_color, 1.2)
			graph_canvas.draw_string(
				_font_regular,
				Vector2(px - 12.0, origin.y + 15.0),
				str(xi).replace("-", "−"),
				HORIZONTAL_ALIGNMENT_CENTER,
				24.0,
				11,
				tick_color
			)

	# Garis tick & angka sumbu Y
	for yi in range(y_min_i, y_max_i + 1):
		if yi == 0 or yi % 2 != 0:
			continue
		var py := origin.y - float(yi) * ppu
		if py >= pad + 8.0 and py <= h - pad - 8.0:
			graph_canvas.draw_line(Vector2(origin.x - 3.0, py), Vector2(origin.x + 3.0, py), axis_color, 1.2)
			graph_canvas.draw_string(
				_font_regular,
				Vector2(origin.x - 28.0, py + 4.0),
				str(yi).replace("-", "−"),
				HORIZONTAL_ALIGNMENT_RIGHT,
				22.0,
				11,
				tick_color
			)

	graph_canvas.draw_string(_font_bold, Vector2(w - pad - 10.0, origin.y - 8.0), "x", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, axis_color)
	graph_canvas.draw_string(_font_bold, Vector2(origin.x + 8.0, pad + 10.0), "y", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, axis_color)
	graph_canvas.draw_string(_font_regular, Vector2(origin.x - 14.0, origin.y + 15.0), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tick_color)

	if _selected_index < 0 or _selected_index >= _chapters.size():
		return
	var item: Dictionary = _chapters[_selected_index] if _chapters[_selected_index] is Dictionary else {}
	var raw_eq := str(item.get("equation_preview", "")).strip_edges()
	if raw_eq == "":
		return

	var parts := raw_eq.replace(" dan ", ";").split(";")
	var legend_y := 12.0
	for p_idx in range(parts.size()):
		var single_eq := parts[p_idx].strip_edges()
		if single_eq == "":
			continue
		var line_color := GRAPH_COLORS[p_idx % GRAPH_COLORS.size()]
		_plot_equation(single_eq, origin, ppu, x_min_val, x_max_val, y_min_val, y_max_val, pad, w, h, line_color)
		_draw_equation_badge(Vector2(14.0, legend_y), _prettify_math_chunk(single_eq), line_color)
		legend_y += 26.0


func _draw_equation_badge(pos: Vector2, text: String, line_color: Color) -> void:
	var font_sz := 12
	var text_w := _font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x
	var box_rect := Rect2(pos, Vector2(text_w + 26.0, 22.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f8f4e8", 0.94)
	sb.border_color = Color("dccba5")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	graph_canvas.draw_style_box(sb, box_rect)
	graph_canvas.draw_circle(pos + Vector2(10.0, 11.0), 4.0, line_color)
	graph_canvas.draw_string(_font_bold, pos + Vector2(19.0, 15.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color("22292f"))


func _draw_point_badge(screen_pos: Vector2, label_text: String, offset: Vector2, line_color: Color) -> void:
	graph_canvas.draw_circle(screen_pos, 5.6, Color("ffffff"))
	graph_canvas.draw_circle(screen_pos, 4.0, line_color)
	var font_sz := 11
	var text_w := _font_bold.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x
	var label_pos := screen_pos + offset
	var pill := Rect2(label_pos + Vector2(-4.0, -11.0), Vector2(text_w + 8.0, 15.0))
	graph_canvas.draw_rect(pill, Color(1.0, 1.0, 1.0, 0.88), true)
	graph_canvas.draw_string(_font_bold, label_pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, line_color.darkened(0.2))


func _normalize_math_expr(raw: String) -> String:
	var s := raw.to_lower().replace("−", "-").replace("–", "-").replace("×", "*").replace("·", "*").replace("÷", "/").replace(" ", "")
	s = s.replace("²", "^2").replace("³", "^3")

	# Pecahan bulat (mis. 1/2 -> (1.0/2.0)) agar tidak terpotong pembagian integer
	var frac_re := RegEx.new()
	frac_re.compile("(?<![.\\d])(\\d+)/(\\d+)(?![.\\d])")
	s = frac_re.sub(s, "($1.0/$2.0)", true)

	# Perkalian tersirat untuk x, y, dan tanda kurung
	var mul_re1 := RegEx.new()
	mul_re1.compile("(\\d)([xy\\(])")
	s = mul_re1.sub(s, "$1*$2", true)

	var mul_re2 := RegEx.new()
	mul_re2.compile("(\\))([xy\\d\\(])")
	s = mul_re2.sub(s, "$1*$2", true)

	var mul_re3 := RegEx.new()
	mul_re3.compile("(?<![a-z])([xy])(\\()")
	s = mul_re3.sub(s, "$1*$2", true)

	var mul_re4 := RegEx.new()
	mul_re4.compile("(?<![a-z])([xy])([xy])(?![a-z])")
	s = mul_re4.sub(s, "$1*$2", true)

	# Pangkat
	var pow_paren := RegEx.new()
	pow_paren.compile("(\\([^()]+\\))\\^(-?\\d+(?:\\.\\d+)?)")
	s = pow_paren.sub(s, "pow($1,$2)", true)

	var pow_var := RegEx.new()
	pow_var.compile("([xy0-9.]+)\\^(-?\\d+(?:\\.\\d+)?)")
	s = pow_var.sub(s, "pow($1,$2)", true)

	return s


func _eval_xy(expr: Expression, x_val: float, y_val: float) -> Variant:
	var res = expr.execute([x_val, y_val])
	if expr.has_execute_failed() or not (res is int or res is float):
		return null
	var f := float(res)
	return f if is_finite(f) else null


func _append_unique_pt(list: Array[Vector2], pt: Vector2) -> void:
	for existing in list:
		if existing.distance_to(pt) < 0.01:
			return
	list.append(pt)


func _clip_line_to_rect(a: float, b: float, c: float, x_min: float, x_max: float, y_min: float, y_max: float) -> Array[Vector2]:
	var hits: Array[Vector2] = []
	var eps := 1e-4

	if absf(b) > 1e-7:
		var y_at_min := -(a * x_min + c) / b
		if y_at_min >= y_min - eps and y_at_min <= y_max + eps:
			_append_unique_pt(hits, Vector2(x_min, clampf(y_at_min, y_min, y_max)))
		var y_at_max := -(a * x_max + c) / b
		if y_at_max >= y_min - eps and y_at_max <= y_max + eps:
			_append_unique_pt(hits, Vector2(x_max, clampf(y_at_max, y_min, y_max)))

	if absf(a) > 1e-7:
		var x_at_min := -(b * y_min + c) / a
		if x_at_min >= x_min - eps and x_at_min <= x_max + eps:
			_append_unique_pt(hits, Vector2(clampf(x_at_min, x_min, x_max), y_min))
		var x_at_max := -(b * y_max + c) / a
		if x_at_max >= x_min - eps and x_at_max <= x_max + eps:
			_append_unique_pt(hits, Vector2(clampf(x_at_max, x_min, x_max), y_max))

	return hits


func _plot_equation(
	raw_eq: String,
	origin: Vector2,
	ppu: float,
	x_min_val: float,
	x_max_val: float,
	y_min_val: float,
	y_max_val: float,
	pad: float,
	w: float,
	h: float,
	line_color: Color
) -> void:
	var compact := raw_eq.to_lower().replace(" ", "")
	var lhs_raw := ""
	var rhs_raw := ""

	if compact.contains("="):
		var sides := compact.split("=")
		if sides.size() != 2:
			return
		lhs_raw = sides[0]
		rhs_raw = sides[1]
		if lhs_raw == "f(x)":
			lhs_raw = "y"
	else:
		lhs_raw = "y"
		rhs_raw = compact

	var lhs := _normalize_math_expr(lhs_raw)
	var rhs := _normalize_math_expr(rhs_raw)
	var full_expr := "(%s)-(%s)" % [lhs, rhs]

	var expr := Expression.new()
	if expr.parse(full_expr, ["x", "y"]) != OK:
		return

	# Cek apakah persamaan berupa garis lurus (ax + by + c = 0)
	var f00 = _eval_xy(expr, 0.0, 0.0)
	var f10 = _eval_xy(expr, 1.0, 0.0)
	var f01 = _eval_xy(expr, 0.0, 1.0)
	var f23 = _eval_xy(expr, 2.0, 3.0)

	if f00 != null and f10 != null and f01 != null and f23 != null:
		var c: float = float(f00)
		var a: float = float(f10) - c
		var b: float = float(f01) - c
		var is_linear: bool = absf(float(f23) - (2.0 * a + 3.0 * b + c)) < 0.001

		if is_linear and (absf(a) > 1e-7 or absf(b) > 1e-7):
			var endpoints := _clip_line_to_rect(a, b, c, x_min_val, x_max_val, y_min_val, y_max_val)
			if endpoints.size() >= 2:
				var p1 := Vector2(origin.x + endpoints[0].x * ppu, origin.y - endpoints[0].y * ppu)
				var p2 := Vector2(origin.x + endpoints[1].x * ppu, origin.y - endpoints[1].y * ppu)
				graph_canvas.draw_line(p1, p2, line_color, 3.0, true)

			# Tandai titik potong sumbu Y & sumbu X jika masuk area grid
			var has_origin := false
			if absf(b) > 1e-7:
				var y_int := -c / b
				if y_int >= y_min_val and y_int <= y_max_val:
					var sp := Vector2(origin.x, origin.y - y_int * ppu)
					if absf(y_int) < 0.01:
						has_origin = true
						_draw_point_badge(sp, "(0, 0)", Vector2(8.0, -8.0), line_color)
					else:
						_draw_point_badge(sp, "(0, %s)" % _format_num(y_int), Vector2(8.0, 4.0), line_color)

			if absf(a) > 1e-7:
				var x_int := -c / a
				if not (has_origin and absf(x_int) < 0.01) and x_int >= x_min_val and x_int <= x_max_val:
					var sp := Vector2(origin.x + x_int * ppu, origin.y)
					_draw_point_badge(sp, "(%s, 0)" % _format_num(x_int), Vector2(4.0, -10.0), line_color)
			return

	# Persamaan melengkung yang masih linear terhadap y (mis. parabola y = ax² + bx + c)
	var fy0 = _eval_xy(expr, 1.3, 0.0)
	var fy1 = _eval_xy(expr, 1.3, 1.0)
	var fy2 = _eval_xy(expr, 1.3, 2.0)
	if fy0 == null or fy1 == null or fy2 == null:
		return
	var d1: float = float(fy1) - float(fy0)
	var d2: float = float(fy2) - float(fy1)
	if absf(d1) < 1e-6 or absf(d1 - d2) > 0.001:
		return

	var pts := PackedVector2Array()
	var px := pad
	while px <= w - pad:
		var x_val := (px - origin.x) / ppu
		var f_val = _eval_xy(expr, x_val, 0.0)
		if f_val != null:
			var y_val := -float(f_val) / d1
			if is_finite(y_val):
				var py := origin.y - y_val * ppu
				if py >= pad - 24.0 and py <= h - pad + 24.0:
					pts.append(Vector2(px, py))
				else:
					if pts.size() >= 2:
						graph_canvas.draw_polyline(pts, line_color, 3.0, true)
					pts = PackedVector2Array()
			else:
				if pts.size() >= 2:
					graph_canvas.draw_polyline(pts, line_color, 3.0, true)
				pts = PackedVector2Array()
		else:
			if pts.size() >= 2:
				graph_canvas.draw_polyline(pts, line_color, 3.0, true)
			pts = PackedVector2Array()
		px += 2.0

	if pts.size() >= 2:
		graph_canvas.draw_polyline(pts, line_color, 3.0, true)
