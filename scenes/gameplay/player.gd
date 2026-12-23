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
var _shoot_up_scale_ratio: float = 1.0


func _ready() -> void:
	add_to_group("player")
	EventBus.dpad_direction_changed.connect(_on_dpad_direction_changed)

	# Paksa animasi shoot, shoot_up, dan fall tidak looping supaya tidak pernah bikin karakter macet
	if sprite.sprite_frames != null:
		for anim in ["shoot", "shoot_up", "fall"]:
			if sprite.sprite_frames.has_animation(anim):
				sprite.sprite_frames.set_animation_loop(anim, false)

	_base_scale = sprite.scale
	_hitung_rasio_animasi()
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


func play_shoot_animation(shoot_dir: Vector2 = Vector2.RIGHT) -> void:
	if is_dead:
		return

	var anim_name: String = "shoot"

	# Jika arah tembakan menukik tajam ke atas (seperti x = c) dan animasi shoot_up tersedia
	if shoot_dir.y <= -0.85 and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("shoot_up"):
		anim_name = "shoot_up"

	is_shooting = true
	_shoot_lock_timer = _hitung_durasi_animasi(anim_name) + 0.15
	sprite.stop()
	sprite.play(anim_name)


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
	var origin_global := Vector2(global_position.x, arrow_spawn.global_position.y)
	return grid_node.screen_to_math(grid_node.to_local(origin_global))


func _on_animation_finished() -> void:
	if sprite.animation == "shoot" or sprite.animation == "shoot_up":
		is_shooting = false
		sprite.play("idle")
	elif sprite.animation == "fall":
		EventBus.game_over_triggered.emit("terjatuh")


func _on_dpad_direction_changed(dir: Vector2) -> void:
	dpad_direction = dir


func _hitung_durasi_animasi(anim_name: String) -> float:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim_name):
		return 0.5
	var fps: float = sprite.sprite_frames.get_animation_speed(anim_name)
	var count: int = sprite.sprite_frames.get_frame_count(anim_name)
	if fps <= 0.0 or count <= 0:
		return 0.5
	return float(count) / fps


func _hitung_rasio_animasi() -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation("idle"):
		return
	var idle_tex: Texture2D = sprite.sprite_frames.get_frame_texture("idle", 0)
	if idle_tex == null:
		return

	if sprite.sprite_frames.has_animation("jump"):
		var jump_tex: Texture2D = sprite.sprite_frames.get_frame_texture("jump", 0)
		if jump_tex != null and jump_tex.get_height() > 0:
			_jump_scale_ratio = float(idle_tex.get_height()) / float(jump_tex.get_height())

	if sprite.sprite_frames.has_animation("shoot_up"):
		var up_tex: Texture2D = sprite.sprite_frames.get_frame_texture("shoot_up", 0)
		if up_tex != null and up_tex.get_height() > 0:
			_shoot_up_scale_ratio = float(idle_tex.get_height()) / float(up_tex.get_height())


func _on_animation_changed() -> void:
	if sprite.animation == "jump":
		sprite.scale = _base_scale * _jump_scale_ratio
	elif sprite.animation == "shoot_up":
		sprite.scale = _base_scale * _shoot_up_scale_ratio
	else:
		sprite.scale = _base_scale
