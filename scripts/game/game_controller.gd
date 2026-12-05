class_name GameController
extends Node2D

## Master runtime orchestrator for HollowedNight (Mining & Dark Gothic Space RPG):
## - Zero enemies / pure mining, scanning, offline barge deployment & RPG roleplay
## - Tap/click any asteroid, relic, barge, or Citadel in space to lock target
## - Battery-efficient FPS throttling (Target FPS + Battery Saver in menus/background)
## - Throttled HUD & radar sync (~10 Hz) + periodic real-time barge/skill ticks

const SECTOR_BOUNDS := Rect2(-2200.0, -1200.0, 4400.0, 2400.0)

var _elapsed := 0.0
var _hud_sync_timer := 0.0
var _offline_tick_timer := 0.0
var _autosave_timer := 0.0
var _window_focused := true
var _in_title := true
var _capture_path := ""
var _capture_frames := 0
var _cli_open_dock := false
var _cli_open_map := false
var _cli_open_settings := false
var _cli_hud_zoom := -1.0

var _station: StationEntity = null
var _resources: Array[ResourceNode] = []
var _barges: Array[MiningBargeEntity] = []
var _pickups: Array[LootPickup] = []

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
@onready var _moon_aura: Sprite2D = $BackdropRoot/Plane2_GreatMoon/MoonAura
@onready var _great_moon: Sprite2D = $BackdropRoot/Plane2_GreatMoon/GreatPaleMoon
@onready var _orbital_ring: Sprite2D = $BackdropRoot/Plane3_OrbitalRing/OrbitalRingArc
@onready var _secondary_moon: Sprite2D = $BackdropRoot/Plane3_OrbitalRing/SecondaryMoon
@onready var _tiny_moon: Sprite2D = $BackdropRoot/Plane3_OrbitalRing/DistantTinyMoon
@onready var _far_ruin_01: Sprite2D = $BackdropRoot/Plane4_DistantScale/FarRuin01
@onready var _far_ruin_02: Sprite2D = $BackdropRoot/Plane4_DistantScale/FarRuin02
@onready var _ambient_dust: CPUParticles2D = $BackdropRoot/AmbientDustMotes
@onready var _vignette: Sprite2D = $ScreenAtmosphere/ScreenVignette

