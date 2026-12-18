extends Area2D

@export var speed: float = 379


var _path: PackedVector2Array = PackedVector2Array()
var _target_idx: int = 1
var _is_flying: bool = false


func _ready() -> void:
	monitoring = true
	monitorable = true
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func launch(screen_path: PackedVector2Array) -> void:
	if screen_path.size() < 2:
		queue_free()
		return

	_path = screen_path
	position = _path[0]
	_target_idx = 1
	rotation = (_path[1] - _path[0]).angle()
	_is_flying = true
	visible = true
	print("[ARROW] Meluncur dari: ", position, " -> ujung: ", _path[_path.size() - 1])


func _physics_process(delta: float) -> void:
	if not _is_flying:
		return

	var sisa_gerak: float = speed * delta
	while sisa_gerak > 0.0 and _target_idx < _path.size():
		var target_pt: Vector2 = _path[_target_idx]
		var diff: Vector2 = target_pt - position
		var dist: float = diff.length()

		if dist > 0.001:
			rotation = diff.angle()

		if dist <= sisa_gerak:
			position = target_pt
			sisa_gerak -= dist
			_target_idx += 1
		else:
			position += diff.normalized() * sisa_gerak
			sisa_gerak = 0.0

	if _target_idx >= _path.size():
		print("[ARROW] Sampai ujung lintasan.")
		_is_flying = false
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if not _is_flying:
		return
	if area.is_in_group("target"):
		print("[ARROW] Kena Target!")
		_is_flying = false
		if area.has_method("hit_by_arrow"):
			area.hit_by_arrow(self)
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if not _is_flying:
		return
	if body.is_in_group("player") or body.is_in_group("platform"):
		return
	if body.is_in_group("obstacle"):
		print("[ARROW] Nabrak Obstacle!")
		_is_flying = false
		if body.has_method("on_arrow_blocked"):
			body.on_arrow_blocked(self)
		queue_free()
