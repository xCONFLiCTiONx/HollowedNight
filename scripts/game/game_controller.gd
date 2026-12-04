class_name GameController
extends Node2D

## Master runtime orchestrator for playable HollowedNight:
## manages the 10-plane camera-tracked parallax backdrop, sector spawning,
## combat & mining collisions, tractor pickups, target locking, warp jumps,
## and CLI preview/capture modes.

const SECTOR_BOUNDS := Rect2(-2400.0, -1300.0, 4800.0, 2600.0)

var _elapsed := 0.0
var _shake_amp := 0.0
var _respawn_timer := 0.0
var _in_title := true
var _capture_path := ""
var _capture_frames := 0
var _cli_demo_battle := false
var _cli_open_dock := false
var _cli_open_map := false
var _cli_open_settings := false
var _cli_hud_zoom := -1.0

var _station: StationEntity = null
var _enemies: Array[EnemyShip] = []
var _resources: Array[ResourceNode] = []
var _projectiles: Array[Projectile] = []
var _pickups: Array[LootPickup] = []
var _boss_ref: EnemyShip = null

var _plane_bases := {
	"Plane1_Nebula": Vector2(40, 40),
	"Plane2_GreatMoon": Vector2(-360, -165),
	"Plane3_OrbitalRing": Vector2(85, -130),
	"Plane4_DistantScale": Vector2(0, 0),
}
var _plane_factors := {
	"Plane1_Nebula": 0.045,
	"Plane2_GreatMoon": 0.08,
	"Plane3_OrbitalRing": 0.11,
	"Plane4_DistantScale": 0.16,
}

@onready var _camera: Camera2D = $Camera2D
@onready var _backdrop_root: Node2D = $BackdropRoot
@onready var _void_sky: Sprite2D = $BackdropRoot/Plane0_Sky/VoidSky
@onready var _nebula_far: Sprite2D = $BackdropRoot/Plane1_Nebula/NebulaFar
@onready var _nebula_mid: Sprite2D = $BackdropRoot/Plane1_Nebula/NebulaMid
@onready var _great_moon: Sprite2D = $BackdropRoot/Plane2_GreatMoon/GreatPaleMoon
@onready var _sec_moon: Sprite2D = $BackdropRoot/Plane3_OrbitalRing/SecondaryMoon
@onready var _vignette: Sprite2D = $ScreenAtmosphere/ScreenVignette

@onready var _world_station_layer: Node2D = $GameplayWorld/StationLayer
@onready var _world_resource_layer: Node2D = $GameplayWorld/ResourceLayer
@onready var _world_pickup_layer: Node2D = $GameplayWorld/PickupLayer
@onready var _world_enemy_layer: Node2D = $GameplayWorld/EnemyLayer
@onready var _world_proj_layer: Node2D = $GameplayWorld/ProjectileLayer
@onready var _player: PlayerShip = $GameplayWorld/PlayerShip
@onready var _vfx: VfxManager = $GameplayWorld/VfxManager
@onready var _sfx: SoundFx = $SoundFx

@onready var _hud: GameHud = $UILayer/GameHud
@onready var _station_modal: StationModal = $UILayer/StationModal
@onready var _star_map_modal: StarMapModal = $UILayer/StarMapModal
@onready var _title_overlay: TitleOverlay = $UILayer/TitleOverlay
@onready var _warp_flash: ColorRect = $UILayer/WarpFlash


func _ready() -> void:
	_parse_cli_args()
	_wire_signals()
	_fit_backdrop_to_viewport()
	get_viewport().size_changed.connect(_fit_backdrop_to_viewport)

	load_sector(GameState.current_sector_id)

	if _cli_hud_zoom > 0.0 and _hud:
		_hud.apply_hud_zoom(_cli_hud_zoom, false)

	if _cli_demo_battle:
		_in_title = false
		if _title_overlay:
			_title_overlay.visible = false
		_setup_demo_battle_frame()
	elif _cli_open_dock:
		_in_title = false
		if _title_overlay:
			_title_overlay.visible = false
		open_dock_modal()
	elif _cli_open_map:
		_in_title = false
		if _title_overlay:
			_title_overlay.visible = false
		open_map_modal()
	elif _cli_open_settings:
		_in_title = false
		if _title_overlay:
			_title_overlay.visible = false
		if _hud:
			_hud.set_settings_open(true)
	elif _title_overlay:
		_in_title = true
		_title_overlay.show_title(GameState.has_save())
		if _hud:
			_hud.set_hud_visible(false, false, false)


