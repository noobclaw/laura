shader_type canvas_item;
render_mode unshaded;

uniform float height_ratio = 1.0;

void fragment() {
	float natural = max(height_ratio, 0.65);
	float fixed_top = 0.27;
	float join = fixed_top / natural;
	float y = UV.y * natural;
	if (UV.y > join) {
		y = fixed_top + (1.0-fixed_top) * (UV.y-join) / (1.0-join);
	}
	vec4 sampled = texture(TEXTURE, vec2(UV.x, clamp(y, 0.0, 1.0)));
	COLOR = sampled;
}
