@tool
extends Area2D

@export var target_name: String = "Target"

## Seret gambar target yang berbeda di tiap level (lonceng, lentera, kristal, dll.)
@export var target_texture: Texture2D:
	set(value):
		target_texture = value
		if is_node_ready():
			_update_visual()

@export var target_scale: Vector2 = Vector2(0.3, 0.3):
	set(value):
		target_scale = value
		if is_node_ready():
			_update_visual()

## Geser gambar jika pusat sasaran tidak pas di tengah file PNG
@export var sprite_offset: Vector2 = Vector2.ZERO:
	set(value):
		sprite_offset = value
		if is_node_ready():
			_update_visual()

@export_range(10.0, 60.0, 1.0) var collision_radius: float = 22.0:
	set(value):
		collision_radius = value
		if is_node_ready():
			_update_visual()

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _sudah_kena: bool = false


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("target")
	_update_visual()


func _update_visual() -> void:
	if sprite != null:
		if target_texture != null:
			sprite.texture = target_texture
		sprite.scale = target_scale
		sprite.position = sprite_offset

	if collision_shape != null:
		var circle: CircleShape2D
		if collision_shape.shape is CircleShape2D and collision_shape.shape.resource_local_to_scene:
			circle = collision_shape.shape as CircleShape2D
		else:
			circle = CircleShape2D.new()
			circle.resource_local_to_scene = true
			collision_shape.shape = circle
		circle.radius = collision_radius


func hit_by_arrow(_arrow: Node) -> void:
	if _sudah_kena:
		return
	_sudah_kena = true

	var skala_awal: Vector2 = sprite.scale
	var tween := create_tween()
	tween.tween_property(sprite, "scale", skala_awal * 1.2, 0.08)
	tween.tween_property(sprite, "scale", skala_awal, 0.12)
	await tween.finished

	EventBus.level_won.emit()
