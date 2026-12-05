class_name GameHud
extends Control

## HollowedNight Mining & RPG HUD:
## - Vessel telemetry (Ship, Level/Pts, Ore Hold m³, Lumens, Barges, Contract)
## - World-anchored target reticle (Ore Veins, Scan-Only Relics, Barges, Citadels)
## - Command crests: MINE, ORBIT, BARGE, SCAN, DOCK
## - Settings modal with HUD Zoom, Target FPS, Battery Saver & xServer Cloud Sync

signal mine_pressed
signal orbit_pressed
signal barge_pressed
signal scan_pressed
signal dock_pressed
signal map_pressed
signal title_requested
signal power_settings_changed
signal settings_closed

var _hud_zoom := SettingsStore.DEFAULT_HUD_ZOOM
var _hud_visible := true
var _settings_open := false
var _dock_ready := false
var _toast_timer := 0.0

# Radar state
var _radar_station := Vector2.ZERO
var _radar_has_station := false
var _radar_barges: Array[Vector2] = []
var _radar_asteroids: Array[Vector2] = []
var _radar_relics: Array[Vector2] = []

# Touch joystick state
var _joy_touch_idx := -1
var _joy_origin := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _joy_radius := 58.0
var _player_ref: PlayerShip = null

var _font_title: Font
var _font_sub: Font
var _tex_crest: Texture2D
var _tex_divider: Texture2D
var _tex_bracket: Texture2D
var _tex_cmd: Texture2D

var _reticle_anchor: Control
var _reticle_panel: Control
var _reticle_graphic: TextureRect
var _target_caption: Label
var _target_hp_bg: ColorRect
var _target_hp_fill: ColorRect

var _main_margin: MarginContainer
var _main_layout: VBoxContainer
var _top_bar: HBoxContainer
var _left_block: HBoxContainer
var _crest_panel: Control
var _gauge: VesselGaugeOverlay
var _vessel_stack: VBoxContainer
var _vessel_title: Label
var _hold_lbl: Label
var _lumens_lbl: Label
var _contract_lbl: Label

var _center_block: VBoxContainer
var _sector_title: Label
var _divider: TextureRect
var _sector_sub: Label
var _toast_lbl: Label

var _right_cluster: HBoxContainer
var _radar_ctrl: Control
var _map_btn: Button
var _settings_btn: Button
var _settings_gear: SettingsGearIcon
var _restore_btn: Button

var _touch_joy_layer: Control
var _cmd_bar: HBoxContainer
var _cmd_btns: Dictionary = {}

# Settings modal
var _settings_overlay: ColorRect
var _settings_card: PanelContainer
var _zoom_slider: HSlider
var _zoom_val_lbl: Label
var _preset_btns: Dictionary = {}
var _hud_vis_btn: Button
var _automine_btn: Button
var _sfx_btn: Button
var _fps_btn: Button
var _battery_btn: Button
var _sync_url_edit: LineEdit
var _sync_prof_edit: LineEdit
var _sync_key_edit: LineEdit
var _sync_status_lbl: Label
var _autosync_btn: Button


func _ready() -> void:
	_font_title = load("res://assets/fonts/Cinzel-Variable.ttf") as Font
	_font_sub = load("res://assets/fonts/Exo2-Variable.ttf") as Font
	_tex_crest = load("res://assets/ui/hud_vessel_crest.png") as Texture2D
	_tex_divider = load("res://assets/ui/hud_frame_divider.png") as Texture2D
	_tex_bracket = load("res://assets/ui/hud_target_bracket.png") as Texture2D
	_tex_cmd = load("res://assets/ui/hud_command_crest.png") as Texture2D

	_hud_zoom = SettingsStore.load_hud_zoom()
	_hud_visible = SettingsStore.load_show_hud()

	_build_hud()
	_build_restore_btn()
	_build_settings_modal()

	apply_hud_zoom(_hud_zoom, false)
	set_hud_visible(_hud_visible, false)

	_apply_safe_area_margins()
	get_viewport().size_changed.connect(_apply_safe_area_margins)
	GameState.notification_posted.connect(show_toast)
	GameState.contract_updated.connect(_refresh_contract_label)
	if GameState.cloud_sync:
		GameState.cloud_sync.sync_status_changed.connect(func(txt: String, _busy: bool):
			if _sync_status_lbl:
				_sync_status_lbl.text = "STATUS: " + txt
		)
	_refresh_contract_label()