func _parse_cli_args() -> void:
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg == "--showcase":
			get_tree().change_scene_to_file.call_deferred("res://scenes/showcase/VisualShowcase.tscn")
			return
		elif arg == "--gallery":
			get_tree().change_scene_to_file.call_deferred("res://scenes/showcase/AssetGallery.tscn")
			return
		elif arg.begins_with("--capture-screenshot="):
			_capture_path = arg.trim_prefix("--capture-screenshot=")
		elif arg == "--demo-battle":
			_cli_demo_battle = true
		elif arg == "--open-dock":
			_cli_open_dock = true
		elif arg == "--open-map":
			_cli_open_map = true
		elif arg == "--open-settings":
			_cli_open_settings = true
		elif arg.begins_with("--hud-zoom="):
			_cli_hud_zoom = float(arg.trim_prefix("--hud-zoom="))


func _wire_signals() -> void:
	if _player:
		_player.fired_projectile.connect(_on_player_fired)
		_player.ward_triggered.connect(_on_player_ward)
		_player.scan_triggered.connect(_on_player_scan)
		_player.player_damaged.connect(_on_player_damaged)
		_player.player_destroyed.connect(_on_player_destroyed)

	if _hud:
		_hud.drift_pressed.connect(func(): if _player and _player.trigger_drift(): _sfx.play("lance_fire", -6.0, 0.72))
		_hud.ward_pressed.connect(func(): if _player: _player.trigger_ward())
		_hud.scan_pressed.connect(func(): if _player: _player.trigger_scan())
		_hud.dock_pressed.connect(_try_dock)
		_hud.map_pressed.connect(open_map_modal)
		_hud.title_requested.connect(return_to_title)

	if _station_modal:
		_station_modal.closed.connect(_on_modal_closed)
		_station_modal.open_map_requested.connect(func():
			_station_modal.hide_modal()
			open_map_modal()
		)

	if _star_map_modal:
		_star_map_modal.warp_selected.connect(_warp_to_sector)
		_star_map_modal.closed.connect(_on_modal_closed)

	if _title_overlay:
		_title_overlay.continue_pressed.connect(func():
			_in_title = false
			_title_overlay.visible = false
			if _hud:
				_hud.set_hud_visible(SettingsStore.load_show_hud(), false, true)
		)
		_title_overlay.new_voyage_pressed.connect(func():
			GameState.reset_new_game(true)
			_in_title = false
			_title_overlay.visible = false
			if _hud:
				_hud.set_hud_visible(SettingsStore.load_show_hud(), false, true)
			load_sector(GameState.current_sector_id)
		)
		_title_overlay.settings_pressed.connect(func():
			if _hud:
				_hud.set_settings_open(true)
		)


func _fit_backdrop_to_viewport() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var target := vp + Vector2(220.0, 220.0)
	if _void_sky and _void_sky.texture:
		var tsz := _void_sky.texture.get_size()
		var uni := maxf(target.x / tsz.x, target.y / tsz.y)
		_void_sky.scale = Vector2(uni, uni)
	if _vignette and _vignette.texture:
		var vsz := _vignette.texture.get_size()
		_vignette.scale = Vector2(target.x / vsz.x, target.y / vsz.y)


