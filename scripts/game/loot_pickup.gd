class_name LootPickup
extends Node2D

## Drifting luminous crystal salvage or Lumen shard magnetically pulled into Nocturne-IV.

var kind := "commodity" # "commodity" or "lumens"
var commodity_id := "aether_ore"
var amount := 1
var velocity := Vector2.ZERO
var _age := 0.0
var _glow_color := Color(0.56, 0.78, 1.0, 1.0)
var _sprite: Sprite2D


func _ready() -> void:
	if kind == "lumens":
		_glow_color = Color(1.0, 0.92, 0.66, 1.0)
	elif GameData.ORES.has(commodity_id):
		_glow_color = GameData.ORES[commodity_id]["color"]
	elif GameData.RELICS.has(commodity_id):
		_glow_color = GameData.RELICS[commodity_id]["color"]

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/vfx/vfx_mote_spark.png") as Texture2D
	_sprite.scale = Vector2(0.55, 0.55)
	_sprite.modulate = _glow_color
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sprite.material = mat
	add_child(_sprite)


func _process(delta: float) -> void:
	_age += delta
	position += velocity * delta
	velocity *= pow(0.32, delta)
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + sin(_age * 5.0) * 0.14
	var r := 7.0 * pulse
	var pts := PackedVector2Array([
		Vector2(0.0, -r),
		Vector2(r * 0.72, 0.0),
		Vector2(0.0, r),
		Vector2(-r * 0.72, 0.0),
	])
	draw_colored_polygon(pts, _glow_color)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 0.99, 0.95, 0.92), 1.4, true)
