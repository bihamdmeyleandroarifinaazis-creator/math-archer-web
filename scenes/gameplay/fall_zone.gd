@tool
extends Area2D

@export var lebar_area: float = 1200.0:
	set(value):
		lebar_area = value
		if is_node_ready():
			_update_area()

@export var tinggi_area: float = 60.0:
	set(value):
		tinggi_area = value
		if is_node_ready():
			_update_area()

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_update_area()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


func _update_area() -> void:
	if collision_shape == null:
		return

	var rect_shape: RectangleShape2D
	if collision_shape.shape is RectangleShape2D and collision_shape.shape.resource_local_to_scene:
		rect_shape = collision_shape.shape as RectangleShape2D
	else:
		rect_shape = RectangleShape2D.new()
		rect_shape.resource_local_to_scene = true
		collision_shape.shape = rect_shape

	rect_shape.size = Vector2(lebar_area, tinggi_area)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("trigger_fall_and_die"):
		body.trigger_fall_and_die()
