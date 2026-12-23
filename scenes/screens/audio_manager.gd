extends Node

const SETTINGS_PATH := "user://audio_settings.cfg"
const DEFAULT_BGM_VOLUME := 80.0
const DEFAULT_SFX_VOLUME := 100.0

const BGM_PATH := "res://assets/audio/bgm/bgm_forest.wav"
# Penyeimbang volume dasar lagu agar tidak menutupi SFX (-6.0 lebih lembut, 0.0 normal)
const BGM_BASE_DB := -6.0

var bgm_player: AudioStreamPlayer


func _ready() -> void:
	_load_and_apply_audio_settings()

	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "BgmPlayer"
	bgm_player.bus = "BGM" if AudioServer.get_bus_index("BGM") != -1 else "Master"
	bgm_player.volume_db = BGM_BASE_DB
	add_child(bgm_player)

	if BGM_PATH != "" and ResourceLoader.exists(BGM_PATH):
		var stream := load(BGM_PATH)
		if stream is AudioStream:
			bgm_player.stream = stream
			bgm_player.play()
	else:
		push_warning("File backsound belum ditemukan di: " + BGM_PATH)


func _load_and_apply_audio_settings() -> void:
	var bgm_vol := DEFAULT_BGM_VOLUME
	var sfx_vol := DEFAULT_SFX_VOLUME
	var is_muted := false

	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		bgm_vol = clampf(float(cfg.get_value("audio", "bgm_volume", DEFAULT_BGM_VOLUME)), 0.0, 100.0)
		sfx_vol = clampf(float(cfg.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 100.0)
		is_muted = bool(cfg.get_value("audio", "muted", false))

	_set_bus_volume_percent("BGM", bgm_vol)
	_set_bus_volume_percent("SFX", sfx_vol)
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, is_muted)


func _set_bus_volume_percent(bus_name: String, percent: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(percent, 0.0, 100.0)
	if clamped <= 0.01:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped / 100.0))
