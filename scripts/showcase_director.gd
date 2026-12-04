extends Node2D
class_name ShowcaseDirector

## Drives multi-plane 2D parallax camera breathing, subtle entity drift,
## triple ion contrails for the Nocturne-IV interceptor, safe-area HUD layout,
## and automated headless/GPU screenshot capture for multi-resolution QA.

@export var drift_amplitude := Vector2(36.0, 14.0)
@export var drift_period_x := 28.0
@export var drift_period_y := 21.0
@export var enable_idle_motion := true

var _elapsed := 0.0
var _paused := false
var _capture_path := ""
var _capture_frames := 0
var _capture_wait_sec := 1.35
var _cli_no_hud := false
var _cli_open_settings := false
var _cli_hud_zoom := -1.0

var _plane_base_pos: Dictionary = {}
var _plane_factors := {
	"Plane0_Sky": 0.03,
	"Plane1_NebulaFar": 0.08,
	"Plane2_GreatMoon": 0.14,
	"Plane3_OrbitalRing": 0.19,
	"Plane4_DistantScale": 0.26,
	"Plane5_Sanctuary": 0.40,
	"Plane6_Debris": 0.58,
	"Plane7_HeroShip": 0.72,
	"Plane8_Foreground": 1.00,
	"Plane9_ForegroundFlora": 1.12,
}

var _hero_base_pos := Vector2.ZERO
var _nebula_mid_base_pos := Vector2.ZERO
var _mist_base_pos := Vector2.ZERO
var _debris_bases: Dictionary = {}
var _distant_ship_bases: Dictionary = {}
var _trail_history: Array[Vector2] = []
const TRAIL_POINTS := 22

@onready var _hero_root: Node2D = $Plane7_HeroShip/HeroVesselRoot
@onready var _trail_center: Line2D = $Plane7_HeroShip/HeroVesselRoot/ContrailCenter
@onready var _trail_upper: Line2D = $Plane7_HeroShip/HeroVesselRoot/ContrailUpper
@onready var _trail_lower: Line2D = $Plane7_HeroShip/HeroVesselRoot/ContrailLower
@onready var _nebula_mid_a: Sprite2D = $Plane1_NebulaFar/NebulaMidA
@onready var _mist_veil: Sprite2D = $Plane10_Atmosphere/MistVeil
@onready var _hud_layer: CanvasLayer = $HUDLayer
@onready var _hud_controller: HudController = $HUDLayer/HUDRoot
@onready var _world_target_anchor: Control = $HUDLayer/HUDRoot/WorldTargetAnchor
@onready var _sanctuary_node: Node2D = $Plane5_Sanctuary/SanctuaryRoot


func _ready() -> void:
	_parse_cli_args()
	_cache_base_positions()
	_seed_contrails()
	_apply_safe_area_margins()
	get_viewport().size_changed.connect(_apply_safe_area_margins)
	if _hud_controller:
		if _cli_hud_zoom > 0.0:
			_hud_controller.apply_hud_zoom(_cli_hud_zoom, false)
		if _cli_no_hud:
			_hud_controller.set_hud_visible(false, false)
			if _hud_layer:
				_hud_layer.visible = false
		if _cli_open_settings:
			_hud_controller.set_settings_open(true)


func _parse_cli_args() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-screenshot="):
			_capture_path = arg.trim_prefix("--capture-screenshot=")
		elif arg == "--no-hud":
			_cli_no_hud = true
		elif arg == "--open-settings":
			_cli_open_settings = true
		elif arg.begins_with("--hud-zoom="):
			_cli_hud_zoom = float(arg.trim_prefix("--hud-zoom="))
		elif arg == "--gallery":
			get_tree().change_scene_to_file.call_deferred("res://scenes/showcase/AssetGallery.tscn")
			return


func _cache_base_positions() -> void:
	for plane_name in _plane_factors.keys():
		var node := get_node_or_null(plane_name) as Node2D
		if node:
			_plane_base_pos[plane_name] = node.position

	if _hero_root:
		_hero_base_pos = _hero_root.position
	if _nebula_mid_a:
		_nebula_mid_base_pos = _nebula_mid_a.position
	if _mist_veil:
		_mist_base_pos = _mist_veil.position

	var debris_plane := get_node_or_null("Plane6_Debris")
	if debris_plane:
		for child in debris_plane.get_children():
			if child is Node2D:
				_debris_bases[child.name] = child.position

	var dist_plane := get_node_or_null("Plane4_DistantScale")
	if dist_plane:
		for child in dist_plane.get_children():
			if child is Node2D and child.name.begins_with("DistantShip"):
				_distant_ship_bases[child.name] = child.position


