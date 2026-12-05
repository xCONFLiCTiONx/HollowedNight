class_name PlayerShip
extends Node2D

## HollowedNight Mining & Exploration Vessel:
## - Smooth 2D manual steering + true ORBIT autopilot around any locked target
## - Ship nose ALWAYS aligns smoothly with movement/orbit velocity (never jitters)
## - Gimbaled Mining Lasers that ONLY mine locked in-range asteroids (never relics!)
## - Astrolabe SCAN pulse for Void Relics, Secret Rumor Stashes & Moon surveys

signal mined_cycle(target: ResourceNode, yield_units: int, is_crit: bool)
signal scan_triggered(pos: Vector2, radius: float)

const TRAIL_POINTS := 14
const MINING_CYCLE_SEC := 1.85

var velocity := Vector2.ZERO
var hit_radius := 24.0
var touch_move_vec := Vector2.ZERO
var locked_target: Node2D = null

var orbit_active := false
var orbit_clockwise := true
var mining_engaged := false
var mining_cycle_progress := 0.0
var active_beam_target: ResourceNode = null

var _scan_cd := 0.0
var _elapsed := 0.0
var _trail_timer := 0.0

var _sprite: Sprite2D
var _glow_sprite: Sprite2D
var _engine_halo: Sprite2D
var _trail_center: Line2D
var _trail_upper: Line2D
var _trail_lower: Line2D
var _ion_motes: CPUParticles2D
var _beam_lines: Array[Line2D] = []
var _beam_glow_lines: Array[Line2D] = []
var _loaded_ship_id := ""
var _nozzle_x := -84.0
var _beam_origin_x := 38.0
var _beam_spread := 10.0
var _trail_spread := 8.5
var _engine_color := Color(0.54, 0.84, 1.0, 1.0)


func _ready() -> void:
	_build_visuals()
	refresh_ship_visuals()
	GameState.state_changed.connect(refresh_ship_visuals)


func _build_visuals() -> void:
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var center_mat := ShaderMaterial.new()
	center_mat.shader = load("res://shaders/engine_trail.gdshader") as Shader
	center_mat.set_shader_parameter("intensity", 1.15)

	var wing_mat := ShaderMaterial.new()
	wing_mat.shader = load("res://shaders/engine_trail.gdshader") as Shader
	wing_mat.set_shader_parameter("intensity", 0.72)

	_trail_upper = Line2D.new()
	_trail_upper.material = wing_mat
	_trail_upper.width = 3.2
	_trail_upper.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_trail_upper.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_upper.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_trail_upper)

	_trail_lower = Line2D.new()
	_trail_lower.material = wing_mat
	_trail_lower.width = 3.2
	_trail_lower.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_trail_lower.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_lower.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_trail_lower)

	_trail_center = Line2D.new()
	_trail_center.material = center_mat
	_trail_center.width = 8.0
	_trail_center.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_trail_center.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_center.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_trail_center)

	# Gimbaled Mining Beams (rendered in world space via top_level = true)
	for i in range(3):
		var glow := Line2D.new()
		glow.top_level = true
		glow.z_index = 6
		glow.material = add_mat
		glow.width = 9.0
		glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
		glow.end_cap_mode = Line2D.LINE_CAP_ROUND
		glow.default_color = Color(0.45, 0.80, 1.0, 0.34)
		glow.visible = false
		add_child(glow)
		_beam_glow_lines.append(glow)

		var core := Line2D.new()
		core.top_level = true
		core.z_index = 7
		core.material = add_mat
		core.width = 2.8
		core.begin_cap_mode = Line2D.LINE_CAP_ROUND
		core.end_cap_mode = Line2D.LINE_CAP_ROUND
		core.default_color = Color(0.95, 0.98, 1.0, 0.94)
		core.visible = false
		add_child(core)
		_beam_lines.append(core)

	_ion_motes = CPUParticles2D.new()
	_ion_motes.material = add_mat
	_ion_motes.position = Vector2(-94, 1)
	_ion_motes.amount = 10
	_ion_motes.texture = load("res://assets/vfx/vfx_mote_spark.png") as Texture2D
	_ion_motes.lifetime = 0.70
	_ion_motes.direction = Vector2(-1, 0)
	_ion_motes.spread = 8.0
	_ion_motes.gravity = Vector2.ZERO
	_ion_motes.initial_velocity_min = 75.0
	_ion_motes.initial_velocity_max = 130.0
	_ion_motes.scale_amount_min = 0.11
	_ion_motes.scale_amount_max = 0.22
	_ion_motes.color = Color(0.66, 0.88, 1.0, 0.38)
	add_child(_ion_motes)

	_engine_halo = Sprite2D.new()
	_engine_halo.texture = load("res://assets/vfx/vfx_soft_glow.png") as Texture2D
	_engine_halo.material = add_mat
	_engine_halo.position = Vector2(-46, 0)
	_engine_halo.scale = Vector2(0.55, 0.55)
	_engine_halo.modulate = Color(0.72, 0.90, 1.0, 0.40)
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

	_update_contrails()


