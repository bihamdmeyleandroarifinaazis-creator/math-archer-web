extends CharacterBody2D

@export var speed: float = 180.0
@export var jump_velocity: float = -460.0
@export var gravity: float = 900.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var arrow_spawn: Marker2D = $ArrowSpawnPoint

var is_dead: bool = false
var is_shooting: bool = false
var dpad_direction: Vector2 = Vector2.ZERO
var _shoot_lock_timer: float = 0.0
var _base_scale: Vector2 = Vector2.ONE
var _jump_scale_ratio: float = 1.0


func _ready() -> void:
	add_to_group("player")
	EventBus.dpad_direction_changed.connect(_on_dpad_direction_changed)

	# Paksa animasi shoot dan fall tidak looping supaya tidak pernah bikin karakter macet
	if sprite.sprite_frames != null:
		if sprite.sprite_frames.has_animation("shoot"):
			sprite.sprite_frames.set_animation_loop("shoot", false)
		if sprite.sprite_frames.has_animation("fall"):
			sprite.sprite_frames.set_animation_loop("fall", false)

	_base_scale = sprite.scale
	_hitung_rasio_jump()
	sprite.animation_changed.connect(_on_animation_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("idle")


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if not is_on_floor():
		velocity.y += gravity * delta

	if is_shooting:
		_shoot_lock_timer -= delta
		if _shoot_lock_timer <= 0.0:
			is_shooting = false
			sprite.play("idle")
		velocity.x = move_toward(velocity.x, 0, speed * delta * 4.0)
		move_and_slide()
		return

	# Input dari Keyboard + D-Pad layar
	var input_dir: float = Input.get_axis("move_left", "move_right")
	if input_dir == 0.0 and absf(dpad_direction.x) > 0.1:
		input_dir = signf(dpad_direction.x)

	if (Input.is_action_just_pressed("jump") or dpad_direction.y < -0.5) and is_on_floor():
		velocity.y = jump_velocity
		sprite.play("jump")

	if input_dir != 0.0:
		velocity.x = input_dir * speed
		sprite.flip_h = input_dir < 0.0
		arrow_spawn.position.x = -absf(arrow_spawn.position.x) if sprite.flip_h else absf(arrow_spawn.position.x)
		if is_on_floor():
			sprite.play("walk")
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		if is_on_floor():
			sprite.play("idle")

	if not is_on_floor() and velocity.y > 50.0 and sprite.animation != "jump":
		sprite.play("jump")

	move_and_slide()


func play_shoot_animation() -> void:
	if is_dead:
		return
	is_shooting = true
	_shoot_lock_timer = 0.8
	sprite.play("shoot")


func trigger_fall_and_die() -> void:
	if is_dead:
		return
	is_dead = true
	is_shooting = false
	velocity = Vector2.ZERO
	sprite.play("fall")


func get_facing_direction() -> float:
	return -1.0 if sprite.flip_h else 1.0


func get_arrow_spawn_math_pos(grid_node: Node2D) -> Vector2:
	return grid_node.screen_to_math(arrow_spawn.global_position)


func _on_animation_finished() -> void:
	if sprite.animation == "shoot":
		is_shooting = false
		sprite.play("idle")
	elif sprite.animation == "fall":
		EventBus.game_over_triggered.emit("terjatuh")


func _on_dpad_direction_changed(dir: Vector2) -> void:
	dpad_direction = dir


func _hitung_rasio_jump() -> void:
	if sprite.sprite_frames == null:
		return
	if sprite.sprite_frames.has_animation("idle") and sprite.sprite_frames.has_animation("jump"):
		var idle_tex: Texture2D = sprite.sprite_frames.get_frame_texture("idle", 0)
		var jump_tex: Texture2D = sprite.sprite_frames.get_frame_texture("jump", 0)
		if idle_tex != null and jump_tex != null and jump_tex.get_height() > 0:
			_jump_scale_ratio = float(idle_tex.get_height()) / float(jump_tex.get_height())


func _on_animation_changed() -> void:
	if sprite.animation == "jump":
		sprite.scale = _base_scale * _jump_scale_ratio
	else:
		sprite.scale = _base_scale
