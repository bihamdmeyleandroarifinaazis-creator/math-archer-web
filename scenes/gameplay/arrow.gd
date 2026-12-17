extends Area2D

signal arrow_hit_target(target_node: Node)
signal arrow_hit_obstacle(obstacle_node: Node)
signal arrow_finished(hit_something: bool)

@export var speed: float = 420.0
@export var stick_duration_on_obstacle: float = 0.8

@onready var sprite: Sprite2D = $Sprite2D

var _path_points: PackedVector2Array = PackedVector2Array()
var _current_index: int = 0
var _is_moving: bool = false
var _has_hit: bool = false


func _ready() -> void:
	area_entered.connect(_on_collider_entered)
	body_entered.connect(_on_collider_entered)
	queue_redraw()


func _draw() -> void:
	# Gambar panah bawaan otomatis muncul jika Sprite2D belum diberi tekstur
	if sprite != null and sprite.texture != null:
		return

	var shaft_color := Color(0.25, 0.16, 0.08, 1.0)
	var head_color := Color(0.85, 0.18, 0.18, 1.0)
	var feather_color := Color(0.18, 0.55, 0.85, 1.0)

	# Batang panah
	draw_line(Vector2(-14, 0), Vector2(10, 0), shaft_color, 3.0, true)
	# Ujung mata panah (segitiga menghadap kanan)
	var tip := PackedVector2Array([Vector2(15, 0), Vector2(6, -5), Vector2(6, 5)])
	draw_colored_polygon(tip, head_color)
	# Bulu ekor panah
	draw_line(Vector2(-14, 0), Vector2(-18, -4), feather_color, 2.0, true)
	draw_line(Vector2(-14, 0), Vector2(-18, 4), feather_color, 2.0, true)


func launch(screen_points: PackedVector2Array) -> void:
	if screen_points.size() < 2:
		arrow_finished.emit(false)
		queue_free()
		return

	_path_points = screen_points
	_current_index = 0
	_has_hit = false
	_is_moving = true

	position = _path_points[0]
	var initial_dir: Vector2 = _path_points[1] - _path_points[0]
	if initial_dir.length_squared() > 0.0001:
		rotation = initial_dir.angle()


func _physics_process(delta: float) -> void:
	if not _is_moving or _has_hit:
		return

	var remaining_dist: float = speed * delta

	while remaining_dist > 0.0 and _current_index < _path_points.size() - 1:
		var next_pt: Vector2 = _path_points[_current_index + 1]
		var to_next: Vector2 = next_pt - position
		var dist: float = to_next.length()

		if dist > 0.0001:
			rotation = to_next.angle()

		if dist <= remaining_dist:
			position = next_pt
			remaining_dist -= dist
			_current_index += 1
		else:
			position += to_next.normalized() * remaining_dist
			remaining_dist = 0.0

	if _current_index >= _path_points.size() - 1:
		_is_moving = false
		arrow_finished.emit(false)
		queue_free()


func _on_collider_entered(collider: Node) -> void:
	if _has_hit or not _is_moving:
		return

	if collider.is_in_group("target"):
		_has_hit = true
		_is_moving = false
		set_deferred("monitoring", false)
		arrow_hit_target.emit(collider)

		# Jika node target sudah punya script Cabang D, serahkan pemicu ke target;
		# jika belum (misal saat pengetesan awal), langsung pancarkan sinyal menang.
		if collider.has_method("hit_by_arrow"):
			collider.hit_by_arrow(self)
		else:
			EventBus.level_won.emit()

		arrow_finished.emit(true)

	elif collider.is_in_group("obstacle"):
		_has_hit = true
		_is_moving = false
		set_deferred("monitoring", false)
		arrow_hit_obstacle.emit(collider)

		if collider.has_method("on_arrow_blocked"):
			collider.on_arrow_blocked(self)

		arrow_finished.emit(true)
		await get_tree().create_timer(stick_duration_on_obstacle).timeout
		if is_instance_valid(self):
			queue_free()