func refresh_ship_visuals() -> void:
	if not is_instance_valid(_sprite):
		return
	var ship := GameState.get_active_ship()
	var shid := str(ship.get("id", "nocturne_skiff"))
	var sc := float(ship.get("scale", 0.28))

	if shid != _loaded_ship_id:
		_loaded_ship_id = shid
		var spr_path := str(ship.get("sprite", "res://assets/sprites/ships/ship_nocturne_hero.png"))
		var glow_path := str(ship.get("glow", "res://assets/sprites/ships/ship_nocturne_glow.png"))
		var tex := load(spr_path) as Texture2D
		if tex != null:
			_sprite.texture = tex
		if is_instance_valid(_glow_sprite):
			var gtex := load(glow_path) as Texture2D
			if gtex != null:
				_glow_sprite.texture = gtex

	_sprite.scale = Vector2(sc, sc)
	_sprite.modulate = ship.get("tint", Color.WHITE)
	if is_instance_valid(_glow_sprite):
		_glow_sprite.scale = Vector2(sc, sc)

	_engine_color = ship.get("engine_color", Color(0.54, 0.84, 1.0, 1.0))
	_nozzle_x = float(ship.get("nozzle_x", -84.0))
	_beam_origin_x = float(ship.get("beam_origin_x", 38.0))
	_beam_spread = float(ship.get("beam_spread", 10.0))
	_trail_spread = float(ship.get("trail_spread", 8.5))
	var trail_w := float(ship.get("trail_width", 8.0))

	if is_instance_valid(_engine_halo):
		_engine_halo.position = Vector2(_nozzle_x * 0.65, 0.0)
		var halo_sc := sc * 2.05
		_engine_halo.scale = Vector2(halo_sc, halo_sc)
		_engine_halo.modulate = Color(_engine_color.r, _engine_color.g, _engine_color.b, 0.42)
	if is_instance_valid(_ion_motes):
		_ion_motes.position = Vector2(_nozzle_x - 8.0, 0.0)
		_ion_motes.color = Color(_engine_color.r, _engine_color.g, _engine_color.b, 0.42)
	if is_instance_valid(_trail_center):
		_trail_center.width = trail_w
		var cmat := _trail_center.material as ShaderMaterial
		if cmat != null:
			cmat.set_shader_parameter("edge_color", Color(_engine_color.r, _engine_color.g, _engine_color.b, 0.88))
	if is_instance_valid(_trail_upper) and is_instance_valid(_trail_lower):
		var wing_w := maxf(3.0, trail_w * 0.42)
		_trail_upper.width = wing_w
		_trail_lower.width = wing_w
		var wmat := _trail_upper.material as ShaderMaterial
		if wmat != null:
			wmat.set_shader_parameter("edge_color", Color(_engine_color.r, _engine_color.g, _engine_color.b, 0.82))
	_update_contrails()


