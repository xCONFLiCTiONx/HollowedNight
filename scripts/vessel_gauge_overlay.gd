extends Control
class_name VesselGaugeOverlay

## Draws razor-sharp anti-aliased radial HULL & AEGIS status arcs inside the
## hollow core of the hud_vessel_crest astrolabe medallion.

@export var hull_ratio := 0.88
@export var aegis_ratio := 0.74
@export var hud_zoom := 1.30


func _draw() -> void:
	var center := size * 0.5
	var r_outer := minf(size.x, size.y) * 0.305
	var stroke_scale := clampf(hud_zoom, 0.85, 1.85)
	var r_inner := r_outer - (6.2 * stroke_scale)

	# Subtle backing track rings
	draw_arc(center, r_outer, -PI * 0.80, PI * 0.80, 48, Color(0.18, 0.24, 0.38, 0.45), 2.3 * stroke_scale, true)
	draw_arc(center, r_inner, -PI * 0.80, PI * 0.80, 48, Color(0.16, 0.22, 0.35, 0.40), 2.0 * stroke_scale, true)

	# Luminous Aegis arc (pale ice-cyan)
	var span_total := PI * 1.60
	draw_arc(center, r_outer, -PI * 0.80, -PI * 0.80 + span_total * aegis_ratio, 48, Color(0.56, 0.78, 1.0, 0.92), 2.7 * stroke_scale, true)

	# Luminous Hull arc (warm moon-ivory)
	draw_arc(center, r_inner, -PI * 0.80, -PI * 0.80 + span_total * hull_ratio, 48, Color(0.96, 0.94, 0.89, 0.90), 2.3 * stroke_scale, true)
