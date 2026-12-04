class_name MiningBargeEntity
extends Node2D

## Visual 2D entity for a player's anchored offline Mining Barge sitting next
## to an asteroid vein, continuously pulsing a mining laser into the rock.

var barge_id: String = ""
var ore_id: String = "aether_ore"
var tier: int = 1
var display_name: String = "AUTONOMOUS BARGE"
var hit_radius := 42.0
var target_rock_pos := Vector2.ZERO

var _sprite: Sprite2D
var _beacon: Sprite2D
var _beam_glow: Line2D
var _beam_core: Line2D
var _base_pos := Vector2.ZERO
var _phase := 0.0


func setup(barge_dict: Dictionary, rock_pos: Vector2) -> void:
	barge_id = str(barge_dict.get("id", ""))
	ore_id = str(barge_dict.get("ore_id", "aether_ore"))
	tier = int(barge_dict.get("tier", 1))
	_base_pos = Vector2(float(barge_dict.get("pos_x", 0.0)), float(barge_dict.get("pos_y", 0.0)))
	position = _base_pos
	target_rock_pos = rock_pos
	_phase = randf() * TAU

	var ore_name: String = GameData.ORES.get(ore_id, {}).get("name", "Ore")
	display_name = "BARGE T%d · %s" % [tier, ore_name.to_upper()]

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_beam_glow = Line2D.new()
	_beam_glow.top_level = true
	_beam_glow.z_index = 4
	_beam_glow.material = add_mat
	_beam_glow.width = 7.0
	_beam_glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_beam_glow.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_beam_glow)

	_beam_core = Line2D.new()
	_beam_core.top_level = true
	_beam_core.z_index = 5
	_beam_core.material = add_mat
	_beam_core.width = 2.2
	_beam_core.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_beam_core.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_beam_core)

	_beacon = Sprite2D.new()
	_beacon.texture = load("res://assets/vfx/vfx_soft_glow.png") as Texture2D
	_beacon.material = add_mat
	_beacon.scale = Vector2(0.70, 0.70)
	_beacon.modulate = Color(1.0, 0.82, 0.42, 0.34)
	add_child(_beacon)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/ships/ship_distant_01.png") as Texture2D
	var sc := 0.34 + float(tier - 1) * 0.04
	_sprite.scale = Vector2(sc, sc)
	_sprite.modulate = Color(1.0, 0.94, 0.82, 1.0)
	add_child(_sprite)

	rotation = (target_rock_pos - position).angle()


func _process(delta: float) -> void:
	_phase += delta
	position = _base_pos + Vector2(sin(_phase * 0.6) * 4.0, cos(_phase * 0.8) * 5.0)
	var pulse := 0.72 + 0.28 * sin(_phase * 4.5)
	if _beacon:
		_beacon.modulate.a = 0.22 + 0.16 * pulse
	var ore_col: Color = GameData.ORES.get(ore_id, {}).get("color", Color(1.0, 0.82, 0.44, 1.0))
	var pts := PackedVector2Array([global_position, target_rock_pos])
	if _beam_glow and _beam_core:
		_beam_glow.points = pts
		_beam_core.points = pts
		_beam_glow.default_color = Color(ore_col.r, ore_col.g, ore_col.b, 0.28 * pulse)
		_beam_core.default_color = Color(1.0, 0.96, 0.86, 0.78 * pulse)