func load_sector(sector_id: String) -> void:
	if not GameData.SECTORS.has(sector_id):
		sector_id = "sanctuary_reach"
	var sec: Dictionary = GameData.SECTORS[sector_id]

	# Clear existing sector entities
	for arr in [_enemies, _resources, _projectiles, _pickups]:
		for node in arr:
			if is_instance_valid(node):
				node.queue_free()
		arr.clear()
	if is_instance_valid(_station):
		_station.queue_free()
		_station = null
	_boss_ref = null

	# Apply sector palette to backdrop layers
	if _void_sky:
		_void_sky.modulate = sec["sky_tint"]
	if _nebula_far:
		_nebula_far.modulate = sec["nebula_tint"]
	if _great_moon:
		var ms := float(sec["moon_scale"])
		_great_moon.scale = Vector2(ms, ms)

	# Spawn station if sector has one
	if bool(sec["has_station"]):
		_station = StationEntity.new()
		_station.setup(Vector2(340.0, -40.0), str(sec["station_name"]))
		_world_station_layer.add_child(_station)

	# Spawn player at calm orbital entry point
	var start_pos := Vector2(-240.0, 20.0) if bool(sec["has_station"]) else Vector2(-900.0, 80.0)
	_player.reset_at(start_pos)
	_camera.position = start_pos
	_sync_backdrop_parallax()

	# Spawn mineable asteroids & hidden Void Relics
	var rng := RandomNumberGenerator.new()
	rng.seed = sector_id.hash() + 1337
	var threat := int(sec["threat"])

	for i in range(int(sec["asteroid_count"])):
		var rnode := ResourceNode.new()
		var pos := _pick_clear_pos(rng, start_pos, 460.0)
		rnode.setup(pos, false, (i % 5) + 1, threat)
		rnode.fractured.connect(_on_resource_fractured)
		_world_resource_layer.add_child(rnode)
		_resources.append(rnode)

	for i in range(int(sec["relic_count"])):
		var relic := ResourceNode.new()
		var rpos := _pick_clear_pos(rng, start_pos, 650.0)
		relic.setup(rpos, true, 4, threat)
		relic.fractured.connect(_on_resource_fractured)
		_world_resource_layer.add_child(relic)
		_resources.append(relic)

	# Spawn sector hostiles
	var pool: Array = sec["enemy_pool"]
	for i in range(int(sec["enemy_count"])):
		var kind: String = str(pool[i % pool.size()])
		var epos := _pick_clear_pos(rng, start_pos, 720.0)
		_spawn_enemy(kind, epos, threat)

	# Spawn Boss if present
	var boss_id := str(sec["boss_id"])
	if not boss_id.is_empty():
		_boss_ref = _spawn_enemy(boss_id, Vector2(680.0, -60.0), threat)

	if _hud:
		_hud.set_sector_info(sec)
	_select_nearest_target()


func _pick_clear_pos(rng: RandomNumberGenerator, avoid: Vector2, min_dist: float) -> Vector2:
	for _try in range(16):
		var p := Vector2(
			rng.randf_range(SECTOR_BOUNDS.position.x + 280.0, SECTOR_BOUNDS.end.x - 280.0),
			rng.randf_range(SECTOR_BOUNDS.position.y + 240.0, SECTOR_BOUNDS.end.y - 240.0)
		)
		if p.distance_to(avoid) >= min_dist:
			return p
	return avoid + Vector2(min_dist, 0.0)


func _spawn_enemy(kind: String, pos: Vector2, threat: int) -> EnemyShip:
	var e := EnemyShip.new()
	e.setup(kind, pos, threat)
	e.fired_projectile.connect(_on_enemy_fired)
	e.destroyed.connect(_on_enemy_destroyed)
	e.summon_requested.connect(func(spos: Vector2, skind: String):
		_spawn_enemy(skind, spos, threat)
		_vfx.spawn_ring(spos, 18.0, 95.0, 0.45, Color(0.95, 0.46, 0.62, 0.9), 2.5)
	)
	_world_enemy_layer.add_child(e)
	_enemies.append(e)
	return e


