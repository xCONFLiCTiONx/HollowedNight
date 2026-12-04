class_name PlayerShip
extends Node2D

## Nocturne-IV player interceptor with smooth 2D flight, triple ion contrails,
## Lance Cannons, Drift Ion Dash, Ward Aegis Pulse, and Astrolabe Scan Pulse.

signal fired_projectile(origin: Vector2, vel: Vector2, damage: float, bolt_color: Color)
signal ward_triggered(pos: Vector2)
signal scan_triggered(pos: Vector2, radius: float)
signal player_damaged(shield_hit: bool)
signal player_destroyed

const TRAIL_POINTS := 18

var velocity := Vector2.ZERO
var hit_radius := 24.0
var touch_move_vec := Vector2.ZERO
var touch_firing := false
var locked_target: Node2D = null

var _fire_cd := 0.0
var _dash_cd := 0.0
var _dash_active := 0.0
var _ward_cd := 0.0
var _scan_cd := 0.0
var _aegis_regen_delay := 0.0
var _flash_t := 0.0
var _alive := true
var _elapsed := 0.0

var _sprite: Sprite2D
var _glow_sprite: Sprite2D
var _engine_halo: Sprite2D
var _trail_center: Line2D
var _trail_upper: Line2D
var _trail_lower: Line2D
var _ion_motes: CPUParticles2D


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var center_mat := ShaderMaterial.new()
	center_mat.shader = load("res://shaders/engine_trail.gdshader") as Shader
	center_mat.set_shader_parameter("intensity", 1.25)

	var wing_mat := ShaderMaterial.new()
	wing_mat.shader = load("res://shaders/engine_trail.gdshader") as Shader
	wing_mat.set_shader_parameter("intensity", 0.80)

	_trail_upper = Line2D.new()
	_trail_upper.material = wing_mat
	_trail_upper.width = 3.6
	_trail_upper.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_trail_upper.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_upper.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_trail_upper)

	_trail_lower = Line2D.new()
	_trail_lower.material = wing_mat
	_trail_lower.width = 3.6
	_trail_lower.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_trail_lower.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_lower.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_trail_lower)

	_trail_center = Line2D.new()
	_trail_center.material = center_mat
	_trail_center.width = 9.0
	_trail_center.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_trail_center.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_center.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_trail_center)

	_ion_motes = CPUParticles2D.new()
	_ion_motes.material = add_mat
	_ion_motes.position = Vector2(-102, 1)
	_ion_motes.amount = 14
	_ion_motes.texture = load("res://assets/vfx/vfx_mote_spark.png") as Texture2D
	_ion_motes.lifetime = 0.75
	_ion_motes.direction = Vector2(-1, 0)
	_ion_motes.spread = 8.0
	_ion_motes.gravity = Vector2.ZERO
	_ion_motes.initial_velocity_min = 90.0
	_ion_motes.initial_velocity_max = 155.0
	_ion_motes.scale_amount_min = 0.12
	_ion_motes.scale_amount_max = 0.25
	_ion_motes.color = Color(0.66, 0.88, 1.0, 0.44)
	add_child(_ion_motes)

	_engine_halo = Sprite2D.new()
	_engine_halo.texture = load("res://assets/vfx/vfx_soft_glow.png") as Texture2D
	_engine_halo.material = add_mat
	_engine_halo.position = Vector2(-46, 0)
	_engine_halo.scale = Vector2(0.58, 0.58)
	_engine_halo.modulate = Color(0.72, 0.90, 1.0, 0.42)
	add_child(_engine_halo)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/ships/ship_nocturne_hero.png") as Texture2D
	_sprite.scale = Vector2(0.28, 0.28)
	add_child(_sprite)

	_glow_sprite = Sprite2D.new()
	_glow_sprite.texture = load("res://assets/sprites/ships/ship_nocturne_glow.png") as Texture2D
	_glow_sprite.scale = Vector2(0.28, 0.28)
	var pulse_mat := ShaderMaterial.new()
	pulse_mat.shader = load("res://shaders/ambient_pulse.gdshader") as Shader
	_glow_sprite.material = pulse_mat
	add_child(_glow_sprite)

	_update_contrails(0.0)


