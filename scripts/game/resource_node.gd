class_name ResourceNode
extends Node2D

## Mineable Gothic Asteroid Vein, Scannable Void Relic Arch,
## or NPC-Revealed Secret Rumor Stash.
## Relics and Rumor Stashes can ONLY be decoded via SCAN — never mined or shot!

signal depleted(node: ResourceNode)
signal relic_decoded(node: ResourceNode)

var node_type := "asteroid" # "asteroid", "relic", "rumor_stash"
var display_name := "AETHER ORE VEIN"
var ore_id := "aether_ore"
var stash_id := ""
var landmark_name := ""
var max_units := 40
var remaining_units := 40
var hit_radius := 44.0
var scanned_revealed := false

var _sprite: Sprite2D
var _vein_glow: Sprite2D
var _bob_phase := 0.0
var _base_pos := Vector2.ZERO
var _rot_speed := 0.04
var _flash_t := 0.0


func setup_asteroid(pos: Vector2, p_ore_id: String, shard_idx: int, richness: float = 1.0) -> void:
	position = pos
	_base_pos = pos
	_bob_phase = randf() * TAU
	node_type = "asteroid"
	ore_id = p_ore_id if GameData.ORES.has(p_ore_id) else "aether_ore"
	var odef: Dictionary = GameData.ORES[ore_id]
	display_name = "%s VEIN" % str(odef["name"]).to_upper()
	max_units = int(round(randf_range(30.0, 58.0) * richness))
	remaining_units = max_units
	hit_radius = 42.0
	_rot_speed = randf_range(-0.045, 0.045)

	var tex_idx := clampi(shard_idx, 1, 5)
	_build_sprites("res://assets/sprites/debris/debris_shard_0%d.png" % tex_idx, randf_range(0.25, 0.35), odef["color"], 0.28)


func setup_relic(pos: Vector2, p_stash_id: String = "", p_landmark: String = "") -> void:
	position = pos
	_base_pos = pos
	_bob_phase = randf() * TAU
	stash_id = p_stash_id
	landmark_name = p_landmark
	node_type = "rumor_stash" if not p_stash_id.is_empty() else "relic"
	display_name = ("SECRET STASH · " + p_landmark.to_upper()) if node_type == "rumor_stash" else "VOID RELIC ARCH (SCAN)"
	max_units = 1
	remaining_units = 1
	hit_radius = 48.0
	_rot_speed = 0.02

	var col := Color(1.0, 0.86, 0.44, 0.44) if node_type == "rumor_stash" else Color(0.84, 0.76, 1.0, 0.34)
	_build_sprites("res://assets/sprites/debris/debris_shard_04.png", 0.36 if node_type == "rumor_stash" else 0.32, col, col.a)


func _build_sprites(tex_path: String, sc: float, glow_col: Color, glow_alpha: float) -> void:
	var tex := load(tex_path) as Texture2D
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	_sprite.scale = Vector2(sc, sc)
	_sprite.modulate = Color(0.94, 0.92, 1.0, 1.0) if node_type != "asteroid" else Color(0.86, 0.90, 0.97, 1.0)
	add_child(_sprite)

	_vein_glow = Sprite2D.new()
	_vein_glow.texture = load("res://assets/vfx/vfx_soft_glow.png") as Texture2D
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_vein_glow.material = mat
	_vein_glow.scale = Vector2(0.68, 0.68)
	_vein_glow.modulate = Color(glow_col.r, glow_col.g, glow_col.b, glow_alpha)
	add_child(_vein_glow)


func _process(delta: float) -> void:
	_bob_phase += delta
	position = _base_pos + Vector2(sin(_bob_phase * 0.42) * 5.0, cos(_bob_phase * 0.58) * 7.0)
	if _sprite:
		_sprite.rotation += _rot_speed * delta
	if _vein_glow:
		var pulse := 0.78 + 0.22 * sin(_bob_phase * (3.0 if node_type != "asteroid" else 1.6))
		_vein_glow.scale = Vector2(0.68, 0.68) * pulse
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta * 5.5)
		if _sprite:
			var base := Color(0.94, 0.92, 1.0, 1.0) if node_type != "asteroid" else Color(0.86, 0.90, 0.97, 1.0)
			_sprite.modulate = base.lerp(Color.WHITE, _flash_t)


func extract_ore(units: int) -> int:
	if node_type != "asteroid" or remaining_units <= 0:
		return 0
	var taken := mini(remaining_units, units)
	remaining_units -= taken
	_flash_t = 0.85
	if remaining_units <= 0:
		depleted.emit(self)
		queue_free()
	return taken


func trigger_scan_resonance() -> bool:
	if (node_type == "relic" or node_type == "rumor_stash") and not scanned_revealed:
		scanned_revealed = true
		relic_decoded.emit(self)
		queue_free()
		return true
	return false
