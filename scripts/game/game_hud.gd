class_name GameHud
extends Control

## Playable HollowedNight HUD with live telemetry, circular astrolabe mini-radar,
## world-anchored target lock reticle, touch thumbstick, interactive command crests,
## boss bar, and real-time HUD Zoom (85%–200%, default 130%) Settings modal.

signal drift_pressed
signal ward_pressed
signal scan_pressed
signal dock_pressed
signal map_pressed
signal title_requested

var _hud_zoom := SettingsStore.DEFAULT_HUD_ZOOM
var _hud_visible := true
var _settings_open := false
var _dock_ready := false
var _toast_timer := 0.0

# Radar state
var _radar_station := Vector2.ZERO
var _radar_has_station := false
var _radar_enemies: Array[Vector2] = []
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
var _hull_lbl: Label
var _lumens_lbl: Label
var _contract_lbl: Label
var _pip_row: HBoxContainer

var _center_block: VBoxContainer
var _sector_title: Label
var _divider: TextureRect
var _sector_sub: Label
var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_hp_fill: ColorRect
var _toast_lbl: Label

var _right_cluster: HBoxContainer
var _radar_ctrl: Control
var _map_btn: Button
var _settings_btn: Button
var _settings_gear: SettingsGearIcon
var _restore_btn: Button

var _touch_joy_layer: Control
var _cmd_bar: HBoxContainer
var _cmd_btns: Dictionary = {} # key -> {btn, lbl}
var _fire_held := false

# Settings modal
var _settings_overlay: ColorRect
var _settings_card: PanelContainer
var _zoom_slider: HSlider
var _zoom_val_lbl: Label
var _preset_btns: Dictionary = {}
var _hud_vis_btn: Button
var _autofire_btn: Button
var _sfx_btn: Button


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
	_refresh_contract_label()


