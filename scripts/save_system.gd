class_name SaveSystem
extends RefCounted

const SAVE_PATH: String = "user://save_data.json"

const DEFAULT_DATA: Dictionary = {
	"max_unlocked_level": 1,
	"bgm_volume": 1.0,
	"sfx_volume": 1.0,
	"is_muted": false,
}


static func load_data() -> Dictionary:
	var result: Dictionary = DEFAULT_DATA.duplicate(true)

	if not FileAccess.file_exists(SAVE_PATH):
		return result

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("SaveSystem: Gagal membaca file simpanan, memakai data bawaan.")
		return result

	var content: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(content)
	if parsed is Dictionary:
		for key in DEFAULT_DATA.keys():
			if parsed.has(key):
				result[key] = parsed[key]
	else:
		push_warning("SaveSystem: Format JSON rusak, memakai data bawaan.")

	return result


static func save_data(data: Dictionary) -> bool:
	var to_save: Dictionary = DEFAULT_DATA.duplicate(true)
	for key in DEFAULT_DATA.keys():
		if data.has(key):
			to_save[key] = data[key]

	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: Gagal membuka file untuk menyimpan data.")
		return false

	file.store_string(JSON.stringify(to_save, "\t"))
	file.close()
	return true


static func get_max_unlocked_level() -> int:
	var data: Dictionary = load_data()
	return max(1, int(data.get("max_unlocked_level", 1)))


static func unlock_level(level_number: int) -> int:
	var data: Dictionary = load_data()
	var current_max: int = max(1, int(data.get("max_unlocked_level", 1)))
	if level_number > current_max:
		data["max_unlocked_level"] = level_number
		save_data(data)
		return level_number
	return current_max


static func save_audio_settings(bgm_vol: float, sfx_vol: float, muted: bool) -> void:
	var data: Dictionary = load_data()
	data["bgm_volume"] = clampf(bgm_vol, 0.0, 1.0)
	data["sfx_volume"] = clampf(sfx_vol, 0.0, 1.0)
	data["is_muted"] = muted
	save_data(data)


static func reset_save() -> void:
	save_data(DEFAULT_DATA.duplicate(true))