func _setup_demo_battle_frame() -> void:
	_player.reset_at(Vector2(-210.0, 15.0))
	_camera.position = Vector2(20.0, -10.0)
	_sync_backdrop_parallax()
	# Place one active enemy & asteroid right inside frame for cinematic combat preview
	var demo_raider := _spawn_enemy("corsair", Vector2(180.0, -70.0), 1)
	demo_raider.hp = demo_raider.max_hp * 0.62
	_player.locked_target = demo_raider
	_spawn_projectile(_player.position + Vector2(56, -8), Vector2(960, -180), 18.0, true, Color(0.56, 0.80, 1.0, 1.0))
	_spawn_projectile(_player.position + Vector2(56, 8), Vector2(960, -180), 18.0, true, Color(0.56, 0.80, 1.0, 1.0))
	_vfx.spawn_ring(demo_raider.position, 24.0, 86.0, 0.55, Color(0.56, 0.78, 1.0, 0.82), 2.4)


func _unhandled_input(event: InputEvent) -> void:
	if _in_title:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _station_modal and _station_modal.visible:
				_station_modal.hide_modal()
			elif _star_map_modal and _star_map_modal.visible:
				_star_map_modal.hide_modal()
			elif _hud:
				_hud.toggle_settings()
		elif not _is_modal_open():
			if event.keycode == KEY_SHIFT and _player:
				if _player.trigger_drift():
					_sfx.play("lance_fire", -6.0, 0.72)
			elif event.keycode == KEY_Q and _player:
				_player.trigger_ward()
			elif event.keycode == KEY_E and _player:
				_player.trigger_scan()
			elif event.keycode == KEY_F:
				_try_dock()
			elif event.keycode == KEY_M:
				open_map_modal()
			elif event.keycode == KEY_H and _hud:
				_hud.toggle_hud_visibility()

	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not _is_modal_open():
		var world_click := get_global_mouse_position()
		_lock_target_near(world_click)


func _is_modal_open() -> bool:
	return _in_title \
		or (_hud and _hud.is_settings_open()) \
		or (_station_modal and _station_modal.visible) \
		or (_star_map_modal and _star_map_modal.visible)


func _process(delta: float) -> void:
	_elapsed += delta
	var modal_blocking := _is_modal_open()

	if _respawn_timer > 0.0:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_recover_at_sanctuary()

	# Step player & camera
	if _player:
		_player.step_flight(delta, modal_blocking, SECTOR_BOUNDS)
		var lead := _player.velocity * 0.22
		if _in_title:
			var drift := Vector2(sin(_elapsed * 0.22) * 48.0, cos(_elapsed * 0.17) * 18.0)
			_camera.position = _player.position + Vector2(210.0, -18.0) + drift
		else:
			_camera.position = _camera.position.lerp(_player.position + lead, delta * 5.8)

	if _shake_amp > 0.2:
		_camera.offset = Vector2(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp))
		_shake_amp = lerpf(_shake_amp, 0.0, delta * 9.0)
	else:
		_camera.offset = Vector2.ZERO

	_sync_backdrop_parallax()

	# Step AI, Projectiles, Tractor Pickups when active
	if not modal_blocking:
		_step_enemies(delta)
		_step_projectiles(delta)
		_step_pickups(delta)
		_update_target_lock()

	if is_instance_valid(_station) and _player:
		var near := _player.position.distance_to(_station.position) <= _station.dock_radius
		_station.set_player_near(near)
		if _hud:
			_hud.set_dock_ready(near)
	elif _hud:
		_hud.set_dock_ready(false)

	if _hud and _player:
		_hud.sync_live_state(_player, _station, _enemies, _resources, _boss_ref)

	if not _capture_path.is_empty():
		_capture_frames += 1
		if _capture_frames >= 10:
			_perform_screenshot_capture()


func _sync_backdrop_parallax() -> void:
	if _backdrop_root:
		_backdrop_root.position = _camera.position
	if _vignette:
		_vignette.position = _camera.position
	for pname in _plane_bases.keys():
		var pnode := _backdrop_root.get_node_or_null(pname) as Node2D
		if pnode:
			pnode.position = _plane_bases[pname] - _camera.position * float(_plane_factors[pname])
	if _nebula_mid:
		_nebula_mid.position.x = 240.0 + sin(_elapsed * 0.08) * 38.0


