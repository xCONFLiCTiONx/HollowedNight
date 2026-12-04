@tool
class_name SettingsGearIcon
extends Control

## Anti-aliased gothic-astrolabe 8-tooth gear glyph rendered procedurally
## so the Settings icon never depends on system emoji/symbol fonts.

@export var icon_color := Color(0.95, 0.94, 0.89, 0.94)
@export var accent_color := Color(0.56, 0.78, 1.0, 0.88)


func _draw() -> void:
	var center := size * 0.5
	var unit := minf(size.x, size.y)
	if unit <= 4.0:
		return

	var r_outer := unit * 0.255
	var r_inner := unit * 0.195
	var r_core := unit * 0.088
	var stroke := maxf(1.5, unit * 0.028)

	# 8 delicate astrolabe gear teeth
	for i in range(8):
		var ang := float(i) * TAU / 8.0
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(center + dir * r_inner, center + dir * r_outer, icon_color, stroke * 1.45, true)

	# Outer & core astrolabe rings
	draw_arc(center, r_inner, 0.0, TAU, 36, icon_color, stroke, true)
	draw_arc(center, r_core, 0.0, TAU, 24, accent_color, stroke * 0.9, true)
	draw_circle(center, maxf(1.5, unit * 0.026), icon_color)
