
extends Camera3D

@export_group("Mouse Movement")
@export var mouse_range: float = 0.07
@export var mouse_smoothness: float = 6.0
@export var mouse_sensitivity: float = 0.0005

@export_group("3D Screen Interaction")
@export var screen_mesh: MeshInstance3D
@export var sub_viewport: SubViewport
@export var interaction_distance: float = 5.0

var start_position: Vector3

var mouse_offset := Vector2.ZERO
var target_offset := Vector2.ZERO


func _ready():
	start_position = position
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	center_cursor.call_deferred()


func center_cursor():
	var viewport_size = get_viewport().get_visible_rect().size
	var center = viewport_size / 2.0
	Input.warp_mouse(center)


func _input(event):
	if event is InputEventMouseMotion:
		target_offset.x = clamp(
			target_offset.x + event.relative.x * mouse_sensitivity,
			-mouse_range,
			mouse_range
		)

		target_offset.y = clamp(
			target_offset.y - event.relative.y * mouse_sensitivity,
			-mouse_range,
			mouse_range
		)

	if event is InputEventMouse:
		interact_with_screen(event)


func interact_with_screen(event: InputEventMouse):

	if screen_mesh == null or sub_viewport == null:
		return

	var plane = screen_mesh.mesh as PlaneMesh

	if plane == null:
		return

	var mouse_pos = get_viewport().get_mouse_position()

	var ray_origin = project_ray_origin(mouse_pos)
	var ray_direction = project_ray_normal(mouse_pos)

	var transform = screen_mesh.global_transform

	# PlaneMesh faces local Y
	var normal = transform.basis.y.normalized()

	var denominator = ray_direction.dot(normal)

	if abs(denominator) < 0.0001:
		return

	var distance = (transform.origin - ray_origin).dot(normal) / denominator

	if distance < 0.0 or distance > interaction_distance:
		return

	# Get intersection
	var hit_position = ray_origin + ray_direction * distance

	# Convert to local PlaneMesh coordinates
	var local_pos = transform.affine_inverse() * hit_position

	# PlaneMesh uses X and Z dimensions
	var uv = Vector2(
		0.5 + local_pos.x / plane.size.x,
		0.5 + local_pos.z / plane.size.y
	)

	if uv.x < 0.0 or uv.x > 1.0:
		return

	if uv.y < 0.0 or uv.y > 1.0:
		return

	# Convert to viewport pixels
	var viewport_pos = uv * Vector2(sub_viewport.size)

	# Forward mouse event
	var forwarded = event.duplicate() as InputEventMouse
	forwarded.position = viewport_pos
	forwarded.global_position = viewport_pos

	sub_viewport.push_input(forwarded, true)


func _process(delta):
	mouse_offset = mouse_offset.lerp(
		target_offset,
		mouse_smoothness * delta
	)

	target_offset = target_offset.lerp(
		Vector2.ZERO,
		2.0 * delta
	)

	position = start_position + Vector3(
		mouse_offset.x,
		mouse_offset.y,
		0.0
	)
