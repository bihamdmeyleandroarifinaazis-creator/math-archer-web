class_name MathParser
extends RefCounted

const EPSILON: float = 1e-6


# Mengubah teks persamaan menjadi kumpulan titik koordinat matematika (x, y).
# Hasil berupa Dictionary:
# {
#   "valid": bool,
#   "error": String,
#   "equation_type": String,
#   "coefficients": {"A": float, "B": float, "C": float, "D": float, "E": float},
#   "branches": Array[PackedVector2Array], # tiap elemen adalah kurva kontinyu
#   "points": PackedVector2Array           # cabang utama untuk akses cepat
# }
static func parse_equation(
	raw_input: String,
	x_min: float = -9.0,
	x_max: float = 9.0,
	y_min: float = -7.0,
	y_max: float = 7.0,
	step: float = 0.1
) -> Dictionary:
	var cleaned: String = _normalize_input(raw_input)
	if cleaned.is_empty():
		return _fail("Persamaan masih kosong. Masukkan rumus terlebih dahulu.")

	var eq_count: int = cleaned.count("=")
	if eq_count == 0:
		return _fail("Persamaan harus mengandung tanda '=' (contoh: y = 2).")
	if eq_count > 1:
		return _fail("Persamaan hanya boleh memiliki satu tanda '='.")

	var sides: PackedStringArray = cleaned.split("=")
	var lhs: String = sides[0]
	var rhs: String = sides[1]
	if lhs.is_empty() or rhs.is_empty():
		return _fail("Ruas kiri dan ruas kanan tanda '=' tidak boleh kosong.")

	var coefs: Dictionary = {"A": 0.0, "B": 0.0, "C": 0.0, "D": 0.0, "E": 0.0}

	var lhs_res: Dictionary = _parse_side_into(lhs, 1.0, coefs)
	if not lhs_res["ok"]:
		return _fail(lhs_res["error"])

	var rhs_res: Dictionary = _parse_side_into(rhs, -1.0, coefs)
	if not rhs_res["ok"]:
		return _fail(rhs_res["error"])

	var A: float = coefs["A"]
	var B: float = coefs["B"]
	var C: float = coefs["C"]
	var D: float = coefs["D"]
	var E: float = coefs["E"]

	if absf(A) < EPSILON and absf(B) < EPSILON and absf(C) < EPSILON and absf(D) < EPSILON:
		return _fail("Persamaan harus mengandung variabel x atau y yang tidak saling menghilangkan.")

	var sample_res: Dictionary = _generate_branches(A, B, C, D, E, x_min, x_max, y_min, y_max, step)
	if not sample_res["ok"]:
		return _fail(sample_res["error"])

	var branches: Array[PackedVector2Array] = sample_res["branches"]
	if branches.is_empty():
		return _fail("Grafik persamaan berada di luar area bidang Kartesius.")

	return {
		"valid": true,
		"error": "",
		"equation_type": sample_res["equation_type"],
		"coefficients": coefs,
		"branches": branches,
		"points": branches[0],
	}


static func _normalize_input(raw_input: String) -> String:
	var s: String = raw_input.strip_edges()
	s = s.replace(" ", "")
	s = s.replace("\t", "")
	s = s.replace("²", "^2")
	s = s.replace("−", "-") # minus unicode
	s = s.replace("–", "-") # en-dash
	s = s.replace(",", ".") # koma desimal ke titik
	s = s.to_lower()
	return s


static func _parse_side_into(side: String, side_mult: float, coefs: Dictionary) -> Dictionary:
	var split_res: Dictionary = _split_terms(side)
	if not split_res["ok"]:
		return split_res

	var regex := RegEx.new()
	# Pola suku valid: [+/-][angka/desimal/pecahan][x|y|x^2|y^2]
	regex.compile("^([+-]?)(\\d+(?:\\.\\d+)?(?:/\\d+(?:\\.\\d+)?)?)?([xy](?:\\^2)?)?$")

	for term in split_res["terms"]:
		var m := regex.search(term)
		if m == null:
			return {"ok": false, "error": "Format suku '%s' tidak valid. Gunakan angka, x, x², y, y², +, -, dan =." % term}

		var sign_str: String = m.get_string(1)
		var num_str: String = m.get_string(2)
		var var_str: String = m.get_string(3)

		if num_str.is_empty() and var_str.is_empty():
			return {"ok": false, "error": "Suku '%s' tidak lengkap." % term}

		var num_val: float = 1.0
		if not num_str.is_empty():
			if "/" in num_str:
				var parts: PackedStringArray = num_str.split("/")
				var denom: float = parts[1].to_float()
				if absf(denom) < EPSILON:
					return {"ok": false, "error": "Pembagian dengan nol pada '%s' tidak diperbolehkan." % term}
				num_val = parts[0].to_float() / denom
			else:
				num_val = num_str.to_float()

		var sign_val: float = -1.0 if sign_str == "-" else 1.0
		var value: float = sign_val * num_val * side_mult

		match var_str:
			"x^2":
				coefs["A"] += value
			"y^2":
				coefs["B"] += value
			"x":
				coefs["C"] += value
			"y":
				coefs["D"] += value
			"":
				coefs["E"] += value

	return {"ok": true}


