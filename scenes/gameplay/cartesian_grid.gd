extends Node2D

# Pusat (0,0) ditaruh di kiri (area 880x720) supaya sisi kanan muat panel soal & keypad
@export var origin: Vector2 = Vector2(440, 360)
@export var grid_size: float = 40.0
@export var x_min: int = -9
@export var x_max: int = 9
@export var y_min: int = -7
@export var y_max: int = 7

func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var grid_color := Color(0.82, 0.82, 0.82, 0.6)
	var axis_color := Color(0.15, 0.15, 0.15, 1.0)
	var label_color := Color(0.2, 0.2, 0.2, 1.0)

	# Latar putih khusus area bidang Kartesius
	draw_rect(Rect2(0, 0, 880, 720), Color.WHITE, true)

	# Garis vertikal & angka sumbu X
	for x in range(x_min, x_max + 1):
		var top_pt := math_to_screen(Vector2(x, y_max))
		var bot_pt := math_to_screen(Vector2(x, y_min))
		draw_line(top_pt, bot_pt, grid_color, 1.0)
		if x != 0:
			var pos := math_to_screen(Vector2(x, 0))
			draw_string(font, pos + Vector2(-6, 18), str(x), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, label_color)

	# Garis horizontal & angka sumbu Y
	for y in range(y_min, y_max + 1):
		var left_pt := math_to_screen(Vector2(x_min, y))
		var right_pt := math_to_screen(Vector2(x_max, y))
		draw_line(left_pt, right_pt, grid_color, 1.0)
		if y != 0:
			var pos := math_to_screen(Vector2(0, y))
			draw_string(font, pos + Vector2(-24, 5), str(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, label_color)

	# Sumbu utama X dan Y
	draw_line(math_to_screen(Vector2(x_min, 0)), math_to_screen(Vector2(x_max, 0)), axis_color, 2.5)
	draw_line(math_to_screen(Vector2(0, y_min)), math_to_screen(Vector2(0, y_max)), axis_color, 2.5)

# Fungsi konversi koordinat matematika (x, y) ke piksel Godot (sumbu Y layar terbalik)
func math_to_screen(math_pos: Vector2) -> Vector2:
	return origin + Vector2(math_pos.x * grid_size, -math_pos.y * grid_size)