func _build_hud() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# World Target Anchor (sits behind MainLayout)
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
	_target_hp_fill.color = Color(0.96, 0.46, 0.58, 0.95)
	_target_hp_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_target_hp_bg.add_child(_target_hp_fill)

	# Touch Joystick Overlay (captures drags on bottom-left / open left screen)
	_touch_joy_layer = Control.new()
	_touch_joy_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_joy_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_joy_layer.draw.connect(_draw_joystick)
	add_child(_touch_joy_layer)

	# Main Margin Layout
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
	_vessel_title.text = "NOCTURNE-IV"
	_vessel_title.add_theme_font_override("font", _font_title)
	_vessel_title.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.97))
	_vessel_title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_vessel_title.add_theme_constant_override("outline_size", 2)
	_vessel_stack.add_child(_vessel_title)

	_hull_lbl = Label.new()
	_hull_lbl.add_theme_font_override("font", _font_sub)
	_hull_lbl.add_theme_color_override("font_color", Color(0.62, 0.82, 1.0, 0.95))
	_hull_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_hull_lbl.add_theme_constant_override("outline_size", 2)
	_vessel_stack.add_child(_hull_lbl)

	_lumens_lbl = Label.new()
	_lumens_lbl.add_theme_font_override("font", _font_sub)
	_lumens_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.64, 0.96))
	_lumens_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_lumens_lbl.add_theme_constant_override("outline_size", 2)
	_vessel_stack.add_child(_lumens_lbl)

	_pip_row = HBoxContainer.new()
	_pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(4):
		var pip := ColorRect.new()
		pip.color = Color(0.95, 0.93, 0.86, 0.92)
		_pip_row.add_child(pip)
	_vessel_stack.add_child(_pip_row)

	_contract_lbl = Label.new()
	_contract_lbl.add_theme_font_override("font", _font_sub)
	_contract_lbl.add_theme_color_override("font_color", Color(0.84, 0.87, 0.95, 0.88))
	_contract_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	_contract_lbl.add_theme_constant_override("outline_size", 2)
	_vessel_stack.add_child(_contract_lbl)

	# Center Sector & Boss Bar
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

	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	_boss_panel.custom_minimum_size = Vector2(360, 0)
	var bsb := _make_pill(Color(0.05, 0.04, 0.09, 0.88), Color(0.95, 0.45, 0.58, 0.72), 4)
	bsb.content_margin_left = 10
	bsb.content_margin_right = 10
	bsb.content_margin_top = 4
	bsb.content_margin_bottom = 6
	_boss_panel.add_theme_stylebox_override("panel", bsb)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 3)
	_boss_panel.add_child(bvb)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "ARCHON SOVEREIGN"
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_override("font", _font_title)
	_boss_name_lbl.add_theme_font_size_override("font_size", 13)
	_boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.86, 0.98))
	bvb.add_child(_boss_name_lbl)
	var bhp_bg := ColorRect.new()
	bhp_bg.custom_minimum_size = Vector2(0, 7)
	bhp_bg.color = Color(0.14, 0.06, 0.10, 0.9)
	bvb.add_child(bhp_bg)
	_boss_hp_fill = ColorRect.new()
	_boss_hp_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_fill.color = Color(0.95, 0.40, 0.54, 0.96)
	bhp_bg.add_child(_boss_hp_fill)
	_center_block.add_child(_boss_panel)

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
	joy_hint.text = "DRAG LEFT TO STEER  ·  WASD / CLICK"
	joy_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	joy_hint.size_flags_vertical = Control.SIZE_SHRINK_END
	joy_hint.add_theme_font_override("font", _font_sub)
	joy_hint.add_theme_font_size_override("font_size", 11)
	joy_hint.add_theme_color_override("font_color", Color(0.78, 0.82, 0.92, 0.62))
	bottom_bar.add_child(joy_hint)

	_cmd_bar = HBoxContainer.new()
	_cmd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(_cmd_bar)

	for spec in [
		["fire", "FIRE", Color(1.0, 0.92, 0.72, 0.96)],
		["drift", "DRIFT", Color(0.95, 0.94, 0.89, 0.94)],
		["ward", "WARD", Color(0.62, 0.82, 1.0, 0.96)],
		["scan", "SCAN", Color(0.95, 0.94, 0.89, 0.94)],
		["dock", "DOCK", Color(0.75, 0.80, 0.90, 0.65)],
	]:
		var btn := _make_crest_button(spec[1], spec[2])
		var lbl := btn.get_node("Lbl") as Label
		_cmd_btns[spec[0]] = {"btn": btn, "lbl": lbl, "base": spec[1]}
		_cmd_bar.add_child(btn)
		match spec[0]:
			"fire":
				btn.button_down.connect(func(): _fire_held = true)
				btn.button_up.connect(func(): _fire_held = false)
			"drift":
				btn.pressed.connect(func(): drift_pressed.emit())
			"ward":
				btn.pressed.connect(func(): ward_pressed.emit())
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
	_settings_overlay.color = Color(0.016, 0.024, 0.055, 0.48)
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
	_settings_card.custom_minimum_size = Vector2(600, 0)
	_settings_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var csb := _make_pill(Color(0.031, 0.047, 0.098, 0.96), Color(0.61, 0.69, 0.83, 0.52), 8)
	csb.content_margin_left = 26
	csb.content_margin_right = 26
	csb.content_margin_top = 20
	csb.content_margin_bottom = 20
	_settings_card.add_theme_stylebox_override("panel", csb)
	center.add_child(_settings_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 11)
	_settings_card.add_child(vb)

	var ttl := Label.new()
	ttl.text = "DISPLAY & CONTROLS"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_override("font", _font_title)
	ttl.add_theme_font_size_override("font_size", 21)
	ttl.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	vb.add_child(ttl)

	var div := TextureRect.new()
	div.texture = _tex_divider
	div.custom_minimum_size = Vector2(360, 14)
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(div)

	var zrow := HBoxContainer.new()
	vb.add_child(zrow)
	var zlbl := Label.new()
	zlbl.text = "HUD ZOOM"
	zlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zlbl.add_theme_font_override("font", _font_sub)
	zlbl.add_theme_font_size_override("font_size", 15)
	zlbl.add_theme_color_override("font_color", Color(0.94, 0.93, 0.88, 0.95))
	zrow.add_child(zlbl)
	_zoom_val_lbl = Label.new()
	_zoom_val_lbl.add_theme_font_override("font", _font_sub)
	_zoom_val_lbl.add_theme_font_size_override("font_size", 16)
	_zoom_val_lbl.add_theme_color_override("font_color", Color(0.56, 0.78, 1.0, 0.98))
	zrow.add_child(_zoom_val_lbl)

	_zoom_slider = HSlider.new()
	_zoom_slider.min_value = 85
	_zoom_slider.max_value = 200
	_zoom_slider.step = 5
	_zoom_slider.focus_mode = Control.FOCUS_NONE
	_zoom_slider.custom_minimum_size = Vector2(0, 28)
	_style_slider(_zoom_slider)
	_zoom_slider.value_changed.connect(func(v: float):
		var z := v / 100.0
		if absf(z - _hud_zoom) > 0.001:
			apply_hud_zoom(z, true)
	)
	vb.add_child(_zoom_slider)

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	vb.add_child(prow)
	for pct in [100, 125, 150, 175, 200]:
		var pb := Button.new()
		pb.text = "%d%%" % pct
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 34)
		pb.focus_mode = Control.FOCUS_NONE
		pb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pb.add_theme_font_override("font", _font_sub)
		pb.add_theme_font_size_override("font_size", 13)
		var cz := float(pct) / 100.0
		pb.pressed.connect(func(): apply_hud_zoom(cz, true))
		prow.add_child(pb)
		_preset_btns[pct] = pb

	# Toggles Row
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	vb.add_child(trow)

	_hud_vis_btn = _make_setting_toggle(trow, "HUD: VISIBLE", toggle_hud_visibility)
	_autofire_btn = _make_setting_toggle(trow, "AUTO-FIRE: ON", func():
		SettingsStore.save_auto_fire(not SettingsStore.load_auto_fire())
		_refresh_settings_ui()
	)
	_sfx_btn = _make_setting_toggle(trow, "SOUND FX: ON", func():
		SettingsStore.save_sound_enabled(not SettingsStore.load_sound_enabled())
		_refresh_settings_ui()
	)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	vb.add_child(footer)

	var rst := Button.new()
	rst.text = "RESET (130%)"
	rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rst.custom_minimum_size = Vector2(0, 38)
	rst.focus_mode = Control.FOCUS_NONE
	rst.add_theme_font_override("font", _font_sub)
	rst.add_theme_font_size_override("font_size", 13)
	_apply_btn_theme(rst, false)
	rst.pressed.connect(func():
		apply_hud_zoom(SettingsStore.DEFAULT_HUD_ZOOM, true)
		set_hud_visible(true, true)
	)
	footer.add_child(rst)

	var title_btn := Button.new()
	title_btn.text = "SAVE & TITLE"
	title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_btn.custom_minimum_size = Vector2(0, 38)
	title_btn.focus_mode = Control.FOCUS_NONE
	title_btn.add_theme_font_override("font", _font_sub)
	title_btn.add_theme_font_size_override("font_size", 13)
	_apply_btn_theme(title_btn, false)
	title_btn.pressed.connect(func():
		set_settings_open(false)
		title_requested.emit()
	)
	footer.add_child(title_btn)

	var done := Button.new()
	done.text = "DONE"
	done.custom_minimum_size = Vector2(140, 38)
	done.focus_mode = Control.FOCUS_NONE
	done.add_theme_font_override("font", _font_sub)
	done.add_theme_font_size_override("font_size", 14)
	_apply_btn_theme(done, true)
	done.pressed.connect(func(): set_settings_open(false))
	footer.add_child(done)