@onready var _world_station_layer: Node2D = $GameplayWorld/StationLayer
@onready var _world_resource_layer: Node2D = $GameplayWorld/ResourceLayer
@onready var _world_pickup_layer: Node2D = $GameplayWorld/PickupLayer
@onready var _world_barge_layer: Node2D = $GameplayWorld/EnemyLayer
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
	_apply_power_profile()

	load_sector(GameState.current_sector_id)

	if _cli_hud_zoom > 0.0 and _hud:
		_hud.apply_hud_zoom(_cli_hud_zoom, false)

	if _cli_open_dock:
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
	elif GameState.has_save():
		# Resume directly into the player's saved campaign so returning to the app
		# after losing focus / OS background kill never feels like a restart!
		_in_title = false
		if _title_overlay:
			_title_overlay.visible = false
		if _hud:
			_hud.set_hud_visible(SettingsStore.load_show_hud(), false, true)
		_apply_power_profile()
		if not GameState.last_offline_summary.is_empty():
			var summary := GameState.last_offline_summary
			GameState.last_offline_summary = ""
			GameState.notification_posted.emit.call_deferred("OFFLINE REPORT: " + summary, Color(0.56, 0.86, 1.0, 1.0))
	elif _title_overlay:
		_in_title = true
		_title_overlay.show_title(GameState.has_save())
		if _hud:
			_hud.set_hud_visible(false, false, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_window_focused = false
		GameState.process_offline_progress(false)
		GameState.save_game(false)
		_apply_power_profile()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_window_focused = true
		GameState.process_offline_progress(true)
		_apply_power_profile()


func _apply_power_profile() -> void:
	var target := SettingsStore.load_target_fps()
	var saver := SettingsStore.load_battery_saver()
	if not _window_focused:
		Engine.max_fps = 15 if saver else 30
	elif _is_modal_open() and saver:
		Engine.max_fps = 24
	else:
		Engine.max_fps = target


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
		_player.mined_cycle.connect(_on_player_mined_cycle)
		_player.scan_triggered.connect(_on_player_scan)

	if _hud:
		_hud.mine_pressed.connect(_on_mine_pressed)
		_hud.orbit_pressed.connect(_on_orbit_pressed)
		_hud.barge_pressed.connect(_on_deploy_barge_pressed)
		_hud.scan_pressed.connect(func(): if _player: _player.trigger_scan())
		_hud.dock_pressed.connect(_try_dock)
		_hud.map_pressed.connect(open_map_modal)
		_hud.title_requested.connect(return_to_title)
		_hud.power_settings_changed.connect(_apply_power_profile)
		_hud.settings_closed.connect(_on_settings_closed)

	if _station_modal:
		_station_modal.closed.connect(_on_modal_closed)
		_station_modal.open_map_requested.connect(func():
			_station_modal.hide_modal()
			open_map_modal()
		)

	if _star_map_modal:
		_star_map_modal.warp_selected.connect(_warp_to_sector)
		_star_map_modal.closed.connect(_on_modal_closed)

	GameState.barges_changed.connect(_rebuild_sector_barges)
	GameState.rumor_stashes_changed.connect(_spawn_sector_rumor_stashes)
	if GameState.cloud_sync:
		GameState.cloud_sync.remote_state_applied.connect(func(_rev: int):
			load_sector(GameState.current_sector_id)
		)

	if _title_overlay:
		_title_overlay.continue_pressed.connect(func():
			_in_title = false
			_title_overlay.visible = false
			if _hud:
				_hud.set_hud_visible(SettingsStore.load_show_hud(), false, true)
			_apply_power_profile()
			if not GameState.last_offline_summary.is_empty():
				GameState.notification_posted.emit("OFFLINE REPORT: " + GameState.last_offline_summary, Color(0.56, 0.86, 1.0, 1.0))
				GameState.last_offline_summary = ""
		)
		_title_overlay.new_voyage_pressed.connect(func():
			GameState.reset_new_game(true)
			_in_title = false
			_title_overlay.visible = false
			if _hud:
				_hud.set_hud_visible(SettingsStore.load_show_hud(), false, true)
			load_sector(GameState.current_sector_id)
			_apply_power_profile()
		)
		_title_overlay.settings_pressed.connect(func():
			if _title_overlay:
				_title_overlay.visible = false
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

	for arr in [_resources, _barges, _pickups]:
		for node in arr:
			if is_instance_valid(node):
				node.queue_free()
		arr.clear()
	if is_instance_valid(_station):
		_station.queue_free()
		_station = null

	var sky_col: Color = sec.get("sky_tint", Color(0.85, 0.90, 1.0, 1.0))
	var neb_col: Color = sec.get("nebula_tint", Color(0.82, 0.86, 1.0, 0.94))
	var neb_mid_col: Color = sec.get("nebula_mid_tint", Color(neb_col.r, neb_col.g, neb_col.b, 0.58))
	var moon_col: Color = sec.get("moon_tint", Color(0.95, 0.96, 1.0, 1.0))
	var aura_col: Color = sec.get("aura_tint", Color(0.66, 0.86, 1.0, 1.0))
	var ruin_col: Color = sec.get("ruin_tint", Color(0.56, 0.64, 0.84, 0.66))

	if _void_sky:
		_void_sky.modulate = sky_col
	if _nebula_far:
		_nebula_far.modulate = neb_col
	if _nebula_mid:
		_nebula_mid.modulate = neb_mid_col
	if _great_moon:
		var ms := float(sec["moon_scale"])
		_great_moon.scale = Vector2(ms, ms)
		_great_moon.modulate = moon_col
	if _moon_aura:
		_moon_aura.modulate = Color(aura_col.r, aura_col.g, aura_col.b, 0.28)
	if _orbital_ring:
		_orbital_ring.modulate = Color(aura_col.r, aura_col.g, aura_col.b, 0.58)
	if _secondary_moon:
		_secondary_moon.modulate = Color(moon_col.r, moon_col.g, moon_col.b, 0.88)
	if _tiny_moon:
		_tiny_moon.modulate = Color(aura_col.r, aura_col.g, aura_col.b, 0.82)
	if _far_ruin_01:
		_far_ruin_01.modulate = ruin_col
	if _far_ruin_02:
		_far_ruin_02.modulate = Color(ruin_col.r, ruin_col.g, ruin_col.b, minf(1.0, ruin_col.a + 0.06))
	if _ambient_dust:
		_ambient_dust.color = Color(aura_col.r, aura_col.g, aura_col.b, 0.52)

	# Spawn Sector Citadel / Keepstar
	var station_pos := Vector2(360.0, -40.0)
	if bool(sec["has_station"]):
		_station = StationEntity.new()
		_station.setup(station_pos, str(sec["station_name"]), aura_col)
		_world_station_layer.add_child(_station)

	# Spawn player ship comfortably inside the Citadel's tether radius (360 px)
	var start_pos := Vector2(180.0, 20.0)
	_player.reset_at(start_pos)
	_camera.position = start_pos
	if is_instance_valid(_station):
		var near_start := start_pos.distance_to(_station.position) <= _station.dock_radius
		_station.set_player_near(near_start)
		if _hud:
			_hud.set_dock_ready(near_start)
	_sync_backdrop_parallax()

	# Spawn Mineable Asteroid Belts & Scannable Void Relics (ZERO Enemies!)
	var rng := RandomNumberGenerator.new()
	rng.seed = sector_id.hash() + 2026
	var ores: Array = sec["ores"]
	var richness := 1.0 + maxf(0.0, 1.0 - float(sec["security"])) * 0.4

	for i in range(int(sec["asteroid_count"])):
		var rnode := ResourceNode.new()
		var pos := _pick_clear_pos(rng, start_pos, 320.0)
		var oid := str(ores[i % ores.size()])
		rnode.setup_asteroid(pos, oid, (i % 5) + 1, richness)
		rnode.depleted.connect(_on_asteroid_depleted)
		_world_resource_layer.add_child(rnode)
		_resources.append(rnode)

	for i in range(int(sec["relic_count"])):
		var relic := ResourceNode.new()
		var rpos := _pick_clear_pos(rng, start_pos, 580.0)
		relic.setup_relic(rpos)
		relic.relic_decoded.connect(_on_relic_decoded)
		_world_resource_layer.add_child(relic)
		_resources.append(relic)

	_spawn_sector_rumor_stashes()
	_rebuild_sector_barges()

	if _hud:
		_hud.set_sector_info(sec)
	_select_nearest_asteroid()


func _spawn_sector_rumor_stashes() -> void:
	for rs in GameState.rumor_stashes:
		if str(rs.get("sector_id", "")) != GameState.current_sector_id or bool(rs.get("claimed", false)):
			continue
		var sid := str(rs.get("id", ""))
		var exists := false
		for r in _resources:
			if is_instance_valid(r) and r.stash_id == sid:
				exists = true
				break
		if not exists:
			var stash := ResourceNode.new()
			stash.setup_relic(Vector2(float(rs["pos_x"]), float(rs["pos_y"])), sid, str(rs["landmark"]))
			stash.relic_decoded.connect(_on_relic_decoded)
			_world_resource_layer.add_child(stash)
			_resources.append(stash)


func _rebuild_sector_barges() -> void:
	for b in _barges:
		if is_instance_valid(b):
			b.queue_free()
	_barges.clear()

	for bdict in GameState.deployed_barges:
		if str(bdict.get("sector_id", "")) != GameState.current_sector_id:
			continue
		var bpos := Vector2(float(bdict.get("pos_x", 0.0)), float(bdict.get("pos_y", 0.0)))
		var nearest_rock := bpos + Vector2(120.0, 0.0)
		var best_d := 99999.0
		for r in _resources:
			if is_instance_valid(r) and r.node_type == "asteroid":
				var d := bpos.distance_to(r.position)
				if d < best_d:
					best_d = d
					nearest_rock = r.position
		var ent := MiningBargeEntity.new()
		ent.setup(bdict, nearest_rock)
		_world_barge_layer.add_child(ent)
		_barges.append(ent)


func _pick_clear_pos(rng: RandomNumberGenerator, avoid: Vector2, min_dist: float) -> Vector2:
	for _try in range(20):
		var p := Vector2(
			rng.randf_range(SECTOR_BOUNDS.position.x + 320.0, SECTOR_BOUNDS.end.x - 320.0),
			rng.randf_range(SECTOR_BOUNDS.position.y + 260.0, SECTOR_BOUNDS.end.y - 260.0)
		)
		if p.distance_to(avoid) >= min_dist and (not is_instance_valid(_station) or p.distance_to(_station.position) >= 340.0):
			return p
	return avoid + Vector2(min_dist, 80.0)


func _unhandled_input(event: InputEvent) -> void:
	if _in_title:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if _hud and _hud.is_settings_open():
				_hud.set_settings_open(false)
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
			if event.keycode == KEY_O or event.keycode == KEY_SHIFT:
				_on_orbit_pressed()
			elif event.keycode == KEY_SPACE:
				_on_mine_pressed()
			elif event.keycode == KEY_B:
				_on_deploy_barge_pressed()
			elif event.keycode == KEY_E and _player:
				_player.trigger_scan()
			elif event.keycode == KEY_F:
				_try_dock()
			elif event.keycode == KEY_M:
				open_map_modal()
			elif event.keycode == KEY_H and _hud:
				_hud.toggle_hud_visibility()

	elif event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT) and not _is_modal_open():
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

	# Real-time background tick for offline barges, moon extractors & skill training
	_offline_tick_timer += delta
	if _offline_tick_timer >= 5.0:
		_offline_tick_timer = 0.0
		GameState.process_offline_progress(false)
		GameState.flush_dirty_save()

	if _player:
		_player.step_flight(delta, modal_blocking, SECTOR_BOUNDS)
		var lead := _player.velocity * 0.20
		if _in_title:
			var drift := Vector2(sin(_elapsed * 0.22) * 44.0, cos(_elapsed * 0.17) * 16.0)
			_camera.position = _player.position + Vector2(210.0, -18.0) + drift
		else:
			_camera.position = _camera.position.lerp(_player.position + lead, delta * 5.5)

	_sync_backdrop_parallax()

	if not modal_blocking:
		_step_pickups(delta)
		if not is_instance_valid(_player.locked_target):
			_select_nearest_asteroid()

	if is_instance_valid(_station) and _player:
		var near := _player.position.distance_to(_station.position) <= _station.dock_radius
		_station.set_player_near(near)
		if _hud:
			_hud.set_dock_ready(near)
	elif _hud:
		_hud.set_dock_ready(false)

	# Throttle HUD & radar redraws to ~10 Hz for battery efficiency
	_hud_sync_timer += delta
	if _hud and _player and _hud_sync_timer >= 0.10:
		_hud_sync_timer = 0.0
		_hud.sync_live_state(_player, _station, _barges, _resources)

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
		_nebula_mid.position.x = 240.0 + sin(_elapsed * 0.08) * 34.0


func _step_pickups(delta: float) -> void:
	var mag_rad := GameState.get_magnet_radius()
	var alive_picks: Array[LootPickup] = []
	for pk in _pickups:
		if not is_instance_valid(pk):
			continue
		var d := pk.position.distance_to(_player.position)
		if d <= 36.0:
			if pk.kind == "lumens":
				GameState.add_lumens(pk.amount)
				_vfx.spawn_floating_text(pk.position, "+%d LM" % pk.amount, Color(1.0, 0.92, 0.66, 1.0), 14)
			else:
				var added := GameState.add_cargo_item(pk.commodity_id, pk.amount)
				if added > 0:
					var cname := str(GameData.ORES.get(pk.commodity_id, GameData.RELICS.get(pk.commodity_id, {})).get("name", pk.commodity_id)).to_upper()
					_vfx.spawn_floating_text(pk.position, "+%d %s" % [added, cname], Color(0.56, 0.84, 1.0, 1.0), 14)
			_sfx.play("pickup_chime", -6.0, randf_range(0.95, 1.12))
			pk.queue_free()
		else:
			if d <= mag_rad:
				var pull := (_player.position - pk.position).normalized() * (440.0 + (mag_rad - d) * 1.1)
				pk.velocity = pk.velocity.lerp(pull, delta * 7.5)
			alive_picks.append(pk)
	_pickups = alive_picks


func _select_nearest_asteroid() -> void:
	var best: Node2D = null
	var best_d := 1400.0
	for r in _resources:
		if is_instance_valid(r) and r.node_type == "asteroid":
			var d := _player.position.distance_to(r.position)
			if d < best_d:
				best_d = d
				best = r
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
	var best_d := 115.0
	if is_instance_valid(_station) and _station.position.distance_to(world_pos) < 150.0:
		_player.locked_target = _station
		return
	for b in _barges:
		if is_instance_valid(b) and b.position.distance_to(world_pos) < best_d:
			best_d = b.position.distance_to(world_pos)
			best = b
	for r in _resources:
		if is_instance_valid(r) and r.position.distance_to(world_pos) < best_d:
			best_d = r.position.distance_to(world_pos)
			best = r
	if best:
		_player.locked_target = best
		_sfx.play("pickup_chime", -12.0, 1.35)


func _on_orbit_pressed() -> void:
	if not _player:
		return
	if not is_instance_valid(_player.locked_target):
		_select_nearest_asteroid()
	if _player.toggle_orbit():
		_sfx.play("pickup_chime", -9.0, 1.15)
		GameState.notification_posted.emit("ORBIT ENGAGED", Color(0.56, 0.84, 1.0, 1.0))
	else:
		GameState.notification_posted.emit("ORBIT DISENGAGED", Color(0.84, 0.86, 0.94, 0.9))


func _on_mine_pressed() -> void:
	if not _player:
		return
	if not is_instance_valid(_player.locked_target) or not (_player.locked_target is ResourceNode) or (_player.locked_target as ResourceNode).node_type != "asteroid":
		_select_nearest_asteroid()
	if is_instance_valid(_player.locked_target) and _player.locked_target is ResourceNode and (_player.locked_target as ResourceNode).node_type == "asteroid":
		var on := _player.toggle_mining()
		if on:
			if _player.position.distance_to(_player.locked_target.position) > GameState.get_mining_range():
				_player.orbit_active = true
				GameState.notification_posted.emit("APPROACHING & ORBITING VEIN TO MINE", Color(0.56, 0.84, 1.0, 1.0))
			else:
				GameState.notification_posted.emit("MINING LASERS ACTIVE", Color(0.56, 0.84, 1.0, 1.0))
		else:
			GameState.notification_posted.emit("MINING LASERS STANDBY", Color(0.84, 0.86, 0.94, 0.9))


func _on_deploy_barge_pressed() -> void:
	var target_rock: ResourceNode = null
	if is_instance_valid(_player.locked_target) and _player.locked_target is ResourceNode and (_player.locked_target as ResourceNode).node_type == "asteroid":
		target_rock = _player.locked_target as ResourceNode
	else:
		var best_d := 600.0
		for r in _resources:
			if is_instance_valid(r) and r.node_type == "asteroid":
				var d := _player.position.distance_to(r.position)
				if d < best_d:
					best_d = d
					target_rock = r
	if target_rock == null:
		GameState.notification_posted.emit("FLY NEAR AN ASTEROID VEIN TO ANCHOR A BARGE", Color(1.0, 0.78, 0.56, 1.0))
		return
	var anchor_pos := target_rock.position + (_player.position - target_rock.position).normalized() * 115.0
	if GameState.deploy_mining_barge(GameState.current_sector_id, target_rock.ore_id, anchor_pos):
		_sfx.play("dock_chord", -6.0, 1.15)
		_vfx.spawn_ring(anchor_pos, 18.0, 110.0, 0.55, Color(1.0, 0.86, 0.52, 0.9), 2.8)


func _on_player_mined_cycle(target: ResourceNode, yield_units: int, is_crit: bool) -> void:
	if not is_instance_valid(target):
		return
	var extracted := target.extract_ore(yield_units)
	if extracted <= 0:
		return
	var accepted := GameState.add_cargo_item(target.ore_id, extracted)
	if accepted > 0:
		var odef: Dictionary = GameData.ORES[target.ore_id]
		var col: Color = Color(1.0, 0.90, 0.56, 1.0) if is_crit else odef["color"]
		var tag := "CRIT +%d %s" if is_crit else "+%d %s"
		_vfx.spawn_floating_text(target.position + Vector2(0, -18), tag % [accepted, str(odef["name"]).to_upper()], col, 14)
		_vfx.spawn_burst(target.position, odef["color"], 6, 95.0, 0.55)
		GameState.add_xp(accepted * 2)
		_sfx.play("pickup_chime", -11.0, 1.05 if not is_crit else 1.25)


func _on_asteroid_depleted(r: ResourceNode) -> void:
	_vfx.spawn_ring(r.position, 14.0, 92.0, 0.45, Color(0.95, 0.94, 0.88, 0.8), 2.2)
	GameState.notification_posted.emit("%s DEPLETED" % r.display_name, Color(0.84, 0.88, 0.96, 0.92))
	if _player.locked_target == r:
		_player.locked_target = null
		_player.orbit_active = false
		_select_nearest_asteroid()


func _on_player_scan(pos: Vector2, radius: float) -> void:
	_sfx.play("scan_pulse", -4.0)
	_vfx.spawn_ring(pos, 24.0, radius, 0.72, Color(0.96, 0.95, 0.88, 0.88), 2.8)
	var decoded_any := false
	for r in _resources:
		if is_instance_valid(r) and r.node_type != "asteroid" and r.position.distance_to(pos) <= radius:
			if r.trigger_scan_resonance():
				decoded_any = true
	var moons_found := GameState.survey_sector_moons(GameState.current_sector_id)
	if moons_found > 0:
		GameState.notification_posted.emit("SURVEYED %d MOON(S) · DEPLOY EXTRACTORS AT CITADEL" % moons_found, Color(0.56, 0.86, 1.0, 1.0))
	elif not decoded_any:
		GameState.notification_posted.emit("ASTROLABE SCAN COMPLETE", Color(0.86, 0.90, 0.98, 0.9))


func _on_relic_decoded(r: ResourceNode) -> void:
	_sfx.play("pickup_chime", -4.0, 1.2)
	_vfx.spawn_ring(r.position, 16.0, 125.0, 0.52, Color(1.0, 0.90, 0.62, 0.92), 2.8)
	_vfx.spawn_burst(r.position, Color(1.0, 0.90, 0.66, 1.0), 14, 155.0, 0.9)
	if r.node_type == "rumor_stash" and not r.stash_id.is_empty():
		var res := GameState.claim_rumor_stash(r.stash_id)
		if not res.is_empty():
			var rname := str(GameData.RELICS[res["relic"]]["name"]).to_upper()
			_vfx.spawn_floating_text(r.position, "SECRET STASH +%d LM + %s" % [int(res["lumens"]), rname], Color(1.0, 0.90, 0.56, 1.0), 16)
			GameState.notification_posted.emit("SECRET STASH CLAIMED! +%d LM & %s" % [int(res["lumens"]), rname], Color(1.0, 0.90, 0.56, 1.0))
	else:
		GameState.record_relic_scan(GameState.current_sector_id)
		var lm := int(round(120.0 * float(GameData.SECTORS[GameState.current_sector_id]["market_mult"])))
		GameState.add_lumens(lm)
		GameState.add_xp(75)
		var relic_id: String = GameData.RELIC_ORDER[randi_range(0, 2)]
		GameState.add_cargo_item(relic_id, 1)
		_vfx.spawn_floating_text(r.position, "RELIC DECODED +%d LM" % lm, Color(1.0, 0.92, 0.64, 1.0), 15)


func _try_dock() -> void:
	if not is_instance_valid(_station) or not _player:
		return
	if _player.position.distance_to(_station.position) <= _station.dock_radius:
		open_dock_modal()


func open_dock_modal() -> void:
	if _station_modal:
		_player.orbit_active = false
		_player.mining_engaged = false
		var moved := GameState.deposit_cargo_to_hangar()
		if moved > 0:
			GameState.notification_posted.emit("STORED %d CARGO UNITS IN CITADEL HANGAR" % moved, Color(0.56, 0.84, 1.0, 1.0))
		_sfx.play("dock_chord", -5.0)
		_station_modal.open_modal(_station.station_name if is_instance_valid(_station) else "SANCTUARY KEEPSTAR IX")
		_apply_power_profile()


func open_map_modal() -> void:
	if _star_map_modal:
		_star_map_modal.open_modal()
		_apply_power_profile()


func _warp_to_sector(target_sector_id: String) -> void:
	if target_sector_id == GameState.current_sector_id:
		return
	_sfx.play("scan_pulse", -3.0, 0.85)
	if _warp_flash:
		_warp_flash.visible = true
		_warp_flash.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_warp_flash, "modulate:a", 0.88, 0.20)
		tw.tween_callback(func():
			GameState.warp_to_sector(target_sector_id)
			load_sector(target_sector_id)
		)
		tw.tween_property(_warp_flash, "modulate:a", 0.0, 0.36)
		tw.tween_callback(func(): _warp_flash.visible = false)
	else:
		GameState.warp_to_sector(target_sector_id)
		load_sector(target_sector_id)


func return_to_title() -> void:
	GameState.save_game(true)
	_in_title = true
	if _hud:
		_hud.set_hud_visible(false, false, false)
	if _title_overlay:
		_title_overlay.show_title(GameState.has_save())
	_apply_power_profile()


func _on_settings_closed() -> void:
	if _in_title:
		if _hud:
			_hud.set_hud_visible(false, false, false)
		if _title_overlay:
			_title_overlay.show_title(GameState.has_save())
	_apply_power_profile()


func _on_modal_closed() -> void:
	GameState.save_game(true)
	_apply_power_profile()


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