func reset_at(pos: Vector2) -> void:
	position = pos
	velocity = Vector2.ZERO
	rotation = 0.0
	_alive = true
	_dash_active = 0.0
	_flash_t = 0.0
	visible = true


func step_flight(delta: float, input_locked: bool, sector_bounds: Rect2) -> void:
	_elapsed += delta
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_dash_active = maxf(0.0, _dash_active - delta)
	_ward_cd = maxf(0.0, _ward_cd - delta)
	_scan_cd = maxf(0.0, _scan_cd - delta)

	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta * 6.5)
		if _sprite:
			_sprite.modulate = Color.WHITE.lerp(Color(1.0, 0.52, 0.62, 1.0), _flash_t * 0.7)

	# Passive Aegis regeneration
	if _aegis_regen_delay > 0.0:
		_aegis_regen_delay -= delta
	else:
		var max_a := GameState.get_max_aegis()
		if GameState.aegis < max_a:
			GameState.aegis = minf(max_a, GameState.aegis + GameState.get_aegis_regen() * delta)

	if not _alive or input_locked:
		velocity = velocity.lerp(Vector2.ZERO, delta * 3.5)
		position += velocity * delta
		_update_contrails(delta)
		return

	var move_vec := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down")
	)
	if Input.is_key_pressed(KEY_A):
		move_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		move_vec.x += 1.0
	if Input.is_key_pressed(KEY_W):
		move_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		move_vec.y += 1.0

	if touch_move_vec.length() > 0.08:
		move_vec = touch_move_vec

	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	var max_spd := GameState.get_max_speed()
	if _dash_active > 0.0:
		max_spd *= 2.05
		var dash_dir := move_vec.normalized() if move_vec.length() > 0.1 else Vector2.RIGHT.rotated(rotation)
		velocity = dash_dir * max_spd
	elif move_vec.length() > 0.05:
		velocity = velocity.lerp(move_vec * max_spd, delta * 5.2)
	else:
		velocity = velocity.lerp(Vector2.ZERO, delta * 2.4)

	position += velocity * delta

	# Gentle sector boundary containment
	var margin := 80.0
	if position.x < sector_bounds.position.x + margin:
		position.x = sector_bounds.position.x + margin
		velocity.x = maxf(0.0, velocity.x)
	elif position.x > sector_bounds.end.x - margin:
		position.x = sector_bounds.end.x - margin
		velocity.x = minf(0.0, velocity.x)
	if position.y < sector_bounds.position.y + margin:
		position.y = sector_bounds.position.y + margin
		velocity.y = maxf(0.0, velocity.y)
	elif position.y > sector_bounds.end.y - margin:
		position.y = sector_bounds.end.y - margin
		velocity.y = minf(0.0, velocity.y)

	# Firing & Aim Orientation
	var wants_fire := touch_firing or Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var auto_target_valid := is_instance_valid(locked_target) and SettingsStore.load_auto_fire() and not (locked_target is StationEntity) and position.distance_to(locked_target.position) < 880.0

	if (wants_fire or auto_target_valid) and _fire_cd <= 0.0:
		var aim_dir := Vector2.RIGHT.rotated(rotation)
		if is_instance_valid(locked_target) and not (locked_target is StationEntity):
			aim_dir = (locked_target.position - position).normalized()
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			aim_dir = (get_global_mouse_position() - position).normalized()
		rotation = lerp_angle(rotation, aim_dir.angle(), delta * 14.0)
		_fire_weapons(aim_dir)
	elif velocity.length() > 28.0:
		rotation = lerp_angle(rotation, velocity.angle(), delta * 7.5)

	_update_contrails(delta)