func _make_setting_toggle(parent: HBoxContainer, label_txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 34)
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
		var cs := roundf(62.0 * z)
		_crest_panel.custom_minimum_size = Vector2(cs, cs)
	if _gauge:
		_gauge.hud_zoom = z
		_gauge.queue_redraw()
	if _vessel_stack:
		_vessel_stack.add_theme_constant_override("separation", maxi(1, int(round(2.0 * z))))
	if _vessel_title:
		_vessel_title.add_theme_font_size_override("font_size", int(round(16.0 * z)))
	if _hull_lbl:
		_hull_lbl.add_theme_font_size_override("font_size", int(round(12.0 * z)))
	if _lumens_lbl:
		_lumens_lbl.add_theme_font_size_override("font_size", int(round(12.0 * z)))
	if _contract_lbl:
		_contract_lbl.add_theme_font_size_override("font_size", int(round(11.0 * clampf(z, 0.85, 1.65))))
	if _pip_row:
		_pip_row.add_theme_constant_override("separation", maxi(3, int(round(4.0 * z))))
		for c in _pip_row.get_children():
			if c is ColorRect:
				c.custom_minimum_size = Vector2(roundf(15.0 * z), maxf(3.0, roundf(3.5 * z)))

	if _sector_title:
		_sector_title.add_theme_font_size_override("font_size", int(round(19.0 * z)))
		_sector_title.add_theme_constant_override("outline_size", maxi(2, int(round(2.5 * z))))
	if _divider:
		_divider.custom_minimum_size = Vector2(minf(400.0, roundf(250.0 * clampf(z, 0.85, 1.50))), roundf(11.0 * z))
	if _sector_sub:
		_sector_sub.add_theme_font_size_override("font_size", int(round(11.5 * z)))
		_sector_sub.add_theme_constant_override("outline_size", maxi(1, int(round(2.0 * z))))

	if _right_cluster:
		_right_cluster.add_theme_constant_override("separation", maxi(6, int(round(8.0 * z))))
	if _radar_ctrl:
		var rsz := roundf(74.0 * clampf(z, 0.85, 1.55))
		_radar_ctrl.custom_minimum_size = Vector2(rsz, rsz)
		_radar_ctrl.queue_redraw()
	if _map_btn:
		var ms := maxf(48.0, roundf(52.0 * z))
		_map_btn.custom_minimum_size = Vector2(ms, ms)
		var mlbl := _map_btn.get_node_or_null("Lbl") as Label
		if mlbl:
			mlbl.add_theme_font_size_override("font_size", int(round(11.5 * z)))
	if _settings_btn:
		var ss := maxf(48.0, roundf(52.0 * z))
		_settings_btn.custom_minimum_size = Vector2(ss, ss)
	if _settings_gear:
		_settings_gear.queue_redraw()

	if _target_caption:
		_target_caption.custom_minimum_size = Vector2(roundf(260.0 * z), 24)
		_target_caption.offset_left = -roundf(130.0 * z)
		_target_caption.offset_right = roundf(130.0 * z)
		_target_caption.offset_top = -roundf(28.0 * z)
		_target_caption.offset_bottom = -roundf(4.0 * z)
		_target_caption.add_theme_font_size_override("font_size", int(round(12.0 * z)))

	if _cmd_bar:
		_cmd_bar.add_theme_constant_override("separation", maxi(5, int(round(8.0 * z))))
		var csz := roundf(58.0 * z)
		var clbl := int(round(11.5 * z))
		for k in _cmd_btns.keys():
			var entry: Dictionary = _cmd_btns[k]
			(entry["btn"] as Button).custom_minimum_size = Vector2(csz, csz)
			(entry["lbl"] as Label).add_theme_font_size_override("font_size", clbl)

	_refresh_settings_ui()


