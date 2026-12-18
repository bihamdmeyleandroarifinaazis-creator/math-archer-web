extends Area2D

@onready var sprite: Sprite2D = $Sprite2D

var _sudah_kena: bool = false


func _ready() -> void:
	add_to_group("target")


# Dipanggil otomatis oleh arrow.gd saat panah mengenai target
func hit_by_arrow(_arrow: Node) -> void:
	if _sudah_kena:
		return
	_sudah_kena = true

	# Efek memantul singkat saat sasaran kena sebelum memunculkan Game Win
	var skala_awal: Vector2 = sprite.scale
	var tween := create_tween()
	tween.tween_property(sprite, "scale", skala_awal * 1.2, 0.08)
	tween.tween_property(sprite, "scale", skala_awal, 0.12)
	await tween.finished

	EventBus.level_won.emit()