func reset_at(pos: Vector2) -> void:
	position = pos
	velocity = Vector2.ZERO
	rotation = 0.0
	orbit_active = false
	mining_engaged = false
	mining_cycle_progress = 0.0
	active_beam_target = null
	_hide_beams()
	visible = true


func toggle_orbit() -> bool:
	if not is_instance_valid(locked_target):
		orbit_active = false
		return false
	orbit_active = not orbit_active
	return orbit_active


func toggle_mining() -> bool:
	if is_instance_valid(locked_target) and locked_target is ResourceNode and (locked_target as ResourceNode).node_type == "asteroid":
		mining_engaged = not mining_engaged
		if not mining_engaged:
			mining_cycle_progress = 0.0
			_hide_beams()
		return mining_engaged
	mining_engaged = false
	mining_cycle_progress = 0.0
	_hide_beams()
	return false


func trigger_scan() -> bool:
	if _scan_cd > 0.0:
		return false
	_scan_cd = 4.0
	scan_triggered.emit(position, GameState.get_scan_radius())
	return true


func step_flight(delta: float, input_locked: bool, sector_bounds: Rect2) -> void:
	_elapsed += delta
	_scan_cd = maxf(0.0, _scan_cd - delta)

	if input_locked:
		velocity = velocity.lerp(Vector2.ZERO, delta * 3.5)
		position += velocity * delta
		_hide_beams()
		_ion_motes.emitting = false
		return

	_ion_motes.emitting = true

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

	# Manual input always cleanly overrides Orbit
	if move_vec.length() > 0.08:
		orbit_active = false
		velocity = velocity.lerp(move_vec * max_spd, delta * 5.2)
	elif orbit_active and is_instance_valid(locked_target):
		var to_target := locked_target.position - position
		var dist := maxf(1.0, to_target.length())
		var radial_dir := to_target / dist
		var tangent := Vector2(-radial_dir.y, radial_dir.x) if orbit_clockwise else Vector2(radial_dir.y, -radial_dir.x)
		var desired_radius := SettingsStore.load_orbit_range()
		if locked_target is StationEntity:
			desired_radius = 230.0
		var dist_err := clampf((dist - desired_radius) / 140.0, -1.0, 1.0)
		var orbit_speed := max_spd * (0.95 if dist > desired_radius * 1.45 else 0.70)
		var desired_dir := (tangent + radial_dir * dist_err * 1.15).normalized()
		velocity = velocity.lerp(desired_dir * orbit_speed, delta * 4.5)
	else:
		orbit_active = false
		velocity = velocity.lerp(Vector2.ZERO, delta * 2.5)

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

	# Ship orientation ALWAYS follows velocity smoothly — NEVER snaps back and forth!
	if velocity.length() > 22.0:
		rotation = lerp_angle(rotation, velocity.angle(), delta * 6.5)

	# Gimbaled Mining Lasers (ONLY mine locked asteroids within mining range!)
	_step_mining_lasers(delta)

	# Throttle contrail geometry rebuild to ~20 Hz for battery efficiency
	_trail_timer += delta
	if _trail_timer >= 0.05:
		_trail_timer = 0.0
		_update_contrails()


func _step_mining_lasers(delta: float) -> void:
	var target_rock: ResourceNode = null
	if is_instance_valid(locked_target) and locked_target is ResourceNode:
		var rn := locked_target as ResourceNode
		if rn.node_type == "asteroid" and rn.remaining_units > 0:
			var dist := position.distance_to(rn.position)
			var in_range := dist <= GameState.get_mining_range()
			var cargo_room := GameState.get_cargo_used_m3() < GameState.get_cargo_capacity_m3() - 0.1
			if in_range and cargo_room and (mining_engaged or SettingsStore.load_auto_mine()):
				target_rock = rn

	active_beam_target = target_rock
	if target_rock == null:
		mining_cycle_progress = maxf(0.0, mining_cycle_progress - delta * 1.5)
		_hide_beams()
		return

	mining_cycle_progress += delta / MINING_CYCLE_SEC
	_draw_mining_beams(target_rock)

	if mining_cycle_progress >= 1.0:
		mining_cycle_progress -= 1.0
		var base_yield := GameState.get_mining_yield_per_cycle()
		var luck_chance := float(GameState.get_attr("luck") - 1) * 0.06
		var is_crit := randf() < luck_chance
		var units := maxi(1, int(round(base_yield * (2.0 if is_crit else 1.0))))
		mined_cycle.emit(target_rock, units, is_crit)


