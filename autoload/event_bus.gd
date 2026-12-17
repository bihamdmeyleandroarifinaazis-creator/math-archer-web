extends Node

# Kontrak sinyal komunikasi antara UI dan Gameplay.
# Anotasi di bawah menghilangkan peringatan kuning "unused_signal" di Godot.

@warning_ignore("unused_signal")
signal equation_submitted(equation_text: String)

@warning_ignore("unused_signal")
signal equation_error(error_message: String)

@warning_ignore("unused_signal")
signal dpad_direction_changed(dir: Vector2)

@warning_ignore("unused_signal")
signal level_loaded(level_data: Dictionary)

@warning_ignore("unused_signal")
signal level_won()

@warning_ignore("unused_signal")
signal game_over_triggered(reason: String)

@warning_ignore("unused_signal")
signal retry_level_requested()

@warning_ignore("unused_signal")
signal next_level_requested()

@warning_ignore("unused_signal")
signal game_state_changed(new_state: int)