func _build_hud() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_reticle_anchor = Control.new()
	_reticle_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reticle_anchor)

	_reticle_panel = Control.new()
	_reticle_panel.offset_left = -80
	_reticle_panel.offset_top = -80
	_reticle_panel.offset_right = 80
	_reticle_panel.offset_bottom = 80
	_reticle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle_anchor.add_child(_reticle_panel)

	_reticle_graphic = TextureRect.new()
	_reticle_graphic.texture = _tex_bracket
	_reticle_graphic.modulate = Color(0.96, 0.94, 0.88, 0.78)
	_reticle_graphic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle_graphic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_reticle_graphic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_reticle_graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle_panel.add_child(_reticle_graphic)

	_target_caption = Label.new()
	_target_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_caption.add_theme_font_override("font", _font_sub)
	_target_caption.add_theme_color_override("font_color", Color(0.96, 0.95, 0.90, 0.94))
	_target_caption.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.92))
	_target_caption.add_theme_constant_override("outline_size", 2)
	_reticle_panel.add_child(_target_caption)

	_target_hp_bg = ColorRect.new()
	_target_hp_bg.color = Color(0.05, 0.07, 0.14, 0.88)
	_target_hp_bg.anchor_left = 0.5
	_target_hp_bg.anchor_right = 0.5
	_target_hp_bg.anchor_top = 1.0
	_target_hp_bg.anchor_bottom = 1.0
	_target_hp_bg.offset_left = -46
	_target_hp_bg.offset_right = 46
	_target_hp_bg.offset_top = 24
	_target_hp_bg.offset_bottom = 29
	_reticle_panel.add_child(_target_hp_bg)

	_target_hp_fill = ColorRect.new()
	_target_hp_fill.color = Color(0.56, 0.82, 1.0, 0.95)
	_target_hp_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_target_hp_bg.add_child(_target_hp_fill)

	_touch_joy_layer = Control.new()
	_touch_joy_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_joy_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_joy_layer.draw.connect(_draw_joystick)
	add_child(_touch_joy_layer)

	_main_margin = MarginContainer.new()
	_main_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_main_margin)

	_main_layout = VBoxContainer.new()
	_main_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_margin.add_child(_main_layout)

	_top_bar = HBoxContainer.new()
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_layout.add_child(_top_bar)

	# Left Vessel Telemetry
	_left_block = HBoxContainer.new()
	_left_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(_left_block)

	_crest_panel = Control.new()
	_crest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_block.add_child(_crest_panel)

	var crest_img := TextureRect.new()
	crest_img.texture = _tex_crest
	crest_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	crest_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crest_panel.add_child(crest_img)

	_gauge = VesselGaugeOverlay.new()
	_gauge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crest_panel.add_child(_gauge)

	_vessel_stack = VBoxContainer.new()
	_vessel_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	_vessel_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_block.add_child(_vessel_stack)

	_vessel_title = Label.new()
	_vessel_title.text = "NOCTURNE SKIFF"
	_vessel_title.add_theme_font_override("font", _font_title)
	_vessel_title.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.97))
	_vessel_title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_vessel_title.add_theme_constant_override("outline_size", 2)
	_vessel_stack.add_child(_vessel_title)

	_hold_lbl = Label.new()
	_hold_lbl.add_theme_font_override("font", _font_sub)
	_hold_lbl.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0, 0.96))
	_hold_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_hold_lbl.add_theme_constant_override("outline_size", 2)
	_vessel_stack.add_child(_hold_lbl)

	_lumens_lbl = Label.new()
	_lumens_lbl.add_theme_font_override("font", _font_sub)
	_lumens_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.64, 0.96))
	_lumens_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_lumens_lbl.add_theme_constant_override("outline_size", 2)
	_vessel_stack.add_child(_lumens_lbl)

	_contract_lbl = Label.new()
	_contract_lbl.add_theme_font_override("font", _font_sub)
	_contract_lbl.add_theme_color_override("font_color", Color(0.84, 0.87, 0.95, 0.88))
	_contract_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_contract_lbl.add_theme_constant_override("outline_size", 2)
	_vessel_stack.add_child(_contract_lbl)

	# Center Sector Title & Toast
	_center_block = VBoxContainer.new()
	_center_block.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_center_block.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(_center_block)

	_sector_title = Label.new()
	_sector_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sector_title.add_theme_font_override("font", _font_title)
	_sector_title.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.96))
	_sector_title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.92))
	_center_block.add_child(_sector_title)

	_divider = TextureRect.new()
	_divider.texture = _tex_divider
	_divider.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_divider.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_block.add_child(_divider)

	_sector_sub = Label.new()
	_sector_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sector_sub.add_theme_font_override("font", _font_sub)
	_sector_sub.add_theme_color_override("font_color", Color(0.82, 0.86, 0.95, 0.92))
	_sector_sub.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_center_block.add_child(_sector_sub)

	_toast_lbl = Label.new()
	_toast_lbl.visible = false
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_override("font", _font_sub)
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.95))
	_toast_lbl.add_theme_constant_override("outline_size", 3)
	_center_block.add_child(_toast_lbl)

	# Right Cluster: Mini-Radar + Map Button + Settings Gear
	_right_cluster = HBoxContainer.new()
	_right_cluster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_cluster.alignment = BoxContainer.ALIGNMENT_END
	_right_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(_right_cluster)

	_radar_ctrl = Control.new()
	_radar_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar_ctrl.draw.connect(_draw_radar)
	_right_cluster.add_child(_radar_ctrl)

	_map_btn = _make_crest_button("MAP", Color(0.95, 0.94, 0.89, 0.94))
	_map_btn.pressed.connect(func(): map_pressed.emit())
	_right_cluster.add_child(_map_btn)

	_settings_btn = Button.new()
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_crest_btn(_settings_btn)
	var sframe := TextureRect.new()
	sframe.texture = _tex_cmd
	sframe.set_anchors_preset(Control.PRESET_FULL_RECT)
	sframe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sframe.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_btn.add_child(sframe)
	_settings_gear = SettingsGearIcon.new()
	_settings_gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_btn.add_child(_settings_gear)
	_settings_btn.pressed.connect(toggle_settings)
	_right_cluster.add_child(_settings_btn)

	# Middle Spacer
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_layout.add_child(spacer)

	# Bottom Command Row
	var bottom_bar := HBoxContainer.new()
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_layout.add_child(bottom_bar)

	var joy_hint := Label.new()
	joy_hint.text = "TAP ROCK/RELIC TO LOCK  ·  DRAG LEFT TO STEER  ·  ORBIT / MINE / SCAN"
	joy_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	joy_hint.size_flags_vertical = Control.SIZE_SHRINK_END
	joy_hint.add_theme_font_override("font", _font_sub)
	joy_hint.add_theme_font_size_override("font_size", 11)
	joy_hint.add_theme_color_override("font_color", Color(0.78, 0.82, 0.92, 0.65))
	bottom_bar.add_child(joy_hint)

	_cmd_bar = HBoxContainer.new()
	_cmd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(_cmd_bar)

	for spec in [
		["mine", "MINE", Color(0.62, 0.86, 1.0, 0.96)],
		["orbit", "ORBIT", Color(0.95, 0.94, 0.89, 0.96)],
		["barge", "BARGE", Color(1.0, 0.86, 0.54, 0.96)],
		["scan", "SCAN", Color(0.88, 0.84, 1.0, 0.96)],
		["dock", "DOCK", Color(0.75, 0.80, 0.90, 0.65)],
	]:
		var btn := _make_crest_button(spec[1], spec[2])
		var lbl := btn.get_node("Lbl") as Label
		_cmd_btns[spec[0]] = {"btn": btn, "lbl": lbl, "base": spec[1]}
		_cmd_bar.add_child(btn)
		match spec[0]:
			"mine":
				btn.pressed.connect(func(): mine_pressed.emit())
			"orbit":
				btn.pressed.connect(func(): orbit_pressed.emit())
			"barge":
				btn.pressed.connect(func(): barge_pressed.emit())
			"scan":
				btn.pressed.connect(func(): scan_pressed.emit())
			"dock":
				btn.pressed.connect(func(): dock_pressed.emit())


