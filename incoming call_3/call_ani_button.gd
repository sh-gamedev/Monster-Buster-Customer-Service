extends TextureButton

@export_file("*.tscn") var room_path: String

var target_viewport: SubViewport
var current_room: Node


func _ready():
	modulate.a = 0.01

	target_viewport = find_viewport(get_tree().root)
	pressed.connect(change_room)


func find_viewport(node: Node) -> SubViewport:
	if node is SubViewport and node.name == "SubViewport":
		return node

	for child in node.get_children():
		var result = find_viewport(child)
		if result:
			return result

	return null


func change_room():
	if target_viewport == null:
		push_error("SubViewport not found!")
		return

	var packed_scene := load(room_path) as PackedScene

	if packed_scene == null:
		push_error("Invalid room path!")
		return

	var new_room := packed_scene.instantiate()

	target_viewport.add_child(new_room)

	if current_room:
		current_room.queue_free()

	current_room = new_room
