class_name StationEntity
extends Node2D

## Orbiting Gothic Sanctuary Station / Outpost dockable by the player vessel.

var station_name := "SANCTUARY SPIRE IX"
var dock_radius := 360.0
var _accent_color := Color(0.56, 0.78, 1.0, 1.0)
var _player_near := false
var _time := 0.0


func setup(pos: Vector2, title: String, accent_color: Color = Color(0.66, 0.86, 1.0, 1.0)) -> void:
	position = pos
	station_name = title
	_accent_color = accent_color

	var back_glow := Sprite2D.new()
	back_glow.texture = load("res://assets/vfx/vfx_soft_glow.png") as Texture2D
	back_glow.position = Vector2(0, -14)
	back_glow.scale = Vector2(2.6, 2.6)
	back_glow.modulate = Color(accent_color.r, accent_color.g, accent_color.b, 0.26)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	back_glow.material = add_mat
	add_child(back_glow)

	var body := Sprite2D.new()
	body.texture = load("res://assets/sprites/structures/station_sanctuary_spire.png") as Texture2D
	body.scale = Vector2(0.56, 0.56)
	add_child(body)

	var glow := Sprite2D.new()
	glow.texture = load("res://assets/sprites/structures/station_sanctuary_glow.png") as Texture2D
	glow.scale = Vector2(0.56, 0.56)
	glow.modulate = Color(1.0, 0.96, 0.86, 0.95)
	var pulse_mat := ShaderMaterial.new()
	pulse_mat.shader = load("res://shaders/ambient_pulse.gdshader") as Shader
	glow.material = pulse_mat
	add_child(glow)


func set_player_near(near: bool) -> void:
	if _player_near != near:
		_player_near = near
		queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _player_near:
		queue_redraw()


func _draw() -> void:
	var base_alpha := 0.58 if _player_near else 0.16
	var col := Color(0.96, 0.94, 0.86, base_alpha + (0.14 * sin(_time * 3.0) if _player_near else 0.0))
	draw_arc(Vector2.ZERO, dock_radius, 0.0, TAU, 72, col, 2.2 if _player_near else 1.2, true)
	if _player_near:
		draw_arc(Vector2.ZERO, dock_radius - 10.0, 0.0, TAU, 72, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.42), 1.6, true)