func _make_crest_button(text: String, col: Color) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_crest_btn(btn)
	var frame := TextureRect.new()
	frame.texture = _tex_cmd
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(frame)
	var lbl := Label.new()
	lbl.name = "Lbl"
	lbl.text = text
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", _font_sub)
	lbl.add_theme_color_override("font_color", col)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(lbl)
	return btn


func _style_crest_btn(btn: Button) -> void:
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", _make_pill(Color(0.10, 0.16, 0.30, 0.45), Color(0.56, 0.78, 1.0, 0.70), 6))
	btn.add_theme_stylebox_override("pressed", _make_pill(Color(0.18, 0.27, 0.46, 0.70), Color(0.96, 0.95, 0.90, 0.95), 6))
	btn.add_theme_stylebox_override("focus", empty)


func _build_restore_btn() -> void:
	_restore_btn = _make_crest_button("HUD", Color(0.95, 0.94, 0.90, 0.92))
	_restore_btn.anchor_left = 1.0
	_restore_btn.anchor_right = 1.0
	_restore_btn.offset_left = -64
	_restore_btn.offset_right = 0
	_restore_btn.offset_top = 0
	_restore_btn.offset_bottom = 64
	_restore_btn.custom_minimum_size = Vector2(64, 64)
	_restore_btn.visible = false
	_restore_btn.pressed.connect(func(): set_settings_open(true))
	add_child(_restore_btn)


