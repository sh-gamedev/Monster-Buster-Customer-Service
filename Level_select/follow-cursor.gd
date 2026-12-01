extends Sprite2D

@export var follow_speed: float = 20.0

func _process(delta: float) -> void:
	var mouse_position = get_global_mouse_position()
	global_position = global_position.move_toward(
		mouse_position,
		follow_speed * 1000.0 * delta
	)
