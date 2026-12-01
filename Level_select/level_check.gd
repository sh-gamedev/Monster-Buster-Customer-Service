extends Label

const COMPLETION_FILE := "res://shift_1_completed.cfg"

func _ready() -> void:
	visible = FileAccess.file_exists(COMPLETION_FILE)
