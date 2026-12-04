shader_type canvas_item;

uniform float twinkle_speed : hint_range(0.1, 3.0) = 0.85;
uniform float twinkle_strength : hint_range(0.0, 0.6) = 0.24;

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	float peak = max(col.r, max(col.g, col.b));
	// Only twinkle distinct bright star pinpoints, keep dark sky steady
	float star_mask = smoothstep(0.42, 0.78, peak);
	float cell_phase = fract(sin(dot(floor(UV * 160.0), vec2(12.9898, 78.233))) * 43758.5453) * 6.28318;
	float wave = 0.5 + 0.5 * sin(TIME * twinkle_speed + cell_phase);
	float boost = 1.0 + (wave - 0.5) * 2.0 * twinkle_strength * star_mask;
	COLOR = vec4(col.rgb * boost, col.a) * COLOR;
}