func _step_enemies(delta: float) -> void:
	var alive_list: Array[EnemyShip] = []
	for e in _enemies:
		if is_instance_valid(e):
			e.step_ai(delta, _player.position, _player._alive)
			alive_list.append(e)
	_enemies = alive_list


func _step_projectiles(delta: float) -> void:
	var alive_proj: Array[Projectile] = []
	for p in _projectiles:
		if not is_instance_valid(p):
			continue
		var hit := false
		if p.is_player:
			for e in _enemies:
				if is_instance_valid(e) and p.position.distance_to(e.position) <= e.hit_radius + p.hit_radius:
					var res := e.apply_damage(p.damage)
					_vfx.spawn_burst(p.position, Color(0.75, 0.90, 1.0, 1.0) if not res["shield"] else Color(0.92, 0.56, 0.86, 1.0), 6, 140.0, 0.7)
					_sfx.play("shield_hit" if res["shield"] else "hull_hit", -8.0, randf_range(0.92, 1.12))
					hit = true
					break
			if not hit:
				for r in _resources:
					if is_instance_valid(r) and r.node_type == "asteroid" and p.position.distance_to(r.position) <= r.hit_radius + p.hit_radius:
						r.apply_damage(p.damage)
						_vfx.spawn_burst(p.position, Color(0.86, 0.90, 1.0, 1.0), 5, 110.0, 0.6)
						hit = true
						break
		else:
			if _player._alive and p.position.distance_to(_player.position) <= _player.hit_radius + p.hit_radius:
				_player.apply_damage(p.damage)
				_vfx.spawn_burst(p.position, Color(0.98, 0.52, 0.64, 1.0), 7, 150.0, 0.75)
				hit = true

		if hit:
			p.queue_free()
		else:
			alive_proj.append(p)
	_projectiles = alive_proj


func _step_pickups(delta: float) -> void:
	var mag_rad := GameState.get_magnet_radius()
	var alive_picks: Array[LootPickup] = []
	for pk in _pickups:
		if not is_instance_valid(pk):
			continue
		var d := pk.position.distance_to(_player.position)
		if d <= 34.0 and _player._alive:
			if pk.kind == "lumens":
				GameState.add_lumens(pk.amount)
				_vfx.spawn_floating_text(pk.position, "+%d LM" % pk.amount, Color(1.0, 0.92, 0.66, 1.0), 14)
			else:
				var added := GameState.add_cargo(pk.commodity_id, pk.amount)
				if added > 0:
					var cname := str(GameData.COMMODITIES[pk.commodity_id]["name"]).to_upper()
					_vfx.spawn_floating_text(pk.position, "+%d %s" % [added, cname], GameData.COMMODITIES[pk.commodity_id]["color"], 14)
			_sfx.play("pickup_chime", -6.0, randf_range(0.95, 1.12))
			pk.queue_free()
		else:
			if d <= mag_rad and _player._alive:
				var pull := (_player.position - pk.position).normalized() * (460.0 + (mag_rad - d) * 1.2)
				pk.velocity = pk.velocity.lerp(pull, delta * 8.0)
			alive_picks.append(pk)
	_pickups = alive_picks


func _update_target_lock() -> void:
	if is_instance_valid(_player.locked_target):
		if _player.position.distance_to(_player.locked_target.position) <= 1350.0:
			return
	_select_nearest_target()


func _select_nearest_target() -> void:
	var best: Node2D = null
	var best_d := 1250.0
	for e in _enemies:
		if is_instance_valid(e):
			var d := _player.position.distance_to(e.position)
			if d < best_d:
				best_d = d
				best = e
	if best == null:
		for r in _resources:
			if is_instance_valid(r):
				var d := _player.position.distance_to(r.position)
				if d < best_d:
					best_d = d
					best = r
	_player.locked_target = best


func _lock_target_near(world_pos: Vector2) -> void:
	var best: Node2D = null
	var best_d := 120.0
	for e in _enemies:
		if is_instance_valid(e) and e.position.distance_to(world_pos) < best_d:
			best_d = e.position.distance_to(world_pos)
			best = e
	for r in _resources:
		if is_instance_valid(r) and r.position.distance_to(world_pos) < best_d:
			best_d = r.position.distance_to(world_pos)
			best = r
	if best:
		_player.locked_target = best


