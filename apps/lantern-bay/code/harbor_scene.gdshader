shader_type canvas_item;
render_mode unshaded;
uniform float motion_time=0.0;
uniform float height_ratio = 1.0;
varying vec4 scene_tint;
void vertex() {
	scene_tint = COLOR;
}
void fragment() {
	vec2 uv = UV;
	float y = uv.y * height_ratio;
	uv.y = y <= 0.72 ? y : mix(0.72, 1.0, (y - 0.72) / max(0.01, height_ratio - 0.72));
	uv.x += sin(motion_time*.6+uv.y*16.0)*0.0006*smoothstep(.65,.75,uv.y);
	COLOR = texture(TEXTURE, uv) * scene_tint;
}
