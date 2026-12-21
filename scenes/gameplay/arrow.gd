extends Area2D

@export var speed: float = 379.0

var _path: PackedVector2Array = PackedVector2Array()
var _target_idx: int = 1
var _is_flying: bool = false
var _exclude_rids: Array[RID] = []


func _ready() -> void:
	monitoring = true
	monitorable = true
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func launch(screen_path: PackedVector2Array) -> void:
	if screen_path.size() < 2:
		queue_free()
		return

	_collect_player_rids()
	_path = screen_path
	position = _path[0]
	_target_idx = 1
	rotation = (_path[1] - _path[0]).angle()
	_is_flying = true
	visible = true
	print("[ARROW] Meluncur dari: ", position, " -> ujung: ", _path[_path.size() - 1])


func _collect_player_rids() -> void:
	_exclude_rids.clear()
	var root := get_tree().current_scene
	if root == null:
		return
	for node in root.find_children("*", "CharacterBody2D", true, false):
		if node is CollisionObject2D:
			_exclude_rids.append(node.get_rid())


func _physics_process(delta: float) -> void:
	if not _is_flying:
		return

	var old_global_pos: Vector2 = global_position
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

	var new_global_pos: Vector2 = global_position
	if old_global_pos.distance_squared_to(new_global_pos) > 0.01:
		var space_state := get_world_2d().direct_space_state
		var query := PhysicsRayQueryParameters2D.create(old_global_pos, new_global_pos, collision_mask)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		query.exclude = _exclude_rids

		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var collider = hit["collider"]
			if collider is Node and _is_blocking_body(collider):
				global_position = hit["position"]
				_handle_blocked_by(collider)
				return

	if _target_idx >= _path.size():
		print("[ARROW] Sampai ujung lintasan.")
		_is_flying = false
		queue_free()


func _is_blocking_body(body: Node) -> bool:
	if body.is_in_group("player") or body is CharacterBody2D:
		return false
	return (
		body.is_in_group("obstacle")
		or body.is_in_group("platform")
		or body is StaticBody2D
		or body is TileMapLayer
	)


func _handle_blocked_by(body: Node) -> void:
	if not _is_flying:
		return
	print("[ARROW] Nabrak penghalang: ", body.name)
	_is_flying = false
	if body.has_method("on_arrow_blocked"):
		body.on_arrow_blocked(self)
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
	if _is_blocking_body(body):
		_handle_blocked_by(body)
