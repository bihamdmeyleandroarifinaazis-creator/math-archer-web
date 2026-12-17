extends CharacterBody2D

@export var speed: float = 180.0
@export var jump_velocity: float = -340.0
@export var gravity: float = 900.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var arrow_spawn: Marker2D = $ArrowSpawnPoint

var is_dead: bool = false
var is_shooting: bool = false
var dpad_direction: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("player")
	# Hubungkan ke EventBus
	EventBus.dpad_direction_changed.connect(_on_dpad_direction_changed)
	EventBus.equation_submitted.connect(_on_equation_submitted)
	
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("idle")


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Terapkan Gravitasi jika tidak di tanah
	if not is_on_floor():
		velocity.y += gravity * delta
	
	if is_shooting:
		velocity.x = move_toward(velocity.x, 0, speed * delta * 2.0)
		move_and_slide()
		return

	# Baca input gerak (Keyboard + D-Pad)
	var input_dir: float = Input.get_axis("move_left", "move_right")
	if input_dir == 0.0 and dpad_direction.x != 0.0:
		input_dir = dpad_direction.x

	# Logika Melompat
	if (Input.is_action_just_pressed("jump") or dpad_direction.y < -0.5) and is_on_floor():
		velocity.y = jump_velocity
		sprite.play("jump")

	# Gerakan Horizontal
	if input_dir != 0.0:
		velocity.x = input_dir * speed
		sprite.flip_h = input_dir < 0.0
		# Balik arah spawn point panah jika menghadap kiri
		arrow_spawn.position.x = -absf(arrow_spawn.position.x) if sprite.flip_h else absf(arrow_spawn.position.x)
		
		if is_on_floor():
			sprite.play("walk")
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		if is_on_floor() and sprite.animation != "shoot":
			sprite.play("idle")

	# Jika melayang tanpa melompat (misal jatuh dari tepi)
	if not is_on_floor() and velocity.y > 50.0 and sprite.animation != "jump":
		sprite.play("jump")

	move_and_slide()


# Memicu jatuh & Game Over (Dipanggil saat jatuh ke FallZone / jurang)
func trigger_fall_and_die() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	sprite.play("fall")


func _on_animation_finished() -> void:
	if sprite.animation == "shoot":
		is_shooting = false
		sprite.play("idle")
	elif sprite.animation == "fall":
		# Begitu frame terakhir animasi fall selesai, kirim pemicu Game Over
		EventBus.game_over_triggered.emit("terjatuh")


func _on_dpad_direction_changed(dir: Vector2) -> void:
	dpad_direction = dir


func _on_equation_submitted(_equation_text: String) -> void:
	if is_dead or is_shooting:
		return
	is_shooting = true
	sprite.play("shoot")


# Mendapatkan posisi mulut busur dalam koordinat matematika grid
func get_arrow_spawn_math_pos(grid_node: Node2D) -> Vector2:
	return grid_node.screen_to_math(arrow_spawn.global_position)
