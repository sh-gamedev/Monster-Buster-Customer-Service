shader_type canvas_item;

uniform bool hovered = false;

void fragment() {
	vec4 col = texture(TEXTURE, UV);

	if (hovered) {
		col.rgb = vec3(1.0) - col.rgb;
	}

	COLOR = col;
}