func _on_player_fired(origin: Vector2, vel: Vector2, dmg: float, col: Color) -> void:
	_spawn_projectile(origin, vel, dmg, true, col)
	_sfx.play("lance_fire", -10.0, randf_range(0.95, 1.08))


func _on_enemy_fired(origin: Vector2, vel: Vector2, dmg: float, col: Color) -> void:
	_spawn_projectile(origin, vel, dmg, false, col)
	_sfx.play("enemy_fire", -12.0, randf_range(0.90, 1.06))


func _spawn_projectile(origin: Vector2, vel: Vector2, dmg: float, is_player: bool, col: Color) -> void:
	var pr := Projectile.new()
	pr.position = origin
	pr.velocity = vel
	pr.damage = dmg
	pr.is_player = is_player
	pr.bolt_color = col
	pr.core_color = Color(0.97, 0.99, 1.0, 1.0) if is_player else Color(1.0, 0.88, 0.88, 1.0)
	_world_proj_layer.add_child(pr)
	_projectiles.append(pr)


func _on_player_ward(pos: Vector2) -> void:
	_sfx.play("ward_pulse", -4.0)
	_vfx.spawn_ring(pos, 20.0, 235.0, 0.48, Color(0.56, 0.82, 1.0, 0.92), 3.4)
	_vfx.spawn_floating_text(pos, "AEGIS WARD", Color(0.56, 0.82, 1.0, 1.0), 14)
	for pr in _projectiles:
		if is_instance_valid(pr) and not pr.is_player and pr.position.distance_to(pos) <= 235.0:
			_vfx.spawn_burst(pr.position, Color(0.56, 0.82, 1.0, 0.85), 4, 90.0, 0.45)
			pr.queue_free()
	for e in _enemies:
		if is_instance_valid(e) and e.position.distance_to(pos) <= 245.0:
			var push := (e.position - pos).normalized() * 340.0
			e.apply_knockback(push)


func _on_player_scan(pos: Vector2, radius: float) -> void:
	_sfx.play("scan_pulse", -4.0)
	_vfx.spawn_ring(pos, 24.0, radius, 0.72, Color(0.96, 0.95, 0.88, 0.88), 2.8)
	for r in _resources:
		if is_instance_valid(r) and r.position.distance_to(pos) <= radius:
			r.trigger_scan_resonance()
	# Surge all pickups within scan radius toward player
	for pk in _pickups:
		if is_instance_valid(pk) and pk.position.distance_to(pos) <= radius:
			pk.velocity = (_player.position - pk.position).normalized() * 520.0


func _on_player_damaged(shield_hit: bool) -> void:
	_shake_amp = 4.0 if shield_hit else 9.0
	_sfx.play("shield_hit" if shield_hit else "hull_hit", -5.0)


func _on_player_destroyed() -> void:
	_shake_amp = 16.0
	_sfx.play("explosion", -2.0)
	_vfx.spawn_ring(_player.position, 18.0, 210.0, 0.65, Color(1.0, 0.56, 0.64, 0.95), 4.0)
	_vfx.spawn_burst(_player.position, Color(1.0, 0.68, 0.56, 1.0), 22, 260.0, 1.4)
	_vfx.spawn_floating_text(_player.position, "HULL BREACHED · SANCTUARY RECALL", Color(1.0, 0.64, 0.68, 1.0), 16)
	_respawn_timer = 1.9


func _recover_at_sanctuary() -> void:
	GameState.hull = GameState.get_max_hull() * 0.55
	GameState.aegis = GameState.get_max_aegis()
	GameState.warp_to_sector("sanctuary_reach")
	load_sector("sanctuary_reach")