func _build_settings_modal() -> void:
	_settings_overlay = ColorRect.new()
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.z_index = 20
	_settings_overlay.color = Color(0.016, 0.024, 0.055, 0.56)
	_settings_overlay.visible = false
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if _settings_card and not _settings_card.get_global_rect().has_point(ev.position):
				set_settings_open(false)
	)
	add_child(_settings_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_overlay.add_child(center)

	_settings_card = PanelContainer.new()
	_settings_card.custom_minimum_size = Vector2(680, 0)
	_settings_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var csb := _make_pill(Color(0.031, 0.047, 0.098, 0.97), Color(0.61, 0.69, 0.83, 0.52), 8)
	csb.content_margin_left = 24
	csb.content_margin_right = 24
	csb.content_margin_top = 16
	csb.content_margin_bottom = 16
	_settings_card.add_theme_stylebox_override("panel", csb)
	center.add_child(_settings_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	_settings_card.add_child(vb)

	var ttl := Label.new()
	ttl.text = "DISPLAY, BATTERY & XSERVER SYNC"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_override("font", _font_title)
	ttl.add_theme_font_size_override("font_size", 19)
	ttl.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	vb.add_child(ttl)

	# HUD Zoom
	var zrow := HBoxContainer.new()
	vb.add_child(zrow)
	var zlbl := Label.new()
	zlbl.text = "HUD ZOOM"
	zlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zlbl.add_theme_font_override("font", _font_sub)
	zlbl.add_theme_font_size_override("font_size", 13)
	zlbl.add_theme_color_override("font_color", Color(0.94, 0.93, 0.88, 0.95))
	zrow.add_child(zlbl)
	_zoom_val_lbl = Label.new()
	_zoom_val_lbl.add_theme_font_override("font", _font_sub)
	_zoom_val_lbl.add_theme_font_size_override("font_size", 14)
	_zoom_val_lbl.add_theme_color_override("font_color", Color(0.56, 0.78, 1.0, 0.98))
	zrow.add_child(_zoom_val_lbl)

	_zoom_slider = HSlider.new()
	_zoom_slider.min_value = 85
	_zoom_slider.max_value = 200
	_zoom_slider.step = 5
	_zoom_slider.focus_mode = Control.FOCUS_NONE
	_zoom_slider.custom_minimum_size = Vector2(0, 22)
	_style_slider(_zoom_slider)
	_zoom_slider.value_changed.connect(func(v: float):
		var z := v / 100.0
		if absf(z - _hud_zoom) > 0.001:
			apply_hud_zoom(z, true)
	)
	vb.add_child(_zoom_slider)

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	vb.add_child(prow)
	for pct in [100, 125, 150, 175, 200]:
		var pb := Button.new()
		pb.text = "%d%%" % pct
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 30)
		pb.focus_mode = Control.FOCUS_NONE
		pb.add_theme_font_override("font", _font_sub)
		pb.add_theme_font_size_override("font_size", 12)
		var cz := float(pct) / 100.0
		pb.pressed.connect(func(): apply_hud_zoom(cz, true))
		prow.add_child(pb)
		_preset_btns[pct] = pb

	# Toggles Row 1: HUD, Auto-Mine, Sound
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	vb.add_child(trow)
	_hud_vis_btn = _make_setting_toggle(trow, "HUD: VISIBLE", toggle_hud_visibility)
	_automine_btn = _make_setting_toggle(trow, "AUTO-MINE: ON", func():
		SettingsStore.save_auto_mine(not SettingsStore.load_auto_mine())
		_refresh_settings_ui()
	)
	_sfx_btn = _make_setting_toggle(trow, "SOUND FX: ON", func():
		SettingsStore.save_sound_enabled(not SettingsStore.load_sound_enabled())
		_refresh_settings_ui()
	)

	# Toggles Row 2: Battery Efficiency (Target FPS + Battery Saver)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	vb.add_child(brow)
	_fps_btn = _make_setting_toggle(brow, "TARGET FPS: 45", func():
		var cur := SettingsStore.load_target_fps()
		var nxt := 45 if cur == 30 else (60 if cur == 45 else 30)
		SettingsStore.save_target_fps(nxt)
		power_settings_changed.emit()
		_refresh_settings_ui()
	)
	_battery_btn = _make_setting_toggle(brow, "BATTERY SAVER: ON", func():
		SettingsStore.save_battery_saver(not SettingsStore.load_battery_saver())
		power_settings_changed.emit()
		_refresh_settings_ui()
	)

	# xServer Cross-Device Cloud Sync Section
	var sync_hdr := Label.new()
	sync_hdr.text = "XSERVER CROSS-DEVICE SAVE SYNC"
	sync_hdr.add_theme_font_override("font", _font_sub)
	sync_hdr.add_theme_font_size_override("font_size", 12)
	sync_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58, 0.96))
	vb.add_child(sync_hdr)

	var url_row := HBoxContainer.new()
	url_row.add_theme_constant_override("separation", 8)
	vb.add_child(url_row)

	_sync_url_edit = _make_line_edit("Server host or IP (e.g. xserver.local:8796)")
	_sync_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sync_url_edit.text_changed.connect(func(t: String): SettingsStore.save_sync_url(t))
	url_row.add_child(_sync_url_edit)

	_sync_prof_edit = _make_line_edit("Profile (default)")
	_sync_prof_edit.custom_minimum_size = Vector2(150, 32)
	_sync_prof_edit.text_changed.connect(func(t: String): SettingsStore.save_sync_profile(t))
	url_row.add_child(_sync_prof_edit)

	var key_row := HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 8)
	vb.add_child(key_row)

	_sync_key_edit = _make_line_edit("Optional Sync Key (leave blank if open)")
	_sync_key_edit.secret = true
	_sync_key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sync_key_edit.text_changed.connect(func(t: String): SettingsStore.save_sync_key(t))
	key_row.add_child(_sync_key_edit)

	_autosync_btn = _make_setting_toggle(key_row, "AUTO-SYNC: ON", func():
		SettingsStore.save_auto_sync(not SettingsStore.load_auto_sync())
		_refresh_settings_ui()
	)
	_autosync_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_autosync_btn.custom_minimum_size = Vector2(150, 32)

	var sbtn_row := HBoxContainer.new()
	sbtn_row.add_theme_constant_override("separation", 6)
	vb.add_child(sbtn_row)

	_sync_status_lbl = Label.new()
	_sync_status_lbl.text = "STATUS: Not configured"
	_sync_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sync_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sync_status_lbl.add_theme_font_override("font", _font_sub)
	_sync_status_lbl.add_theme_font_size_override("font_size", 12)
	_sync_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0, 0.94))
	sbtn_row.add_child(_sync_status_lbl)

	var test_b := _make_small_action(sbtn_row, "TEST", false, func():
		if GameState.cloud_sync:
			GameState.cloud_sync.test_health()
	)
	test_b.custom_minimum_size = Vector2(78, 32)
	var pull_b := _make_small_action(sbtn_row, "PULL", false, func():
		if GameState.cloud_sync:
			GameState.cloud_sync.sync_now(true, false)
	)
	pull_b.custom_minimum_size = Vector2(78, 32)
	var sync_b := _make_small_action(sbtn_row, "SYNC NOW", true, func():
		GameState.save_game(false)
		if GameState.cloud_sync:
			GameState.cloud_sync.sync_now(false, false)
	)
	sync_b.custom_minimum_size = Vector2(105, 32)

	# Footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	vb.add_child(footer)

	var rst := _make_small_action(footer, "RESET (130%)", false, func():
		apply_hud_zoom(SettingsStore.DEFAULT_HUD_ZOOM, true)
		set_hud_visible(true, true)
	)
	rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_btn := _make_small_action(footer, "SAVE & TITLE", false, func():
		set_settings_open(false)
		title_requested.emit()
	)
	title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var done := _make_small_action(footer, "DONE", true, func(): set_settings_open(false))
	done.custom_minimum_size = Vector2(130, 36)


