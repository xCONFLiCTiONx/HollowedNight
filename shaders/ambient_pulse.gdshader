shader_type canvas_item;
render_mode blend_add;

uniform float speed : hint_range(0.1, 4.0) = 0.9;
uniform float phase : hint_range(0.0, 6.28318) = 0.0;
uniform float min_factor : hint_range(0.2, 1.0) = 0.72;
uniform float max_factor : hint_range(0.5, 1.8) = 1.12;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float t = 0.5 + 0.5 * sin(TIME * speed + phase);
	float mult = mix(min_factor, max_factor, t);
	COLOR = vec4(tex.rgb * COLOR.rgb, tex.a * COLOR.a * mult);
}
