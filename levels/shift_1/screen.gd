extends MeshInstance3D

@onready var viewport: SubViewport = $"../SubViewport"

func _ready():
	var mat = StandardMaterial3D.new()

	mat.albedo_texture = viewport.get_texture()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	material_override = mat

	await get_tree().process_frame
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