func _make_line_edit(placeholder: String) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.custom_minimum_size = Vector2(0, 32)
	le.add_theme_font_override("font", _font_sub)
	le.add_theme_font_size_override("font_size", 12)
	var sb := _make_pill(Color(0.02, 0.03, 0.07, 0.96), Color(0.56, 0.64, 0.82, 0.45), 5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	le.add_theme_stylebox_override("normal", sb)
	var fsb := _make_pill(Color(0.03, 0.05, 0.11, 0.98), Color(0.56, 0.80, 1.0, 0.90), 5)
	fsb.content_margin_left = 10
	fsb.content_margin_right = 10
	le.add_theme_stylebox_override("focus", fsb)
	le.add_theme_color_override("font_color", Color(0.96, 0.95, 0.91, 0.98))
	le.add_theme_color_override("font_placeholder_color", Color(0.55, 0.60, 0.72, 0.75))
	return le


func _make_small_action(parent: HBoxContainer, label_txt: String, primary: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.custom_minimum_size = Vector2(0, 36)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _font_sub)
	b.add_theme_font_size_override("font_size", 12)
	_apply_btn_theme(b, primary)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _make_setting_toggle(parent: HBoxContainer, label_txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 32)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _font_sub)
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func apply_hud_zoom(zoom: float, persist: bool = true) -> void:
	_hud_zoom = SettingsStore.clamp_hud_zoom(zoom)
	if persist:
		SettingsStore.save_hud_zoom(_hud_zoom)
	var z := _hud_zoom

	if _left_block:
		_left_block.add_theme_constant_override("separation", int(round(10.0 * z)))
	if _crest_panel:
		var cs := roundf(60.0 * z)
		_crest_panel.custom_minimum_size = Vector2(cs, cs)
	if _gauge:
		_gauge.hud_zoom = z
		_gauge.queue_redraw()
	if _vessel_stack:
		_vessel_stack.add_theme_constant_override("separation", maxi(1, int(round(2.0 * z))))
	if _vessel_title:
		_vessel_title.add_theme_font_size_override("font_size", int(round(15.0 * z)))
	if _hold_lbl:
		_hold_lbl.add_theme_font_size_override("font_size", int(round(12.0 * z)))
	if _lumens_lbl:
		_lumens_lbl.add_theme_font_size_override("font_size", int(round(12.0 * z)))
	if _contract_lbl:
		_contract_lbl.add_theme_font_size_override("font_size", int(round(11.0 * clampf(z, 0.85, 1.65))))

	if _sector_title:
		_sector_title.add_theme_font_size_override("font_size", int(round(18.0 * z)))
		_sector_title.add_theme_constant_override("outline_size", maxi(2, int(round(2.5 * z))))
	if _divider:
		_divider.custom_minimum_size = Vector2(minf(380.0, roundf(240.0 * clampf(z, 0.85, 1.50))), roundf(10.0 * z))
	if _sector_sub:
		_sector_sub.add_theme_font_size_override("font_size", int(round(11.0 * z)))
		_sector_sub.add_theme_constant_override("outline_size", maxi(1, int(round(2.0 * z))))

	if _right_cluster:
		_right_cluster.add_theme_constant_override("separation", maxi(6, int(round(8.0 * z))))
	if _radar_ctrl:
		var rsz := roundf(72.0 * clampf(z, 0.85, 1.55))
		_radar_ctrl.custom_minimum_size = Vector2(rsz, rsz)
		_radar_ctrl.queue_redraw()
	if _map_btn:
		var ms := maxf(48.0, roundf(50.0 * z))
		_map_btn.custom_minimum_size = Vector2(ms, ms)
		var mlbl := _map_btn.get_node_or_null("Lbl") as Label
		if mlbl:
			mlbl.add_theme_font_size_override("font_size", int(round(11.0 * z)))
	if _settings_btn:
		var ss := maxf(48.0, roundf(50.0 * z))
		_settings_btn.custom_minimum_size = Vector2(ss, ss)
	if _settings_gear:
		_settings_gear.queue_redraw()

	if _target_caption:
		_target_caption.custom_minimum_size = Vector2(roundf(280.0 * z), 24)
		_target_caption.offset_left = -roundf(140.0 * z)
		_target_caption.offset_right = roundf(140.0 * z)
		_target_caption.offset_top = -roundf(28.0 * z)
		_target_caption.offset_bottom = -roundf(4.0 * z)
		_target_caption.add_theme_font_size_override("font_size", int(round(12.0 * z)))

	if _cmd_bar:
		_cmd_bar.add_theme_constant_override("separation", maxi(5, int(round(8.0 * z))))
		var csz := roundf(56.0 * z)
		var clbl := int(round(11.0 * z))
		for k in _cmd_btns.keys():
			var entry: Dictionary = _cmd_btns[k]
			(entry["btn"] as Button).custom_minimum_size = Vector2(csz, csz)
			(entry["lbl"] as Label).add_theme_font_size_override("font_size", clbl)

	_refresh_settings_ui()


