class_name EnemyShip
extends Node2D

## Hostile 2D vessel / boss built from hand-painted HollowedNight sprites,
## with shield rings, crimson-violet engine aura, and distinct tactical AI.

signal destroyed(enemy: EnemyShip)
signal fired_projectile(origin: Vector2, vel: Vector2, damage: float, bolt_color: Color)
signal summon_requested(pos: Vector2, kind: String)

var enemy_kind := "wraith" # "wraith", "corsair", "cruiser", "archon_sovereign"
var display_name := "VOID WRAITH"
var is_boss := false
var max_hp := 52.0
var hp := 52.0
var max_shield := 0.0
var shield := 0.0
var hit_radius := 28.0
var reward_lumens := 22
var reward_xp := 20
var drop_commodity := "aether_ore"

var _speed := 215.0
var _turn_speed := 3.6
var _aggro_range := 1050.0
var _preferred_dist := 340.0
var _fire_cooldown := 1.45
var _fire_timer := 0.8
var _burst_idx := 0
var _phase_two := false
var _shield_regen_delay := 0.0
var _flash_t := 0.0
var _patrol_anchor := Vector2.ZERO
var _patrol_phase := 0.0
var _strafe_sign := 1.0
var _velocity := Vector2.ZERO

var _sprite: Sprite2D
var _glow_sprite: Sprite2D
var _engine_halo: Sprite2D
var _base_tint := Color(0.92, 0.72, 0.84, 1.0)


func setup(kind: String, spawn_pos: Vector2, threat: int) -> void:
	enemy_kind = kind
	position = spawn_pos
	_patrol_anchor = spawn_pos
	_patrol_phase = randf() * TAU
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	_fire_timer = randf_range(0.5, 1.3)

	var scale_factor := 1.0 + float(maxi(0, threat - 1)) * 0.16

	match kind:
		"wraith":
			display_name = "VOID WRAITH"
			max_hp = 46.0 * scale_factor
			max_shield = 0.0
			hit_radius = 28.0
			_speed = 235.0
			_preferred_dist = 310.0
			_fire_cooldown = 1.45
			reward_lumens = 22
			reward_xp = 20
			drop_commodity = "aether_ore"
			_base_tint = Color(0.88, 0.58, 0.74, 1.0)
			_build_visual("res://assets/sprites/ships/ship_distant_01.png", "", 0.42, Color(0.96, 0.42, 0.56, 0.42), Vector2(-42, 0))
		"corsair":
			display_name = "CRIMSON CORSAIR"
			max_hp = 78.0 * scale_factor
			max_shield = 34.0 * scale_factor
			hit_radius = 34.0
			_speed = 265.0
			_preferred_dist = 360.0
			_fire_cooldown = 1.25
			reward_lumens = 38
			reward_xp = 36
			drop_commodity = "pale_quartz"
			_base_tint = Color(0.88, 0.52, 0.62, 1.0)
			_build_visual("res://assets/sprites/ships/ship_nocturne_hero.png", "res://assets/sprites/ships/ship_nocturne_glow.png", 0.24, Color(0.98, 0.45, 0.58, 0.48), Vector2(-40, 0))
		"cruiser":
			display_name = "ECLIPSE CRUISER"
			max_hp = 155.0 * scale_factor
			max_shield = 85.0 * scale_factor
			hit_radius = 52.0
			_speed = 145.0
			_turn_speed = 2.0
			_preferred_dist = 440.0
			_fire_cooldown = 1.75
			reward_lumens = 72
			reward_xp = 68
			drop_commodity = "spire_fragment"
			_base_tint = Color(0.82, 0.60, 0.86, 1.0)
			_build_visual("res://assets/sprites/ships/ship_distant_02.png", "", 0.62, Color(0.92, 0.48, 0.78, 0.45), Vector2(-60, 0), true)
		"archon_sovereign":
			is_boss = true
			display_name = "ARCHON SOVEREIGN"
			max_hp = 880.0
			max_shield = 340.0
			hit_radius = 96.0
			_speed = 92.0
			_turn_speed = 1.2
			_aggro_range = 1750.0
			_preferred_dist = 480.0
			_fire_cooldown = 1.35
			reward_lumens = 380
			reward_xp = 320
			drop_commodity = "void_pearl"
			_base_tint = Color(0.95, 0.72, 0.82, 1.0)
			_build_visual("res://assets/sprites/structures/station_sanctuary_spire.png", "res://assets/sprites/structures/station_sanctuary_glow.png", 0.42, Color(1.0, 0.42, 0.56, 0.46), Vector2.ZERO)

	hp = max_hp
	shield = max_shield


