
extends Node2D

@export var player: CharacterBody2D
@export var follow_speed: float = 5.0

@onready var camera: Camera2D = $Camera2D

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	var target_x = player.global_position.x

	global_position.x = lerp(
		global_position.x,
		target_x,
		1.0 - exp(-follow_speed * delta)
	)

	update_boundaries()


func update_boundaries() -> void:
	var half_width = get_viewport_rect().size.x / (2.0 * camera.zoom.x)

	var min_x = -INF
	var max_x = INF

	var left_ray = camera.get_node("LeftRay") as RayCast2D
	var right_ray = camera.get_node("RightRay") as RayCast2D

	left_ray.force_raycast_update()
	right_ray.force_raycast_update()

	if left_ray.is_colliding():
		min_x = left_ray.get_collision_point().x + half_width

	if right_ray.is_colliding():
		max_x = right_ray.get_collision_point().x - half_width

	camera.global_position.x = clamp(
		global_position.x,
		min_x,
		max_x
	)