func set_sector_info(sec: Dictionary) -> void:
	if _sector_title:
		_sector_title.text = str(sec["name"])
	if _sector_sub:
		_sector_sub.text = "%s  ·  THREAT %d" % [str(sec["subtitle"]), int(sec["threat"])]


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
	_toast_timer = 2.6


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


func sync_live_state(player: PlayerShip, station: StationEntity, enemies: Array[EnemyShip], resources: Array[ResourceNode], boss: EnemyShip) -> void:
	_player_ref = player
	player.touch_firing = _fire_held

	if _gauge:
		_gauge.hull_ratio = clampf(GameState.hull / maxf(1.0, GameState.get_max_hull()), 0.0, 1.0)
		_gauge.aegis_ratio = clampf(GameState.aegis / maxf(1.0, GameState.get_max_aegis()), 0.0, 1.0)
		_gauge.queue_redraw()
	if _hull_lbl:
		_hull_lbl.text = "HULL %d/%d  ·  AEGIS %d/%d" % [
			int(round(GameState.hull)), int(round(GameState.get_max_hull())),
			int(round(GameState.aegis)), int(round(GameState.get_max_aegis())),
		]
	if _lumens_lbl:
		_lumens_lbl.text = "%d LM  ·  CARGO %d/%d" % [
			GameState.lumens, GameState.get_cargo_used(), GameState.get_cargo_capacity(),
		]

	var cds := player.get_cooldown_ratios()
	_update_cmd_cd("drift", "DRIFT", float(cds["drift_left"]))
	_update_cmd_cd("ward", "WARD", float(cds["ward_left"]))
	_update_cmd_cd("scan", "SCAN", float(cds["scan_left"]))

	# Boss Bar
	if _boss_panel:
		if is_instance_valid(boss) and boss.hp > 0.0:
			_boss_panel.visible = true
			_boss_name_lbl.text = boss.display_name
			_boss_hp_fill.anchor_right = clampf(boss.hp / maxf(1.0, boss.max_hp), 0.0, 1.0)
		else:
			_boss_panel.visible = false

	# World-Anchored Target Reticle
	if _reticle_anchor and is_instance_valid(player.locked_target):
		var tgt := player.locked_target
		_reticle_anchor.visible = _hud_visible
		_reticle_anchor.position = tgt.get_global_transform_with_canvas().origin
		var dist_km := player.position.distance_to(tgt.position) / 140.0
		if tgt is EnemyShip:
			var e := tgt as EnemyShip
			_target_caption.text = "%s · %.1f KM" % [e.display_name, dist_km]
			_target_hp_bg.visible = true
			_target_hp_fill.anchor_right = clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
			_reticle_graphic.modulate = Color(1.0, 0.56, 0.66, 0.85)
		elif tgt is ResourceNode:
			var r := tgt as ResourceNode
			_target_caption.text = "%s · %.1f KM" % [r.display_name, dist_km]
			_target_hp_bg.visible = r.node_type == "asteroid"
			_target_hp_fill.anchor_right = clampf(r.hp / maxf(1.0, r.max_hp), 0.0, 1.0)
			_reticle_graphic.modulate = Color(1.0, 0.90, 0.64, 0.85) if r.node_type == "relic" else Color(0.56, 0.78, 1.0, 0.82)
		else:
			_target_hp_bg.visible = false
	elif _reticle_anchor:
		_reticle_anchor.visible = false

	# Mini-Radar data (1600 world px radius)
	var radar_range := 1600.0
	_radar_has_station = is_instance_valid(station)
	if _radar_has_station:
		_radar_station = (station.position - player.position) / radar_range
	_radar_enemies.clear()
	for e in enemies:
		if is_instance_valid(e):
			_radar_enemies.append((e.position - player.position) / radar_range)
	_radar_asteroids.clear()
	_radar_relics.clear()
	for r in resources:
		if is_instance_valid(r):
			var rel := (r.position - player.position) / radar_range
			if r.node_type == "relic":
				_radar_relics.append(rel)
			else:
				_radar_asteroids.append(rel)
	if _radar_ctrl:
		_radar_ctrl.queue_redraw()


