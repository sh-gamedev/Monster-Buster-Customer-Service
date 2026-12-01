
extends MeshInstance3D

@export var viewport_path: NodePath

func _ready():
	var viewport = get_node_or_null(viewport_path) as SubViewport

	if viewport == null:
		push_error("SubViewport not found! Check viewport_path.")
		return

	var plane = PlaneMesh.new()
	plane.size = Vector2(2, 2)
	mesh = plane

	var material = StandardMaterial3D.new()
	material.albedo_texture = viewport.get_texture()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	material_override = material
