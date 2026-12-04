class_name VfxManager
extends Node2D

## Spawns flat-2D HollowedNight-styled shockwave rings, additive spark bursts,
## and crisp Exo 2 floating combat/loot text.

var _rings: Array[Dictionary] = []
var _tex_mote: Texture2D
var _tex_glow: Texture2D
var _font_ui: Font


func _ready() -> void:
	_tex_mote = load("res://assets/vfx/vfx_mote_spark.png") as Texture2D
	_tex_glow = load("res://assets/vfx/vfx_soft_glow.png") as Texture2D
	_font_ui = load("res://assets/fonts/Exo2-Variable.ttf") as Font


func _process(delta: float) -> void:
	if _rings.is_empty():
		return
	var alive: Array[Dictionary] = []
	for r in _rings:
		r["t"] = float(r["t"]) + delta
		if float(r["t"]) < float(r["dur"]):
			alive.append(r)
	_rings = alive
	queue_redraw()


func _draw() -> void:
	for r in _rings:
		var frac := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - frac, 2.4)
		var rad := lerpf(float(r["r0"]), float(r["r1"]), ease_out)
		var col: Color = r["color"]
		col.a *= (1.0 - frac)
		var width := lerpf(float(r["w"]), 1.0, frac)
		draw_arc(r["pos"], rad, 0.0, TAU, 56, col, width, true)


func spawn_ring(world_pos: Vector2, r0: float, r1: float, dur: float, color: Color, width: float = 3.0) -> void:
	_rings.append({
		"pos": world_pos,
		"r0": r0,
		"r1": r1,
		"t": 0.0,
		"dur": dur,
		"color": color,
		"w": width,
	})


func spawn_burst(world_pos: Vector2, color: Color, count: int = 12, speed: float = 180.0, scale_mult: float = 1.0) -> void:
	if _tex_mote:
		var pts := CPUParticles2D.new()
		pts.position = world_pos
		pts.texture = _tex_mote
		pts.amount = count
		pts.one_shot = true
		pts.explosiveness = 0.92
		pts.lifetime = 0.45
		pts.spread = 180.0
		pts.gravity = Vector2.ZERO
		pts.initial_velocity_min = speed * 0.45
		pts.initial_velocity_max = speed
		pts.scale_amount_min = 0.14 * scale_mult
		pts.scale_amount_max = 0.34 * scale_mult
		pts.color = color
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		pts.material = mat
		pts.emitting = true
		add_child(pts)
		get_tree().create_timer(0.65).timeout.connect(pts.queue_free)

	if _tex_glow:
		var flash := Sprite2D.new()
		flash.position = world_pos
		flash.texture = _tex_glow
		flash.modulate = Color(color.r, color.g, color.b, 0.65)
		flash.scale = Vector2(0.55, 0.55) * scale_mult
		var fmat := CanvasItemMaterial.new()
		fmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		flash.material = fmat
		add_child(flash)
		var tw := create_tween()
		tw.tween_property(flash, "scale", Vector2(1.15, 1.15) * scale_mult, 0.24)
		tw.parallel().tween_property(flash, "modulate:a", 0.0, 0.24)
		tw.tween_callback(flash.queue_free)


func spawn_floating_text(world_pos: Vector2, text: String, color: Color = Color(0.96, 0.95, 0.90, 1.0), font_size: int = 15) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = world_pos + Vector2(-70.0, -24.0)
	lbl.custom_minimum_size = Vector2(140.0, 28.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_ui:
		lbl.add_theme_font_override("font", _font_ui)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	add_child(lbl)

	var tw := create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 42.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.95).set_delay(0.25)
	tw.tween_callback(lbl.queue_free)