func _build_visual(tex_path: String, glow_path: String, sc: float, halo_col: Color, halo_offset: Vector2, flip_h: bool = false) -> void:
	_engine_halo = Sprite2D.new()
	_engine_halo.texture = load("res://assets/vfx/vfx_soft_glow.png") as Texture2D
	_engine_halo.position = halo_offset
	_engine_halo.scale = Vector2(sc * 2.2, sc * 2.2) if not is_boss else Vector2(2.2, 2.2)
	_engine_halo.modulate = halo_col
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_engine_halo.material = add_mat
	add_child(_engine_halo)

	_sprite = Sprite2D.new()
	_sprite.texture = load(tex_path) as Texture2D
	_sprite.scale = Vector2(sc, sc)
	_sprite.flip_h = flip_h
	_sprite.modulate = _base_tint
	add_child(_sprite)

	if not glow_path.is_empty():
		_glow_sprite = Sprite2D.new()
		_glow_sprite.texture = load(glow_path) as Texture2D
		_glow_sprite.scale = Vector2(sc, sc)
		_glow_sprite.modulate = Color(1.0, 0.54, 0.66, 0.95)
		_glow_sprite.material = add_mat
		add_child(_glow_sprite)


func step_ai(delta: float, player_pos: Vector2, player_alive: bool) -> void:
	_patrol_phase += delta
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta * 6.5)
		if _sprite:
			_sprite.modulate = _base_tint.lerp(Color(1.0, 1.0, 1.0, 1.0), _flash_t)

	if _shield_regen_delay > 0.0:
		_shield_regen_delay -= delta
	elif shield < max_shield:
		shield = minf(max_shield, shield + (18.0 if is_boss else 8.0) * delta)

	var dist := position.distance_to(player_pos)
	var engaged := player_alive and dist <= _aggro_range

	if not engaged:
		var patrol_target := _patrol_anchor + Vector2(cos(_patrol_phase * 0.45) * 160.0, sin(_patrol_phase * 0.35) * 90.0)
		var to_p := (patrol_target - position)
		if to_p.length() > 16.0:
			var desired := to_p.normalized() * (_speed * 0.45)
			_velocity = _velocity.lerp(desired, delta * 2.5)
			if not is_boss:
				rotation = lerp_angle(rotation, _velocity.angle(), delta * _turn_speed)
	else:
		var dir_to_player := (player_pos - position).normalized()
		var tangent := Vector2(-dir_to_player.y, dir_to_player.x) * _strafe_sign
		var radial_drive := 0.0
		if dist > _preferred_dist + 45.0:
			radial_drive = 1.0
		elif dist < _preferred_dist - 65.0:
			radial_drive = -0.65

		var desired_vel := (dir_to_player * radial_drive + tangent * 0.78).normalized() * _speed
		_velocity = _velocity.lerp(desired_vel, delta * 3.0)
		if not is_boss:
			rotation = lerp_angle(rotation, dir_to_player.angle(), delta * _turn_speed)

		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_execute_attack(dir_to_player)

	position += _velocity * delta
	if is_boss or max_shield > 0.0:
		queue_redraw()