func _on_enemy_destroyed(e: EnemyShip) -> void:
	_shake_amp = maxf(_shake_amp, 14.0 if e.is_boss else 6.5)
	_sfx.play("explosion", -3.0 if e.is_boss else -6.0)
	_vfx.spawn_ring(e.position, 14.0, 240.0 if e.is_boss else 110.0, 0.55, Color(1.0, 0.58, 0.68, 0.92), 3.4)
	_vfx.spawn_burst(e.position, Color(1.0, 0.72, 0.64, 1.0), 26 if e.is_boss else 14, 240.0, 1.5 if e.is_boss else 1.0)
	GameState.add_lumens(e.reward_lumens)
	GameState.add_xp(e.reward_xp)
	GameState.record_kill(GameState.current_sector_id, e.is_boss)
	_vfx.spawn_floating_text(e.position, "+%d LM" % e.reward_lumens, Color(1.0, 0.92, 0.66, 1.0), 15)

	var drop_count := 3 if e.is_boss else 1
	for i in range(drop_count):
		_spawn_pickup(e.position, "commodity", e.drop_commodity, 1)


func _on_resource_fractured(r: ResourceNode, by_scan: bool) -> void:
	_sfx.play("explosion" if not by_scan else "pickup_chime", -7.0, 1.25)
	_vfx.spawn_ring(r.position, 12.0, 96.0, 0.42, Color(0.95, 0.94, 0.88, 0.85), 2.4)
	_vfx.spawn_burst(r.position, Color(0.84, 0.90, 1.0, 1.0), 10, 150.0, 0.85)
	if r.node_type == "relic":
		GameState.record_relic_scan(GameState.current_sector_id)
		GameState.add_lumens(45)
		GameState.add_xp(40)
		_vfx.spawn_floating_text(r.position, "RELIC DECODED +45 LM", Color(1.0, 0.92, 0.64, 1.0), 15)
		_spawn_pickup(r.position, "commodity", "spire_fragment", 1)
	else:
		var qty := randi_range(1, 2)
		for i in range(qty):
			_spawn_pickup(r.position, "commodity", r.drop_commodity, 1)


func _spawn_pickup(pos: Vector2, kind: String, commodity_id: String, amount: int) -> void:
	var pk := LootPickup.new()
	pk.kind = kind
	pk.commodity_id = commodity_id
	pk.amount = amount
	pk.position = pos
	pk.velocity = Vector2(randf_range(-90, 90), randf_range(-90, 90))
	_world_pickup_layer.add_child(pk)
	_pickups.append(pk)


func _try_dock() -> void:
	if not is_instance_valid(_station) or not _player:
		return
	if _player.position.distance_to(_station.position) <= _station.dock_radius:
		open_dock_modal()


func open_dock_modal() -> void:
	if _station_modal:
		_sfx.play("dock_chord", -5.0)
		_station_modal.open_modal(_station.station_name if is_instance_valid(_station) else "SANCTUARY SPIRE IX")


func open_map_modal() -> void:
	if _star_map_modal:
		_star_map_modal.open_modal()


func _warp_to_sector(target_sector_id: String) -> void:
	if target_sector_id == GameState.current_sector_id:
		return
	_sfx.play("scan_pulse", -3.0, 0.85)
	if _warp_flash:
		_warp_flash.visible = true
		_warp_flash.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_warp_flash, "modulate:a", 0.92, 0.22)
		tw.tween_callback(func():
			GameState.warp_to_sector(target_sector_id)
			load_sector(target_sector_id)
		)
		tw.tween_property(_warp_flash, "modulate:a", 0.0, 0.42)
		tw.tween_callback(func(): _warp_flash.visible = false)
	else:
		GameState.warp_to_sector(target_sector_id)
		load_sector(target_sector_id)


func return_to_title() -> void:
	GameState.save_game()
	_in_title = true
	if _hud:
		_hud.set_hud_visible(false, false, false)
	if _title_overlay:
		_title_overlay.show_title(GameState.has_save())


func _on_modal_closed() -> void:
	GameState.save_game()


func _perform_screenshot_capture() -> void:
	var out := _capture_path
	_capture_path = ""
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir_path := out.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var err := img.save_png(out)
	print("Captured game screenshot: ", out, " (", img.get_width(), "x", img.get_height(), ") err=", err)
	get_tree().quit(0 if err == OK else 1)
