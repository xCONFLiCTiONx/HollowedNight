shader_type canvas_item;

uniform float sway_amplitude : hint_range(0.0, 16.0) = 5.5;
uniform float sway_speed : hint_range(0.1, 3.0) = 1.05;
uniform float phase_offset : hint_range(0.0, 6.28318) = 0.0;

void vertex() {
	// UV.y = 1.0 is anchored root on cliff ledge; UV.y = 0.0 is spore crown
	float weight = clamp(1.0 - UV.y, 0.0, 1.0);
	weight = weight * weight;
	float wave = sin(TIME * sway_speed + phase_offset + UV.y * 1.8) * 0.72
		+ sin(TIME * (sway_speed * 1.73) + phase_offset * 1.4) * 0.28;
	VERTEX.x += wave * sway_amplitude * weight;
}