func _update_cmd_cd(key: String, base_label: String, left_sec: float) -> void:
	if not _cmd_btns.has(key):
		return
	var entry: Dictionary = _cmd_btns[key]
	var lbl: Label = entry["lbl"]
	if left_sec > 0.05:
		lbl.text = "%.1fs" % left_sec
		lbl.modulate.a = 0.52
	else:
		lbl.text = base_label
		lbl.modulate.a = 1.0


func _draw_radar() -> void:
	var sz := _radar_ctrl.size
	var c := sz * 0.5
	var rad := minf(sz.x, sz.y) * 0.46
	_radar_ctrl.draw_circle(c, rad, Color(0.025, 0.039, 0.086, 0.82))
	_radar_ctrl.draw_arc(c, rad, 0.0, TAU, 40, Color(0.61, 0.69, 0.83, 0.55), 1.4, true)
	_radar_ctrl.draw_arc(c, rad * 0.5, 0.0, TAU, 28, Color(0.45, 0.54, 0.72, 0.25), 1.0, true)

	for a in _radar_asteroids:
		var pt := c + a.limit_length(0.92) * rad
		_radar_ctrl.draw_circle(pt, 2.0, Color(0.56, 0.78, 1.0, 0.60))
	for rl in _radar_relics:
		var pt := c + rl.limit_length(0.92) * rad
		_radar_ctrl.draw_circle(pt, 2.8, Color(1.0, 0.90, 0.60, 0.92))
	if _radar_has_station:
		var sp := c + _radar_station.limit_length(0.90) * rad
		_radar_ctrl.draw_rect(Rect2(sp - Vector2(3, 3), Vector2(6, 6)), Color(0.96, 0.95, 0.90, 0.95), true)
	for e in _radar_enemies:
		var ep := c + e.limit_length(0.92) * rad
		_radar_ctrl.draw_circle(ep, 2.8, Color(0.98, 0.44, 0.58, 0.95))
	_radar_ctrl.draw_circle(c, 2.5, Color(0.97, 0.98, 1.0, 1.0))


