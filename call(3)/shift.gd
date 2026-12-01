
extends Button

@export_file("*.tscn") var room_path: String
@export_file("*.tscn") var next_3d_scene_path: String

@export var movement_speed: float = 0.3

@export var start_position: Vector3 = Vector3(0.792, 0.806, -0.594)
@export var end_position: Vector3 = Vector3(0.792, 0.753, -0.234)

var target_viewport: SubViewport
var target_canvas: CanvasLayer
var target_mesh: MeshInstance3D

var current_room: Node
var animation_running := false


func _ready():
	target_viewport = find_viewport(get_tree().root)

	if target_viewport:
		target_canvas = find_canvas_layer(target_viewport)
		target_mesh = find_mesh(target_viewport)

	pressed.connect(change_room)


func find_viewport(node: Node) -> SubViewport:
	if node is SubViewport and node.name == "SubViewport":
		return node

	for child in node.get_children():
		var result = find_viewport(child)
		if result:
			return result

	return null


func find_canvas_layer(node: Node) -> CanvasLayer:
	for child in node.get_children():
		if child is CanvasLayer:
			return child

		var result = find_canvas_layer(child)
		if result:
			return result

	return null


func find_mesh(node: Node) -> MeshInstance3D:
	for child in node.get_children():
		if child is MeshInstance3D:
			return child

		var result = find_mesh(child)
		if result:
			return result

	return null


func change_room():
	if animation_running:
		return

	if target_viewport == null:
		push_error("SubViewport not found!")
		return

	if target_mesh == null:
		push_error("MeshInstance3D not found!")
		return

	animation_running = true
	disabled = true

	# Hide CanvasLayer
	if target_canvas:
		target_canvas.hide()

	# Load room inside SubViewport
	if room_path != "":
		var packed_scene := load(room_path) as PackedScene

		if packed_scene == null:
			push_error("Invalid room path!")
			return

		var new_room := packed_scene.instantiate()
		target_viewport.add_child(new_room)

		if current_room:
			current_room.queue_free()

		current_room = new_room

	# Set starting position
	target_mesh.position = start_position

	# Calculate duration based on speed
	var distance := start_position.distance_to(end_position)
	var duration := distance / maxf(movement_speed, 0.001)

	# Smooth movement
	var tween := create_tween()
	tween.tween_property(
		target_mesh,
		"position",
		end_position,
		duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await tween.finished

	# Load next 3D scene OUTSIDE SubViewport
	if next_3d_scene_path != "":
		var packed_scene := load(next_3d_scene_path) as PackedScene

		if packed_scene == null:
			push_error("Invalid next 3D scene path!")
			return

		var new_scene := packed_scene.instantiate()

		get_tree().current_scene.add_child(new_scene)