func _fire_weapons(aim_dir: Vector2) -> void:
	_fire_cd = GameState.get_weapon_cooldown()
	var dmg := GameState.get_weapon_damage()
	var barrels := GameState.get_weapon_barrels()
	var perp := Vector2(-aim_dir.y, aim_dir.x)
	var muzzle := position + aim_dir * 48.0
	var spd := 980.0
	var col := Color(0.56, 0.80, 1.0, 1.0)

	if barrels == 2:
		fired_projectile.emit(muzzle + perp * 9.0, aim_dir * spd, dmg, col)
		fired_projectile.emit(muzzle - perp * 9.0, aim_dir * spd, dmg, col)
	elif barrels == 3:
		fired_projectile.emit(muzzle, aim_dir * spd, dmg, col)
		fired_projectile.emit(muzzle + perp * 11.0, aim_dir.rotated(0.055) * spd, dmg, col)
		fired_projectile.emit(muzzle - perp * 11.0, aim_dir.rotated(-0.055) * spd, dmg, col)
	else:
		fired_projectile.emit(muzzle + perp * 6.0, aim_dir.rotated(0.02) * spd, dmg, col)
		fired_projectile.emit(muzzle - perp * 6.0, aim_dir.rotated(-0.02) * spd, dmg, col)
		fired_projectile.emit(muzzle + perp * 15.0, aim_dir.rotated(0.075) * spd, dmg * 0.9, col)
		fired_projectile.emit(muzzle - perp * 15.0, aim_dir.rotated(-0.075) * spd, dmg * 0.9, col)


func trigger_drift() -> bool:
	if not _alive or _dash_cd > 0.0:
		return false
	_dash_cd = GameState.get_dash_cooldown()
	_dash_active = 0.28
	return true


func trigger_ward() -> bool:
	if not _alive or _ward_cd > 0.0:
		return false
	_ward_cd = 7.5
	var max_a := GameState.get_max_aegis()
	GameState.aegis = minf(max_a, GameState.aegis + max_a * 0.30)
	ward_triggered.emit(position)
	return true


func trigger_scan() -> bool:
	if not _alive or _scan_cd > 0.0:
		return false
	_scan_cd = 4.5
	scan_triggered.emit(position, GameState.get_scan_radius())
	return true


func apply_damage(dmg: float) -> void:
	if not _alive or _dash_active > 0.0:
		return
	_flash_t = 1.0
	_aegis_regen_delay = 3.5
	var shield_hit := false
	if GameState.aegis > 0.0:
		shield_hit = true
		var rem := maxf(0.0, dmg - GameState.aegis)
		GameState.aegis = maxf(0.0, GameState.aegis - dmg)
		GameState.hull = maxf(0.0, GameState.hull - rem)
	else:
		GameState.hull = maxf(0.0, GameState.hull - dmg)

	player_damaged.emit(shield_hit)
	if GameState.hull <= 0.0:
		_alive = false
		visible = false
		player_destroyed.emit()


func get_cooldown_ratios() -> Dictionary:
	return {
		"drift_left": _dash_cd,
		"ward_left": _ward_cd,
		"scan_left": _scan_cd,
		"dashing": _dash_active > 0.0,
	}


func _update_contrails(_delta: float) -> void:
	if not (_trail_center and _trail_upper and _trail_lower):
		return
	var speed_ratio := clampf(velocity.length() / maxf(1.0, GameState.get_max_speed()), 0.22, 1.55)
	var trail_len := 130.0 + 170.0 * speed_ratio
	var c_pts := PackedVector2Array()
	var u_pts := PackedVector2Array()
	var l_pts := PackedVector2Array()
	var nozzle := Vector2(-92.0, 1.0)
	for i in range(TRAIL_POINTS):
		var frac := float(i) / float(TRAIL_POINTS - 1)
		var x := nozzle.x - frac * trail_len
		var wake := sin(_elapsed * 4.5 - frac * 6.0) * (1.0 + frac * 3.5)
		c_pts.append(Vector2(x, nozzle.y + wake * 0.5))
		u_pts.append(Vector2(x, nozzle.y - 9.0 - frac * 5.0 + wake * 0.7))
		l_pts.append(Vector2(x, nozzle.y + 9.0 + frac * 5.0 + wake * 0.7))
	_trail_center.points = c_pts
	_trail_upper.points = u_pts
	_trail_lower.points = l_pts
	if _engine_halo:
		_engine_halo.modulate.a = 0.28 + 0.32 * speed_ratio