func _input(event: InputEvent) -> void:
	if not visible or _settings_open:
		return
	var vp_w := get_viewport_rect().size.x
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _joy_touch_idx == -1 and st.position.x < vp_w * 0.48:
			_joy_touch_idx = st.index
			_joy_origin = st.position
			_joy_knob = st.position
			_touch_joy_layer.queue_redraw()
		elif not st.pressed and st.index == _joy_touch_idx:
			_joy_touch_idx = -1
			if _player_ref:
				_player_ref.touch_move_vec = Vector2.ZERO
			_touch_joy_layer.queue_redraw()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch_idx:
			var delta_v := sd.position - _joy_origin
			if delta_v.length() > _joy_radius:
				delta_v = delta_v.normalized() * _joy_radius
			_joy_knob = _joy_origin + delta_v
			if _player_ref:
				_player_ref.touch_move_vec = delta_v / _joy_radius
			_touch_joy_layer.queue_redraw()


func _draw_joystick() -> void:
	if _joy_touch_idx == -1:
		return
	_touch_joy_layer.draw_circle(_joy_origin, _joy_radius, Color(0.04, 0.06, 0.14, 0.35))
	_touch_joy_layer.draw_arc(_joy_origin, _joy_radius, 0.0, TAU, 40, Color(0.62, 0.82, 1.0, 0.55), 1.8, true)
	_touch_joy_layer.draw_circle(_joy_knob, 18.0, Color(0.96, 0.95, 0.90, 0.65))


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl:
			_toast_lbl.visible = false


func set_hud_visible(state: bool, persist: bool = true, allow_restore_btn: bool = true) -> void:
	_hud_visible = state
	if persist:
		SettingsStore.save_show_hud(_hud_visible)
	if _main_layout:
		_main_layout.visible = _hud_visible
	if _reticle_anchor:
		_reticle_anchor.visible = _hud_visible
	if _restore_btn:
		_restore_btn.visible = allow_restore_btn and not _hud_visible
	_refresh_settings_ui()


func toggle_hud_visibility() -> void:
	set_hud_visible(not _hud_visible, true)


func set_settings_open(open_state: bool) -> void:
	_settings_open = open_state
	if _settings_overlay:
		_settings_overlay.visible = _settings_open
	_refresh_settings_ui()


func toggle_settings() -> void:
	set_settings_open(not _settings_open)