func set_sector_info(sec: Dictionary) -> void:
	if _sector_title:
		_sector_title.text = str(sec["name"])
	if _sector_sub:
		_sector_sub.text = str(sec["subtitle"])


func set_dock_ready(ready: bool) -> void:
	_dock_ready = ready
	if _cmd_btns.has("dock"):
		var entry: Dictionary = _cmd_btns["dock"]
		var btn: Button = entry["btn"]
		var lbl: Label = entry["lbl"]
		btn.disabled = not ready
		lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62, 0.98) if ready else Color(0.55, 0.60, 0.70, 0.45))


func show_toast(msg: String, col: Color = Color(0.96, 0.95, 0.90, 1.0)) -> void:
	if not _toast_lbl:
		return
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", col)
	_toast_lbl.visible = true
	_toast_timer = 3.2


func _refresh_contract_label() -> void:
	if not _contract_lbl:
		return
	if GameState.active_contracts.is_empty():
		_contract_lbl.text = "NO ACTIVE CONTRACT · DOCK TO ACCEPT"
		return
	var ac: Dictionary = GameState.active_contracts[0]
	var def: Dictionary = GameData.CONTRACTS[ac["id"]]
	if bool(ac["completed"]):
		_contract_lbl.text = "DONE: %s (DOCK)" % str(def["title"]).to_upper()
	else:
		_contract_lbl.text = "%s: %d/%d" % [str(def["title"]).to_upper(), int(ac["progress"]), int(def["target"])]


func sync_live_state(player: PlayerShip, station: StationEntity, barges: Array[MiningBargeEntity], resources: Array[ResourceNode]) -> void:
	_player_ref = player
	var ship := GameState.get_active_ship()
	var used := GameState.get_cargo_used_m3()
	var cap := GameState.get_cargo_capacity_m3()
	var hold_ratio := clampf(used / maxf(1.0, cap), 0.0, 1.0)

	var st := player.get_status_info()
	if _gauge:
		_gauge.hull_ratio = hold_ratio
		_gauge.aegis_ratio = clampf(float(st["mining_cycle"]), 0.0, 1.0)
		_gauge.queue_redraw()
	if _vessel_title:
		var pts_txt := (" · +%d PTS" % GameState.attribute_points) if GameState.attribute_points > 0 else ""
		_vessel_title.text = "%s · LV %d%s" % [str(ship["name"]), GameState.pilot_rank, pts_txt]
	if _hold_lbl:
		_hold_lbl.text = "HOLD %.0f/%.0f m³  ·  BARGES %d/%d" % [used, cap, GameState.deployed_barges.size(), GameState.get_max_barges()]
	if _lumens_lbl:
		_lumens_lbl.text = "%d LM  ·  CHA %d · PER %d · INT %d" % [
			GameState.lumens, GameState.get_attr("charisma"), GameState.get_attr("perception"), GameState.get_attr("intelligence")
		]

	# Update command button states
	var mine_lbl: Label = _cmd_btns["mine"]["lbl"]
	mine_lbl.text = "MINING" if bool(st["mining_active"]) else "MINE"
	mine_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.58, 1.0) if bool(st["mining_active"]) else Color(0.62, 0.86, 1.0, 0.96))

	var orb_lbl: Label = _cmd_btns["orbit"]["lbl"]
	orb_lbl.text = "ORBITING" if bool(st["orbit_active"]) else "ORBIT"
	orb_lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 0.78, 1.0) if bool(st["orbit_active"]) else Color(0.95, 0.94, 0.89, 0.96))

	var sc_left := float(st["scan_left"])
	var sc_lbl: Label = _cmd_btns["scan"]["lbl"]
	sc_lbl.text = ("%.1fs" % sc_left) if sc_left > 0.05 else "SCAN"

	# World-Anchored Target Reticle
	if _reticle_anchor and is_instance_valid(player.locked_target):
		var tgt := player.locked_target
		_reticle_anchor.visible = _hud_visible
		_reticle_anchor.position = tgt.get_global_transform_with_canvas().origin
		var dist_m := int(round(player.position.distance_to(tgt.position)))
		if tgt is ResourceNode:
			var r := tgt as ResourceNode
			if r.node_type == "asteroid":
				_target_caption.text = "%s (%d/%d) · %dm" % [r.display_name, r.remaining_units, r.max_units, dist_m]
				_target_hp_bg.visible = true
				_target_hp_fill.anchor_right = clampf(float(r.remaining_units) / maxf(1.0, float(r.max_units)), 0.0, 1.0)
				_target_hp_fill.color = GameData.ORES.get(r.ore_id, {}).get("color", Color(0.56, 0.82, 1.0, 0.95))
				_reticle_graphic.modulate = Color(0.56, 0.82, 1.0, 0.85)
			else:
				_target_caption.text = "%s · SCAN (%dm)" % [r.display_name, dist_m]
				_target_hp_bg.visible = false
				_reticle_graphic.modulate = Color(1.0, 0.88, 0.48, 0.92)
		elif tgt is MiningBargeEntity:
			var b := tgt as MiningBargeEntity
			_target_caption.text = "%s · %dm" % [b.display_name, dist_m]
			_target_hp_bg.visible = false
			_reticle_graphic.modulate = Color(1.0, 0.84, 0.44, 0.88)
		elif tgt is StationEntity:
			var s := tgt as StationEntity
			_target_caption.text = "%s · %dm" % [s.station_name, dist_m]
			_target_hp_bg.visible = false
			_reticle_graphic.modulate = Color(0.98, 0.95, 0.84, 0.90)
	elif _reticle_anchor:
		_reticle_anchor.visible = false

	# Mini-Radar data (1600 world px radius)
	var radar_range := 1600.0
	_radar_has_station = is_instance_valid(station)
	if _radar_has_station:
		_radar_station = (station.position - player.position) / radar_range
	_radar_barges.clear()
	for b in barges:
		if is_instance_valid(b):
			_radar_barges.append((b.position - player.position) / radar_range)
	_radar_asteroids.clear()
	_radar_relics.clear()
	for r in resources:
		if is_instance_valid(r):
			var rel := (r.position - player.position) / radar_range
			if r.node_type == "asteroid":
				_radar_asteroids.append(rel)
			else:
				_radar_relics.append(rel)
	if _radar_ctrl:
		_radar_ctrl.queue_redraw()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl:
			_toast_lbl.visible = false