func _seed_contrails() -> void:
	_trail_history.clear()
	for i in range(TRAIL_POINTS):
		_trail_history.append(Vector2(-float(i) * 14.5, 0.0))
	_update_contrail_geometry(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H and _hud_controller:
			_hud_controller.toggle_hud_visibility()
		elif event.keycode == KEY_ESCAPE and _hud_controller:
			_hud_controller.toggle_settings()
		elif event.keycode == KEY_SPACE:
			_paused = not _paused


func _process(delta: float) -> void:
	if not _paused and enable_idle_motion:
		_elapsed += delta
		_update_parallax()
		_update_ambient_motion(delta)

	_sync_world_target_reticle()

	if not _capture_path.is_empty():
		_capture_frames += 1
		if _elapsed >= _capture_wait_sec and _capture_frames >= 8:
			_perform_screenshot_capture()


func _update_parallax() -> void:
	var drift := Vector2(
		sin(_elapsed * TAU / drift_period_x) * drift_amplitude.x,
		cos(_elapsed * TAU / drift_period_y) * drift_amplitude.y
	)
	for plane_name in _plane_base_pos.keys():
		var node := get_node_or_null(plane_name) as Node2D
		if node:
			var factor: float = _plane_factors[plane_name]
			node.position = _plane_base_pos[plane_name] - drift * factor


func _update_ambient_motion(_delta: float) -> void:
	if _nebula_mid_a:
		_nebula_mid_a.position.x = _nebula_mid_base_pos.x + sin(_elapsed * 0.09) * 26.0

	if _mist_veil:
		_mist_veil.position.x = _mist_base_pos.x + sin(_elapsed * 0.14) * 42.0

	# Hero ship gentle atmospheric hover & micro-pitch banking
	if _hero_root:
		var hover_y := sin(_elapsed * 1.15) * 6.5
		var hover_x := cos(_elapsed * 0.55) * 3.5
		_hero_root.position = _hero_base_pos + Vector2(hover_x, hover_y)
		_hero_root.rotation = sin(_elapsed * 1.15 - 0.6) * 0.018
		_update_contrail_geometry(_elapsed)

	# Midground debris calm weightless bobbing
	var idx := 0
	for d_name in _debris_bases.keys():
		var node := get_node_or_null("Plane6_Debris/" + d_name) as Node2D
		if node:
			var phase := float(idx) * 1.37
			var base: Vector2 = _debris_bases[d_name]
			node.position = base + Vector2(
				sin(_elapsed * 0.28 + phase) * 5.0,
				cos(_elapsed * 0.42 + phase) * 8.5
			)
			node.rotation = sin(_elapsed * 0.22 + phase) * 0.032
		idx += 1

	# Distant vessels slow cosmic transit
	var s_idx := 0
	for s_name in _distant_ship_bases.keys():
		var snode := get_node_or_null("Plane4_DistantScale/" + s_name) as Node2D
		if snode:
			var base_s: Vector2 = _distant_ship_bases[s_name]
			var dir := 1.0 if s_idx == 0 else -1.0
			var travel := sin(_elapsed * 0.075 + float(s_idx) * 2.1) * 38.0 * dir
			snode.position = base_s + Vector2(travel, sin(_elapsed * 0.5 + float(s_idx)) * 2.2)
		s_idx += 1


func _update_contrail_geometry(t: float) -> void:
	if not (_trail_center and _trail_upper and _trail_lower):
		return
	var c_pts := PackedVector2Array()
	var u_pts := PackedVector2Array()
	var l_pts := PackedVector2Array()

	# Stern nozzle anchor in HeroVesselRoot local coordinates
	var nozzle := Vector2(-104.0, 2.0)
	for i in range(TRAIL_POINTS):
		var frac := float(i) / float(TRAIL_POINTS - 1)
		var x := nozzle.x - frac * 310.0
		var wake := sin(t * 2.2 - frac * 5.0) * (1.2 + frac * 4.5)
		c_pts.append(Vector2(x, nozzle.y + wake * 0.65))
		u_pts.append(Vector2(x, nozzle.y - 10.5 - frac * 6.5 + wake * 0.85))
		l_pts.append(Vector2(x, nozzle.y + 10.5 + frac * 6.5 + wake * 0.85))

	_trail_center.points = c_pts
	_trail_upper.points = u_pts
	_trail_lower.points = l_pts


func _sync_world_target_reticle() -> void:
	if not (_sanctuary_node and _world_target_anchor):
		return
	var screen_pos := _sanctuary_node.get_global_transform_with_canvas().origin
	_world_target_anchor.position = screen_pos


func _apply_safe_area_margins() -> void:
	var vp_size := get_viewport_rect().size
	_fit_fullscreen_backdrop_overscan(vp_size)

	var hud_root := get_node_or_null("HUDLayer/HUDRoot") as MarginContainer
	if not hud_root:
		return
	var screen_size := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if screen_size.x <= 0 or screen_size.y <= 0 or vp_size.x <= 0:
		return

	var sx := vp_size.x / float(screen_size.x)
	var sy := vp_size.y / float(screen_size.y)
	var pad_left := maxi(28, int(round(safe.position.x * sx)) + 20)
	var pad_top := maxi(18, int(round(safe.position.y * sy)) + 14)
	var pad_right := maxi(28, int(round((screen_size.x - (safe.position.x + safe.size.x)) * sx)) + 20)
	var pad_bottom := maxi(18, int(round((screen_size.y - (safe.position.y + safe.size.y)) * sy)) + 14)

	hud_root.add_theme_constant_override("margin_left", pad_left)
	hud_root.add_theme_constant_override("margin_top", pad_top)
	hud_root.add_theme_constant_override("margin_right", pad_right)
	hud_root.add_theme_constant_override("margin_bottom", pad_bottom)


func _fit_fullscreen_backdrop_overscan(vp_size: Vector2) -> void:
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	var target := vp_size + Vector2(140.0, 140.0)
	for node_path in ["Plane0_Sky/VoidSky", "Plane10_Atmosphere/ScreenVignette"]:
		var spr := get_node_or_null(node_path) as Sprite2D
		if spr and spr.texture:
			var tex_sz := spr.texture.get_size()
			if tex_sz.x > 0.0 and tex_sz.y > 0.0:
				var s_x := target.x / tex_sz.x
				var s_y := target.y / tex_sz.y
				if node_path.ends_with("VoidSky"):
					var uni := maxf(s_x, s_y)
					spr.scale = Vector2(uni, uni)
				else:
					spr.scale = Vector2(s_x, s_y)


func _perform_screenshot_capture() -> void:
	var out_path := _capture_path
	_capture_path = ""
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir_path := out_path.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var err := img.save_png(out_path)
	print("Captured screenshot: ", out_path, " (", img.get_width(), "x", img.get_height(), ") err=", err)
	get_tree().quit(0 if err == OK else 1)