static func _split_terms(side: String) -> Dictionary:
	if side.is_empty():
		return {"ok": false, "error": "Salah satu ruas persamaan kosong."}
	if side.ends_with("+") or side.ends_with("-"):
		return {"ok": false, "error": "Persamaan tidak boleh diakhiri tanda '+' atau '-'."}

	var terms: Array[String] = []
	var current: String = ""

	for i in range(side.length()):
		var ch: String = side[i]
		if (ch == "+" or ch == "-") and i > 0:
			if current == "+" or current == "-" or current.is_empty():
				return {"ok": false, "error": "Ada tanda '+' atau '-' berurutan yang tidak valid."}
			terms.append(current)
			current = ch
		else:
			current += ch

	if current == "+" or current == "-" or current.is_empty():
		return {"ok": false, "error": "Format persamaan tidak lengkap."}
	terms.append(current)

	return {"ok": true, "terms": terms}


static func _generate_branches(
	A: float,
	B: float,
	C: float,
	D: float,
	E: float,
	x_min: float,
	x_max: float,
	y_min: float,
	y_max: float,
	step: float
) -> Dictionary:
	var branches: Array[PackedVector2Array] = []
	var safe_step: float = maxf(0.02, step)

	# Kasus 1: Fungsi y(x) -> garis horizontal, garis miring, parabola vertikal (y = ax² + bx + c)
	if absf(B) < EPSILON and absf(D) >= EPSILON:
		var raw := PackedVector2Array()
		var steps: int = int(round((x_max - x_min) / safe_step))
		for i in range(steps + 1):
			var x: float = x_min + float(i) * safe_step
			var y: float = -(A * x * x + C * x + E) / D
			raw.append(Vector2(x, y))
		branches = _split_in_bounds(raw, x_min, x_max, y_min, y_max)
		var eq_type: String = "linear" if absf(A) < EPSILON else "quadratic_x"
		return {"ok": true, "equation_type": eq_type, "branches": branches}

	# Kasus 2: Fungsi x(y) -> garis vertikal (x = c) atau parabola horizontal (x = ay² + by + c)
	if absf(A) < EPSILON and absf(C) >= EPSILON:
		var raw := PackedVector2Array()
		var steps: int = int(round((y_max - y_min) / safe_step))
		for i in range(steps + 1):
			var y: float = y_min + float(i) * safe_step
			var x: float = -(B * y * y + D * y + E) / C
			raw.append(Vector2(x, y))
		branches = _split_in_bounds(raw, x_min, x_max, y_min, y_max)
		var eq_type: String = "linear" if absf(B) < EPSILON else "quadratic_y"
		return {"ok": true, "equation_type": eq_type, "branches": branches}

	# Kasus 3: Kuadrat murni di x saja (contoh: x² = 4)
	if absf(B) < EPSILON and absf(D) < EPSILON and absf(A) >= EPSILON:
		var disc: float = C * C - 4.0 * A * E
		if disc < -EPSILON:
			return {"ok": false, "error": "Persamaan tidak memiliki solusi real di bidang Kartesius."}
		var roots: Array[float] = []
		if absf(disc) < EPSILON:
			roots.append(-C / (2.0 * A))
		else:
			var sq: float = sqrt(disc)
			roots.append((-C - sq) / (2.0 * A))
			roots.append((-C + sq) / (2.0 * A))
		var steps: int = int(round((y_max - y_min) / safe_step))
		for rx in roots:
			if rx >= x_min and rx <= x_max:
				var line := PackedVector2Array()
				for i in range(steps + 1):
					line.append(Vector2(rx, y_min + float(i) * safe_step))
				branches.append(line)
		return {"ok": true, "equation_type": "quadratic_x", "branches": branches}

	# Kasus 4: Kuadrat murni di y saja (contoh: y² = 9)
	if absf(A) < EPSILON and absf(C) < EPSILON and absf(B) >= EPSILON:
		var disc: float = D * D - 4.0 * B * E
		if disc < -EPSILON:
			return {"ok": false, "error": "Persamaan tidak memiliki solusi real di bidang Kartesius."}
		var roots: Array[float] = []
		if absf(disc) < EPSILON:
			roots.append(-D / (2.0 * B))
		else:
			var sq: float = sqrt(disc)
			roots.append((-D - sq) / (2.0 * B))
			roots.append((-D + sq) / (2.0 * B))
		var steps: int = int(round((x_max - x_min) / safe_step))
		for ry in roots:
			if ry >= y_min and ry <= y_max:
				var line := PackedVector2Array()
				for i in range(steps + 1):
					line.append(Vector2(x_min + float(i) * safe_step, ry))
				branches.append(line)
		return {"ok": true, "equation_type": "quadratic_y", "branches": branches}

	# Kasus 5: Keduanya kuadrat (A != 0 dan B != 0) -> Lingkaran, Elips, atau Hiperbola
	if A * B > 0.0:
		# Lingkaran / Elips dengan parameterisasi sudut agar halus di sisi kiri-kanan
		var h: float = -C / (2.0 * A)
		var k: float = -D / (2.0 * B)
		var rhs_val: float = (C * C) / (4.0 * A) + (D * D) / (4.0 * B) - E
		var rx_sq: float = rhs_val / A
		var ry_sq: float = rhs_val / B
		if rx_sq <= EPSILON or ry_sq <= EPSILON:
			return {"ok": false, "error": "Persamaan tidak membentuk kurva real di bidang Kartesius."}
		var rx: float = sqrt(rx_sq)
		var ry: float = sqrt(ry_sq)
		var raw := PackedVector2Array()
		var angle_steps: int = 180
		for i in range(angle_steps + 1):
			var theta: float = TAU * float(i) / float(angle_steps)
			raw.append(Vector2(h + rx * cos(theta), k + ry * sin(theta)))
		branches = _split_in_bounds(raw, x_min, x_max, y_min, y_max)
		return {"ok": true, "equation_type": "conic", "branches": branches}
	else:
		# Hiperbola (A dan B berbeda tanda)
		var upper_raw := PackedVector2Array()
		var lower_raw := PackedVector2Array()
		var steps: int = int(round((x_max - x_min) / safe_step))
		for i in range(steps + 1):
			var x: float = x_min + float(i) * safe_step
			var c_term: float = A * x * x + C * x + E
			var disc: float = D * D - 4.0 * B * c_term
			if disc >= 0.0:
				var sq: float = sqrt(disc)
				upper_raw.append(Vector2(x, (-D + sq) / (2.0 * B)))
				lower_raw.append(Vector2(x, (-D - sq) / (2.0 * B)))
			else:
				if not upper_raw.is_empty():
					branches.append_array(_split_in_bounds(upper_raw, x_min, x_max, y_min, y_max))
					upper_raw.clear()
				if not lower_raw.is_empty():
					branches.append_array(_split_in_bounds(lower_raw, x_min, x_max, y_min, y_max))
					lower_raw.clear()
		if not upper_raw.is_empty():
			branches.append_array(_split_in_bounds(upper_raw, x_min, x_max, y_min, y_max))
		if not lower_raw.is_empty():
			branches.append_array(_split_in_bounds(lower_raw, x_min, x_max, y_min, y_max))
		return {"ok": true, "equation_type": "conic", "branches": branches}


static func _split_in_bounds(
	raw_points: PackedVector2Array,
	x_min: float,
	x_max: float,
	y_min: float,
	y_max: float
) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var current := PackedVector2Array()

	for pt in raw_points:
		var inside: bool = (pt.x >= x_min and pt.x <= x_max and pt.y >= y_min and pt.y <= y_max)
		if inside:
			current.append(pt)
		elif current.size() >= 2:
			result.append(current)
			current = PackedVector2Array()
		else:
			current.clear()

	if current.size() >= 2:
		result.append(current)

	return result


static func _fail(message: String) -> Dictionary:
	return {
		"valid": false,
		"error": message,
		"equation_type": "",
		"coefficients": {},
		"branches": [] as Array[PackedVector2Array],
		"points": PackedVector2Array(),
	}