func _input(event: InputEvent) -> void:
	if not _hud_visible or _settings_open or not is_instance_valid(_player_ref):
		return
	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vp.x * 0.45 and event.position.y > vp.y * 0.25 and _joy_touch_idx == -1:
				_joy_touch_idx = event.index
				_joy_origin = event.position
				_joy_knob = event.position
				_touch_joy_layer.queue_redraw()
		elif event.index == _joy_touch_idx:
			_joy_touch_idx = -1
			_player_ref.touch_move_vec = Vector2.ZERO
			_touch_joy_layer.queue_redraw()
	elif event is InputEventScreenDrag and event.index == _joy_touch_idx:
		var delta_v: Vector2 = event.position - _joy_origin
		if delta_v.length() > _joy_radius:
			delta_v = delta_v.normalized() * _joy_radius
		_joy_knob = _joy_origin + delta_v
		_player_ref.touch_move_vec = delta_v / _joy_radius
		_touch_joy_layer.queue_redraw()


func _draw_joystick() -> void:
	if _joy_touch_idx == -1:
		return
	_touch_joy_layer.draw_arc(_joy_origin, _joy_radius, 0.0, TAU, 32, Color(0.56, 0.78, 1.0, 0.45), 2.0, true)
	_touch_joy_layer.draw_circle(_joy_knob, 22.0, Color(0.56, 0.78, 1.0, 0.38))
	_touch_joy_layer.draw_arc(_joy_knob, 22.0, 0.0, TAU, 24, Color(0.95, 0.94, 0.90, 0.72), 1.6, true)


func _draw_radar() -> void:
	var sz := _radar_ctrl.size
	var c := sz * 0.5
	var rad := minf(sz.x, sz.y) * 0.46
	_radar_ctrl.draw_circle(c, rad, Color(0.025, 0.04, 0.09, 0.78))
	_radar_ctrl.draw_arc(c, rad, 0.0, TAU, 36, Color(0.56, 0.66, 0.84, 0.56), 1.4, true)
	_radar_ctrl.draw_arc(c, rad * 0.52, 0.0, TAU, 24, Color(0.56, 0.66, 0.84, 0.22), 1.0, true)

	for a in _radar_asteroids:
		var p: Vector2 = c + a.limit_length(0.92) * rad
		_radar_ctrl.draw_circle(p, 2.1, Color(0.56, 0.80, 1.0, 0.72))
	for rl in _radar_relics:
		var p: Vector2 = c + rl.limit_length(0.92) * rad
		_radar_ctrl.draw_circle(p, 3.0, Color(1.0, 0.88, 0.48, 0.96))
	for bg in _radar_barges:
		var p: Vector2 = c + bg.limit_length(0.92) * rad
		_radar_ctrl.draw_circle(p, 3.2, Color(0.42, 0.96, 0.72, 0.96))
	if _radar_has_station:
		var sp: Vector2 = c + _radar_station.limit_length(0.92) * rad
		_radar_ctrl.draw_rect(Rect2(sp - Vector2(3.5, 3.5), Vector2(7, 7)), Color(1.0, 0.94, 0.74, 0.96), true)
	_radar_ctrl.draw_circle(c, 2.8, Color(0.98, 0.98, 0.95, 1.0))


func set_hud_visible(vis: bool, persist: bool = true, show_restore_if_hidden: bool = true) -> void:
	_hud_visible = vis
	if persist:
		SettingsStore.save_show_hud(vis)
	if _main_margin:
		_main_margin.visible = vis
	if _reticle_anchor:
		_reticle_anchor.visible = vis
	if _restore_btn:
		_restore_btn.visible = (not vis) and show_restore_if_hidden
	_refresh_settings_ui()