func _draw_mining_beams(target_rock: ResourceNode) -> void:
	var beam_count := clampi(GameState.get_mining_beams(), 1, 3)
	var ore_col: Color = GameData.ORES.get(target_rock.ore_id, {}).get("color", Color(0.56, 0.82, 1.0, 1.0))
	var pulse := 0.82 + 0.18 * sin(_elapsed * 14.0)
	var fwd := Vector2.RIGHT.rotated(rotation)
	var right := Vector2(-fwd.y, fwd.x)

	for i in range(3):
		var show_b := i < beam_count
		_beam_lines[i].visible = show_b
		_beam_glow_lines[i].visible = show_b
		if not show_b:
			continue
		var lat := 0.0
		if beam_count == 2:
			lat = -_beam_spread if i == 0 else _beam_spread
		elif beam_count == 3:
			lat = -_beam_spread if i == 0 else (0.0 if i == 1 else _beam_spread)
		var origin := global_position + fwd * _beam_origin_x + right * lat
		var wobble := Vector2(sin(_elapsed * 8.0 + float(i) * 2.1), cos(_elapsed * 7.2 + float(i) * 1.7)) * 6.0
		var dest := target_rock.global_position + wobble
		var pts := PackedVector2Array([origin, dest])
		_beam_lines[i].points = pts
		_beam_glow_lines[i].points = pts
		_beam_glow_lines[i].width = 8.5 * pulse
		_beam_glow_lines[i].default_color = Color(ore_col.r, ore_col.g, ore_col.b, 0.36 * pulse)
		_beam_lines[i].default_color = Color(0.96, 0.98, 1.0, 0.92 * pulse)


func _hide_beams() -> void:
	for i in range(_beam_lines.size()):
		_beam_lines[i].visible = false
		_beam_glow_lines[i].visible = false


func get_status_info() -> Dictionary:
	return {
		"orbit_active": orbit_active,
		"mining_active": active_beam_target != null,
		"mining_engaged": mining_engaged,
		"mining_cycle": mining_cycle_progress,
		"scan_left": _scan_cd,
	}


func _update_contrails() -> void:
	if not (_trail_center and _trail_upper and _trail_lower):
		return
	var speed_ratio := clampf(velocity.length() / maxf(1.0, GameState.get_max_speed()), 0.18, 1.40)
	var trail_len := 105.0 + 145.0 * speed_ratio
	var c_pts := PackedVector2Array()
	var u_pts := PackedVector2Array()
	var l_pts := PackedVector2Array()
	var nozzle := Vector2(_nozzle_x, 0.0)
	for i in range(TRAIL_POINTS):
		var frac := float(i) / float(TRAIL_POINTS - 1)
		var x := nozzle.x - frac * trail_len
		var wake := sin(_elapsed * 4.0 - frac * 5.5) * (0.9 + frac * 3.0)
		c_pts.append(Vector2(x, nozzle.y + wake * 0.45))
		u_pts.append(Vector2(x, nozzle.y - _trail_spread - frac * 4.5 + wake * 0.6))
		l_pts.append(Vector2(x, nozzle.y + _trail_spread + frac * 4.5 + wake * 0.6))
	_trail_center.points = c_pts
	_trail_upper.points = u_pts
	_trail_lower.points = l_pts
	if _engine_halo:
		_engine_halo.modulate.a = 0.25 + 0.30 * speed_ratio
