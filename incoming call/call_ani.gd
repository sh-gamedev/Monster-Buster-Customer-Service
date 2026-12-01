extends AnimatedSprite2D

@export var animation_name: String = "default"

var shader_material: ShaderMaterial


func _ready():
	play(animation_name)

	shader_material = material as ShaderMaterial

	if shader_material == null:
		push_warning("Assign a ShaderMaterial!")
		return

	shader_material.set_shader_parameter("hovered", false)


func _process(_delta):
	if shader_material == null:
		return

	if sprite_frames == null:
		return

	var texture := sprite_frames.get_frame_texture(animation, frame)

	if texture == null:
		return

	var mouse_local := to_local(get_global_mouse_position())
	var half_size := texture.get_size() * 0.5

	if not centered:
		half_size = Vector2.ZERO

	var rect := Rect2(
		-half_size,
		texture.get_size()
	) if centered else Rect2(Vector2.ZERO, texture.get_size())

	var hovered := rect.has_point(mouse_local)

	shader_material.set_shader_parameter("hovered", hovered)
