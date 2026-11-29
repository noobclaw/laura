shader_type canvas_item;
render_mode unshaded;
uniform float height_ratio = 1.0;
varying vec4 scene_tint;
void vertex() {
	scene_tint = COLOR;
}
void fragment() {
	vec2 uv = UV;
	float y = uv.y * height_ratio;
	uv.y = y <= 0.72 ? y : mix(0.72, 1.0, (y - 0.72) / max(0.01, height_ratio - 0.72));
	COLOR = texture(TEXTURE, uv) * scene_tint;
}
