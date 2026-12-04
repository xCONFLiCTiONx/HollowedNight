shader_type canvas_item;
render_mode blend_add;

uniform vec4 core_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.45, 0.76, 1.0, 0.85);
uniform float flow_speed : hint_range(0.5, 12.0) = 4.2;
uniform float intensity : hint_range(0.1, 2.5) = 1.15;

void fragment() {
	// UV.x: 0.0 at stern nozzle -> 1.0 at fading tail tip
	// UV.y: 0.0..1.0 across line width
	float cross_dist = abs(UV.y - 0.5) * 2.0;
	float radial_core = pow(clamp(1.0 - cross_dist, 0.0, 1.0), 2.2);
	float radial_halo = pow(clamp(1.0 - cross_dist, 0.0, 1.0), 0.9);
	float tail_fade = pow(clamp(1.0 - UV.x, 0.0, 1.0), 1.45);
	float head_ramp = smoothstep(0.0, 0.06, UV.x);
	float shimmer = 0.88 + 0.12 * sin(UV.x * 18.0 - TIME * flow_speed);

	vec3 rgb = mix(edge_color.rgb, core_color.rgb, radial_core);
	float alpha = (radial_halo * 0.45 + radial_core * 0.55) * tail_fade * head_ramp * shimmer * intensity;
	COLOR = vec4(rgb, clamp(alpha, 0.0, 1.0)) * COLOR;
}