func is_settings_open() -> bool:
	return _settings_open


func _refresh_settings_ui() -> void:
	var pct := int(round(_hud_zoom * 100.0))
	if _zoom_val_lbl:
		_zoom_val_lbl.text = "%d%%" % pct
	if _zoom_slider and int(round(_zoom_slider.value)) != pct:
		_zoom_slider.set_value_no_signal(pct)
	for p in _preset_btns.keys():
		_apply_btn_theme(_preset_btns[p], p == pct)
	if _hud_vis_btn:
		_hud_vis_btn.text = "HUD: VISIBLE" if _hud_visible else "HUD: HIDDEN"
		_apply_btn_theme(_hud_vis_btn, _hud_visible)
	if _autofire_btn:
		var af := SettingsStore.load_auto_fire()
		_autofire_btn.text = "AUTO-FIRE: ON" if af else "AUTO-FIRE: OFF"
		_apply_btn_theme(_autofire_btn, af)
	if _sfx_btn:
		var sx := SettingsStore.load_sound_enabled()
		_sfx_btn.text = "SOUND FX: ON" if sx else "SOUND FX: OFF"
		_apply_btn_theme(_sfx_btn, sx)


func _style_slider(slider: HSlider) -> void:
	var track := _make_pill(Color(0.08, 0.11, 0.21, 0.95), Color(0.56, 0.64, 0.82, 0.35), 4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := _make_pill(Color(0.56, 0.78, 1.0, 0.80), Color(0.56, 0.78, 1.0, 0.80), 4)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	var grab := _make_grabber(Color(0.96, 0.95, 0.91, 1.0), Color(0.56, 0.78, 1.0, 0.95))
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.add_theme_icon_override("grabber", grab)
	slider.add_theme_icon_override("grabber_highlight", grab)


func _make_grabber(fill_col: Color, rim_col: Color) -> ImageTexture:
	var sz := 20
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz - 1, sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x, y).distance_to(c)
			if d <= 5.5:
				img.set_pixel(x, y, fill_col)
			elif d <= 8.5:
				img.set_pixel(x, y, rim_col)
	return ImageTexture.create_from_image(img)


func _apply_btn_theme(btn: Button, active: bool) -> void:
	var bg := Color(0.11, 0.17, 0.31, 0.92) if active else Color(0.055, 0.078, 0.16, 0.88)
	var border := Color(0.56, 0.78, 1.0, 0.88) if active else Color(0.56, 0.64, 0.82, 0.38)
	btn.add_theme_stylebox_override("normal", _make_pill(bg, border, 5))
	btn.add_theme_stylebox_override("hover", _make_pill(Color(0.16, 0.24, 0.42, 0.96), Color(0.75, 0.89, 1.0, 0.95), 5))
	btn.add_theme_stylebox_override("pressed", _make_pill(Color(0.20, 0.30, 0.50, 0.98), Color(0.96, 0.95, 0.91, 1.0), 5))
	btn.add_theme_stylebox_override("focus", _make_pill(bg, border, 5))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))


func _make_pill(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s


func _apply_safe_area_margins() -> void:
	var screen_sz := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var vp_sz := get_viewport_rect().size
	if screen_sz.x <= 0 or screen_sz.y <= 0 or vp_sz.x <= 0:
		return
	var sx := vp_sz.x / float(screen_sz.x)
	var sy := vp_sz.y / float(screen_sz.y)
	if _main_margin:
		_main_margin.add_theme_constant_override("margin_left", maxi(24, int(round(safe.position.x * sx)) + 16))
		_main_margin.add_theme_constant_override("margin_top", maxi(16, int(round(safe.position.y * sy)) + 12))
		_main_margin.add_theme_constant_override("margin_right", maxi(24, int(round((screen_sz.x - (safe.position.x + safe.size.x)) * sx)) + 16))
		_main_margin.add_theme_constant_override("margin_bottom", maxi(16, int(round((screen_sz.y - (safe.position.y + safe.size.y)) * sy)) + 12))
