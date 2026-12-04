class_name Projectile
extends Node2D

## Crisp flat-2D luminous lance bolt with tapered plasma core and soft additive aura.

var velocity := Vector2.RIGHT * 900.0
var damage := 16.0
var is_player := true
var life := 1.4
var bolt_length := 30.0
var bolt_color := Color(0.56, 0.78, 1.0, 1.0)
var core_color := Color(0.97, 0.98, 1.0, 1.0)
var hit_radius := 14.0


func _ready() -> void:
	rotation = velocity.angle()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	position += velocity * delta
	life -= delta
	if life <= 0.0:
		queue_free()


func _draw() -> void:
	var half := bolt_length * 0.5
	# Outer soft glow streak
	draw_line(Vector2(-half * 1.15, 0.0), Vector2(half, 0.0), Color(bolt_color.r, bolt_color.g, bolt_color.b, 0.55), 6.5, true)
	# Crisp razor core
	draw_line(Vector2(-half * 0.85, 0.0), Vector2(half * 1.05, 0.0), core_color, 2.4, true)
	# Bright leading tip diamond
	var tip := PackedVector2Array([
		Vector2(half * 1.25, 0.0),
		Vector2(half * 0.55, -3.0),
		Vector2(half * 0.35, 0.0),
		Vector2(half * 0.55, 3.0),
	])
	draw_colored_polygon(tip, core_color)