func toggle_hud_visibility() -> void:
	set_hud_visible(not _hud_visible, true)


func is_settings_open() -> bool:
	return _settings_open


func toggle_settings() -> void:
	set_settings_open(not _settings_open)


func set_settings_open(open: bool) -> void:
	var was_open := _settings_open
	_settings_open = open
	if _settings_overlay:
		_settings_overlay.visible = open
	if open:
		_refresh_settings_ui()
	elif was_open:
		settings_closed.emit()
	power_settings_changed.emit()


func _refresh_settings_ui() -> void:
	var pct := int(round(_hud_zoom * 100.0))
	if _zoom_val_lbl:
		_zoom_val_lbl.text = "%d%%" % pct
	if _zoom_slider and absf(_zoom_slider.value - float(pct)) > 0.1:
		_zoom_slider.set_value_no_signal(float(pct))
	for p in _preset_btns.keys():
		_apply_btn_theme(_preset_btns[p], p == pct)
	if _hud_vis_btn:
		_hud_vis_btn.text = "HUD: VISIBLE" if _hud_visible else "HUD: HIDDEN"
		_apply_btn_theme(_hud_vis_btn, _hud_visible)
	if _automine_btn:
		var am := SettingsStore.load_auto_mine()
		_automine_btn.text = "AUTO-MINE: ON" if am else "AUTO-MINE: OFF"
		_apply_btn_theme(_automine_btn, am)
	if _sfx_btn:
		var se := SettingsStore.load_sound_enabled()
		_sfx_btn.text = "SOUND FX: ON" if se else "SOUND FX: OFF"
		_apply_btn_theme(_sfx_btn, se)
	if _fps_btn:
		var fps := SettingsStore.load_target_fps()
		var tag := "ECO" if fps == 30 else ("BAL" if fps == 45 else "MAX")
		_fps_btn.text = "FPS: %d (%s)" % [fps, tag]
		_apply_btn_theme(_fps_btn, fps <= 45)
	if _battery_btn:
		var bs := SettingsStore.load_battery_saver()
		_battery_btn.text = "BATTERY SAVER: ON" if bs else "BATTERY SAVER: OFF"
		_apply_btn_theme(_battery_btn, bs)
	if _sync_url_edit and _sync_url_edit.text.is_empty():
		_sync_url_edit.text = SettingsStore.load_sync_url()
	if _sync_prof_edit and _sync_prof_edit.text.is_empty():
		_sync_prof_edit.text = SettingsStore.load_sync_profile()
	if _sync_key_edit and _sync_key_edit.text.is_empty():
		_sync_key_edit.text = SettingsStore.load_sync_key()
	if _autosync_btn:
		var asy := SettingsStore.load_auto_sync()
		_autosync_btn.text = "AUTO-SYNC: ON" if asy else "AUTO-SYNC: OFF"
		_apply_btn_theme(_autosync_btn, asy)
	if _sync_status_lbl and GameState.cloud_sync:
		_sync_status_lbl.text = "STATUS: " + GameState.cloud_sync.status_text


func _apply_safe_area_margins() -> void:
	if not _main_margin:
		return
	var vp := get_viewport_rect().size
	var safe := DisplayServer.get_display_safe_area()
	var win := Vector2(DisplayServer.window_get_size())
	var sx := vp.x / maxf(1.0, win.x)
	var sy := vp.y / maxf(1.0, win.y)
	var pad := 16.0
	var ml := int(round(maxf(pad, float(safe.position.x) * sx + 10.0)))
	var mt := int(round(maxf(12.0, float(safe.position.y) * sy + 8.0)))
	var mr := int(round(maxf(pad, (win.x - float(safe.end.x)) * sx + 10.0)))
	var mb := int(round(maxf(12.0, (win.y - float(safe.end.y)) * sy + 8.0)))
	_main_margin.add_theme_constant_override("margin_left", ml)
	_main_margin.add_theme_constant_override("margin_top", mt)
	_main_margin.add_theme_constant_override("margin_right", mr)
	_main_margin.add_theme_constant_override("margin_bottom", mb)


func _make_pill(bg: Color, border: Color, rad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(rad)
	return s


func _apply_btn_theme(btn: Button, active: bool) -> void:
	var bg := Color(0.12, 0.19, 0.36, 0.94) if active else Color(0.055, 0.082, 0.17, 0.88)
	var border := Color(0.56, 0.78, 1.0, 0.88) if active else Color(0.56, 0.64, 0.82, 0.38)
	var s := _make_pill(bg, border, 5)
	btn.add_theme_stylebox_override("normal", s)
	var h := s.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.18, 0.27, 0.48, 0.98)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_stylebox_override("focus", s)
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))


func _style_slider(sl: HSlider) -> void:
	sl.add_theme_stylebox_override("slider", _make_pill(Color(0.08, 0.12, 0.22, 0.95), Color(0.56, 0.64, 0.82, 0.45), 3))
	sl.add_theme_stylebox_override("grabber_area", _make_pill(Color(0.45, 0.70, 0.98, 0.95), Color(0.56, 0.78, 1.0, 1.0), 3))
	sl.add_theme_stylebox_override("grabber_area_highlight", _make_pill(Color(0.60, 0.82, 1.0, 1.0), Color(0.75, 0.90, 1.0, 1.0), 3))
