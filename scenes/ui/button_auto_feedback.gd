extends Node

@export_group("Animasi Klik")
@export var aktifkan_animasi: bool = true
@export_range(0.80, 0.98, 0.01) var skala_tekan: float = 0.92
@export_range(0.03, 0.25, 0.01) var durasi_animasi: float = 0.07

@export_group("Sound Effect Klik")
@export var aktifkan_sfx: bool = true
@export var click_sfx: AudioStream
@export_range(-24.0, 6.0, 0.5) var volume_db: float = 0.0

@export_group("Cakupan & Pengecualian")
## Matikan agar hanya memengaruhi tombol milik .tscn ini saja (tidak menembus sub-scene lain)
@export var termasuk_subscene: bool = false
## Tarik tombol tertentu ke sini jika sudah punya animasi buatan sendiri yang tidak terdeteksi otomatis
@export var abaikan_animasi: Array[BaseButton] = []
## Tarik tombol tertentu ke sini jika sudah punya SFX di dalam script lain (misal buatan teman)
@export var abaikan_sfx: Array[BaseButton] = []

var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_player.max_polyphony = 4
	_sfx_player.volume_db = volume_db
	add_child(_sfx_player)

	# Pakai call_deferred supaya _ready() seluruh node dan koneksi sinyal bawaan selesai lebih dulu
	call_deferred("_pasang_ke_semua_tombol")


func _pasang_ke_semua_tombol() -> void:
	var target_root := get_parent()
	if target_root == null:
		return

	var owned_only: bool = not termasuk_subscene
	var daftar_tombol := target_root.find_children("*", "BaseButton", true, owned_only)
	var root_sudah_punya_sfx: bool = _induk_sudah_punya_sfx(target_root)

	for node in daftar_tombol:
		var btn := node as BaseButton
		if btn == null:
			continue

		if aktifkan_animasi and not _sudah_punya_animasi(btn):
			_pasang_animasi(btn)

		if aktifkan_sfx and click_sfx != null and not root_sudah_punya_sfx and not _sudah_punya_sfx(btn):
			_pasang_sfx(btn)


func _induk_sudah_punya_sfx(root_node: Node) -> bool:
	# Deteksi kalau script induk .tscn (seperti overlay) sudah diisi properti click_sfx-nya
	if "click_sfx" in root_node and root_node.get("click_sfx") != null:
		return true
	return false


func _sudah_punya_animasi(btn: BaseButton) -> bool:
	if btn.has_meta("_auto_anim_bound") or btn.has_meta("skip_click_anim"):
		return true
	if btn.is_in_group("no_click_anim") or abaikan_animasi.has(btn):
		return true
	# Punya AnimationPlayer di dalam tombol
	if btn.find_children("*", "AnimationPlayer", true, false).size() > 0:
		return true
	# Sinyal button_down sudah dipakai script lain untuk animasi tekan
	if btn.button_down.get_connections().size() > 0:
		return true
	return false


func _sudah_punya_sfx(btn: BaseButton) -> bool:
	if btn.has_meta("_auto_sfx_bound") or btn.has_meta("skip_click_sfx"):
		return true
	if btn.is_in_group("no_click_sfx") or abaikan_sfx.has(btn):
		return true
	# Punya AudioStreamPlayer langsung di bawah tombol
	if btn.find_children("*", "AudioStreamPlayer", true, false).size() > 0:
		return true
	if btn.find_children("*", "AudioStreamPlayer2D", true, false).size() > 0:
		return true
	# Sinyal pressed / button_down sudah tersambung langsung ke AudioStreamPlayer
	for sig in [btn.pressed, btn.button_down]:
		for conn in sig.get_connections():
			var obj = conn["callable"].get_object()
			if obj is AudioStreamPlayer or obj is AudioStreamPlayer2D:
				return true
	return false


func _pasang_animasi(btn: BaseButton) -> void:
	btn.set_meta("_auto_anim_bound", true)
	btn.set_meta("_base_scale", btn.scale)

	btn.button_down.connect(func(): _anim_tekan(btn))
	btn.button_up.connect(func(): _anim_lepas(btn))
	btn.mouse_exited.connect(func(): _anim_lepas(btn))


func _pasang_sfx(btn: BaseButton) -> void:
	btn.set_meta("_auto_sfx_bound", true)
	btn.pressed.connect(func():
		if btn.disabled or click_sfx == null:
			return
		_sfx_player.stream = click_sfx
		_sfx_player.volume_db = volume_db
		_sfx_player.play()
	)


func _anim_tekan(btn: BaseButton) -> void:
	if btn.disabled or not is_instance_valid(btn):
		return
	_hentikan_tween_lama(btn)
	btn.pivot_offset = btn.size * 0.5
	var base_scale: Vector2 = btn.get_meta("_base_scale", Vector2.ONE)

	var tw := btn.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	btn.set_meta("_click_tween", tw)
	tw.tween_property(btn, "scale", base_scale * skala_tekan, durasi_animasi).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _anim_lepas(btn: BaseButton) -> void:
	if not is_instance_valid(btn):
		return
	_hentikan_tween_lama(btn)
	btn.pivot_offset = btn.size * 0.5
	var base_scale: Vector2 = btn.get_meta("_base_scale", Vector2.ONE)

	var tw := btn.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	btn.set_meta("_click_tween", tw)
	tw.tween_property(btn, "scale", base_scale, durasi_animasi * 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hentikan_tween_lama(btn: BaseButton) -> void:
	if btn.has_meta("_click_tween"):
		var old_tw = btn.get_meta("_click_tween")
		if old_tw is Tween and old_tw.is_valid():
			old_tw.kill()
