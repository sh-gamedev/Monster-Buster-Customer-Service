extends Button

@export_file("*.tscn") var next_room: String

func _ready() -> void:
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	if next_room.is_empty():
		push_error("No next room assigned!")
		return

	get_tree().change_scene_to_file(next_room)