func _execute_attack(dir_to_player: Vector2) -> void:
	_burst_idx += 1
	if enemy_kind == "wraith":
		_fire_timer = _fire_cooldown
		fired_projectile.emit(position + dir_to_player * 24.0, dir_to_player * 520.0, 11.0, Color(0.96, 0.44, 0.60, 1.0))
	elif enemy_kind == "corsair":
		_fire_timer = _fire_cooldown
		var perp := Vector2(-dir_to_player.y, dir_to_player.x) * 9.0
		fired_projectile.emit(position + dir_to_player * 26.0 + perp, dir_to_player * 580.0, 10.0, Color(1.0, 0.54, 0.46, 1.0))
		fired_projectile.emit(position + dir_to_player * 26.0 - perp, dir_to_player * 580.0, 10.0, Color(1.0, 0.54, 0.46, 1.0))
	elif enemy_kind == "cruiser":
		_fire_timer = _fire_cooldown
		for ang_deg in [-14.0, 0.0, 14.0]:
			var v := dir_to_player.rotated(deg_to_rad(ang_deg)) * 460.0
			fired_projectile.emit(position + dir_to_player * 34.0, v, 14.0, Color(0.92, 0.46, 0.88, 1.0))
	elif enemy_kind == "archon_sovereign":
		var cd := 0.95 if _phase_two else _fire_cooldown
		_fire_timer = cd
		if _burst_idx % 3 == 0:
			# Radial gothic star-burst curtain
			var spokes := 14 if _phase_two else 10
			var base_ang := _patrol_phase * 0.7
			for i in range(spokes):
				var v := Vector2.RIGHT.rotated(base_ang + float(i) * TAU / float(spokes)) * 390.0
				fired_projectile.emit(position, v, 14.0, Color(1.0, 0.48, 0.62, 1.0))
		else:
			# Aimed 5-lance fan
			var fan := [-18.0, -9.0, 0.0, 9.0, 18.0] if _phase_two else [-12.0, 0.0, 12.0]
			for ang_deg in fan:
				var v := dir_to_player.rotated(deg_to_rad(ang_deg)) * 520.0
				fired_projectile.emit(position + dir_to_player * 42.0, v, 15.0, Color(1.0, 0.64, 0.52, 1.0))


func apply_damage(dmg: float) -> Dictionary:
	_flash_t = 1.0
	_shield_regen_delay = 4.0
	var shield_absorbed := false
	if shield > 0.0:
		shield_absorbed = true
		var rem := maxf(0.0, dmg - shield)
		shield = maxf(0.0, shield - dmg)
		hp -= rem
	else:
		hp -= dmg

	if is_boss and not _phase_two and hp <= max_hp * 0.50:
		_phase_two = true
		shield = maxf(shield, max_shield * 0.55)
		summon_requested.emit(position + Vector2(-220, -140), "wraith")
		summon_requested.emit(position + Vector2(220, 140), "wraith")

	var dead := hp <= 0.0
	if dead:
		destroyed.emit(self)
		queue_free()
	return {"dead": dead, "shield": shield_absorbed}


func apply_knockback(impulse: Vector2) -> void:
	if not is_boss:
		_velocity += impulse


func _draw() -> void:
	if max_shield > 0.0 and shield > 1.0:
		var ratio := clampf(shield / max_shield, 0.0, 1.0)
		var col := Color(0.88, 0.44, 0.72, 0.35 + ratio * 0.35)
		draw_arc(Vector2.ZERO, hit_radius + 8.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 42, col, 2.2, true)
	if not is_boss and hp < max_hp:
		var w := 48.0
		var y := -hit_radius - 16.0
		draw_rect(Rect2(-w * 0.5, y, w, 4.0), Color(0.05, 0.07, 0.14, 0.85), true)
		draw_rect(Rect2(-w * 0.5, y, w * clampf(hp / max_hp, 0.0, 1.0), 4.0), Color(0.95, 0.44, 0.56, 0.92), true)
