class_name ResourceNode
extends Node2D

## Hand-painted floating asteroid/masonry shard (mineable for commodities)
## or Hidden Void Relic (activated via Resonance SCAN pulse).

signal fractured(node: ResourceNode, by_scan: bool)

var node_type := "asteroid" # "asteroid" or "relic"
var display_name := "AETHER SHARD"
var drop_commodity := "aether_ore"
var max_hp := 55.0
var hp := 55.0
var hit_radius := 44.0
var scanned_revealed := false

var _sprite: Sprite2D
var _vein_glow: Sprite2D
var _bob_phase := 0.0
var _base_pos := Vector2.ZERO
var _rot_speed := 0.06
var _flash_t := 0.0


func setup(pos: Vector2, is_relic: bool, shard_idx: int, sector_threat: int) -> void:
	position = pos
	_base_pos = pos
	_bob_phase = randf() * TAU
	node_type = "relic" if is_relic else "asteroid"

	var tex_idx := 4 if is_relic else clampi(shard_idx, 1, 5)
	var tex := load("res://assets/sprites/debris/debris_shard_0%d.png" % tex_idx) as Texture2D

	_sprite = Sprite2D.new()
	_sprite.texture = tex
	var sc := 0.34 if is_relic else randf_range(0.24, 0.34)
	_sprite.scale = Vector2(sc, sc)
	_sprite.modulate = Color(0.92, 0.90, 1.0, 1.0) if is_relic else Color(0.84, 0.88, 0.96, 1.0)
	add_child(_sprite)

	_vein_glow = Sprite2D.new()
	_vein_glow.texture = load("res://assets/vfx/vfx_soft_glow.png") as Texture2D
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_vein_glow.material = mat
	_vein_glow.scale = Vector2(0.62, 0.62)
	add_child(_vein_glow)

	if is_relic:
		display_name = "VOID RELIC ARCH"
		drop_commodity = "spire_fragment"
		max_hp = 9999.0
		hp = max_hp
		hit_radius = 48.0
		_vein_glow.modulate = Color(1.0, 0.90, 0.62, 0.28)
		_rot_speed = 0.02
	else:
		max_hp = 42.0 + float(sector_threat) * 18.0
		hp = max_hp
		hit_radius = 38.0
		var roll := randf()
		if sector_threat >= 3 and roll < 0.25:
			drop_commodity = "void_pearl"
			display_name = "VOID PEARL VEIN"
			_vein_glow.modulate = Color(1.0, 0.88, 0.64, 0.24)
		elif roll < 0.45:
			drop_commodity = "pale_quartz"
			display_name = "PALE QUARTZ SHARD"
			_vein_glow.modulate = Color(0.95, 0.94, 0.88, 0.22)
		else:
			drop_commodity = "aether_ore"
			display_name = "AETHER ORE CHUNK"
			_vein_glow.modulate = Color(0.56, 0.78, 1.0, 0.24)
		_rot_speed = randf_range(-0.07, 0.07)


func _process(delta: float) -> void:
	_bob_phase += delta
	position = _base_pos + Vector2(sin(_bob_phase * 0.45) * 6.0, cos(_bob_phase * 0.65) * 9.0)
	if _sprite:
		_sprite.rotation += _rot_speed * delta
	if _vein_glow:
		var pulse := 0.75 + 0.25 * sin(_bob_phase * (2.8 if node_type == "relic" else 1.8))
		_vein_glow.scale = Vector2(0.62, 0.62) * pulse
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta * 6.0)
		if _sprite:
			var base := Color(0.92, 0.90, 1.0, 1.0) if node_type == "relic" else Color(0.84, 0.88, 0.96, 1.0)
			_sprite.modulate = base.lerp(Color(1.0, 1.0, 1.0, 1.0), _flash_t)


func apply_damage(dmg: float) -> bool:
	if node_type == "relic":
		return false
	hp -= dmg
	_flash_t = 1.0
	if hp <= 0.0:
		fractured.emit(self, false)
		queue_free()
		return true
	return false


func trigger_scan_resonance() -> bool:
	if node_type == "relic" and not scanned_revealed:
		scanned_revealed = true
		fractured.emit(self, true)
		queue_free()
		return true
	elif node_type == "asteroid":
		return apply_damage(max_hp * 0.55)
	return false
