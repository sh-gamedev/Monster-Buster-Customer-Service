
extends ProgressBar

@export var player: CharacterBody2D
@export var smooth_speed: float = 8.0

var target_health: float = 100.0

func _ready() -> void:
	min_value = 0
	show_percentage = false

	if player:
		max_value = player.max_health
		value = player.health
		target_health = player.health

		player.health_changed.connect(_on_health_changed)

func _process(delta: float) -> void:
	value = move_toward(
		value,
		target_health,
		smooth_speed * 100.0 * delta
	)

func _on_health_changed(current: int, maximum: int) -> void:
	max_value = maximum
	target_health = current
