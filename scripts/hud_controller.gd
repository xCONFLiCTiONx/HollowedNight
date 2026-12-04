extends Control
class_name HudController

## Drives live HollowedNight HUD styling, responsive layout-aware HUD zoom
## (85%–200%, default 130%), persistent settings, and an authentic dark
## gothic-sci-fi Settings modal that previews HUD scale changes in real time.

var _time := 0.0
var _hud_zoom := SettingsStore.DEFAULT_HUD_ZOOM
var _hud_visible := true
var _settings_open := false

@onready var _reticle_anchor: Control = $WorldTargetAnchor
@onready var _reticle_panel: Control = $WorldTargetAnchor/TargetReticle
@onready var _reticle_tex: TextureRect = $WorldTargetAnchor/TargetReticle/ReticleGraphic
@onready var _target_caption: Label = $WorldTargetAnchor/TargetReticle/TargetCaption

@onready var _main_layout: VBoxContainer = $MainLayout
@onready var _top_bar: HBoxContainer = $MainLayout/TopBar
@onready var _left_vessel_block: HBoxContainer = $MainLayout/TopBar/LeftVesselBlock
@onready var _vessel_crest_panel: Control = $MainLayout/TopBar/LeftVesselBlock/VesselCrestPanel
@onready var _hull_arc: VesselGaugeOverlay = $MainLayout/TopBar/LeftVesselBlock/VesselCrestPanel/GaugeOverlay
@onready var _vessel_text_stack: VBoxContainer = $MainLayout/TopBar/LeftVesselBlock/VesselTextStack
@onready var _vessel_title: Label = $MainLayout/TopBar/LeftVesselBlock/VesselTextStack/VesselTitle
@onready var _hull_status: Label = $MainLayout/TopBar/LeftVesselBlock/VesselTextStack/HullStatus
@onready var _pip_container: HBoxContainer = $MainLayout/TopBar/LeftVesselBlock/VesselTextStack/PipRow

@onready var _center_block: VBoxContainer = $MainLayout/TopBar/CenterSectorBlock
@onready var _game_title: Label = $MainLayout/TopBar/CenterSectorBlock/GameTitle
@onready var _divider: TextureRect = $MainLayout/TopBar/CenterSectorBlock/Divider
@onready var _sector_sub: Label = $MainLayout/TopBar/CenterSectorBlock/SectorSub

@onready var _right_cluster: HBoxContainer = $MainLayout/TopBar/RightCluster
@onready var _right_telemetry_block: PanelContainer = $MainLayout/TopBar/RightCluster/RightTelemetryBlock
@onready var _right_vbox: VBoxContainer = $MainLayout/TopBar/RightCluster/RightTelemetryBlock/RightVBox
@onready var _telemetry_top: Label = $MainLayout/TopBar/RightCluster/RightTelemetryBlock/RightVBox/TelemetryTop
@onready var _telemetry_bot: Label = $MainLayout/TopBar/RightCluster/RightTelemetryBlock/RightVBox/TelemetryBot
@onready var _settings_btn: Button = $MainLayout/TopBar/RightCluster/SettingsBtn
@onready var _settings_gear: SettingsGearIcon = $MainLayout/TopBar/RightCluster/SettingsBtn/GearIcon

@onready var _bottom_left_note: Label = $MainLayout/BottomBar/BottomLeftNote
@onready var _command_bar: HBoxContainer = $MainLayout/BottomBar/CommandBar

var _restore_btn: Button
var _settings_overlay: ColorRect
var _settings_card: PanelContainer
var _zoom_slider: HSlider
var _zoom_value_label: Label
var _preset_buttons: Dictionary = {}
var _hud_toggle_btn: Button

var _font_title: Font
var _font_sub: Font
var _tex_divider: Texture2D
var _tex_cmd: Texture2D


func _ready() -> void:
	_font_title = _game_title.get_theme_font("font") if _game_title else load("res://assets/fonts/Cinzel-Variable.ttf")
	_font_sub = _hull_status.get_theme_font("font") if _hull_status else load("res://assets/fonts/Exo2-Variable.ttf")
	_tex_divider = load("res://assets/ui/hud_frame_divider.png") as Texture2D
	_tex_cmd = load("res://assets/ui/hud_command_crest.png") as Texture2D

	_hud_zoom = SettingsStore.load_hud_zoom()
	_hud_visible = SettingsStore.load_show_hud()

	_wire_settings_button()
	_build_restore_button()
	_build_settings_modal()

	apply_hud_zoom(_hud_zoom, false)
	set_hud_visible(_hud_visible, false)


func _wire_settings_button() -> void:
	if not _settings_btn:
		return
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	_settings_btn.add_theme_stylebox_override("normal", empty)
	_settings_btn.add_theme_stylebox_override("hover", _make_pill_style(Color(0.10, 0.15, 0.28, 0.45), Color(0.56, 0.78, 1.0, 0.65), 6))
	_settings_btn.add_theme_stylebox_override("pressed", _make_pill_style(Color(0.16, 0.24, 0.42, 0.65), Color(0.95, 0.94, 0.89, 0.85), 6))
	_settings_btn.add_theme_stylebox_override("focus", empty)
	_settings_btn.pressed.connect(toggle_settings)


func _build_restore_button() -> void:
	_restore_btn = Button.new()
	_restore_btn.name = "RestoreSettingsBtn"
	_restore_btn.focus_mode = Control.FOCUS_NONE
	_restore_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_restore_btn.anchor_left = 1.0
	_restore_btn.anchor_right = 1.0
	_restore_btn.anchor_top = 0.0
	_restore_btn.anchor_bottom = 0.0
	_restore_btn.offset_left = -64.0
	_restore_btn.offset_top = 0.0
	_restore_btn.offset_right = 0.0
	_restore_btn.offset_bottom = 64.0
	_restore_btn.custom_minimum_size = Vector2(64, 64)
	_restore_btn.visible = false
	_restore_btn.tooltip_text = "Open Settings"

	var empty := StyleBoxEmpty.new()
	_restore_btn.add_theme_stylebox_override("normal", empty)
	_restore_btn.add_theme_stylebox_override("hover", _make_pill_style(Color(0.08, 0.12, 0.22, 0.55), Color(0.56, 0.78, 1.0, 0.6), 6))
	_restore_btn.add_theme_stylebox_override("pressed", _make_pill_style(Color(0.14, 0.20, 0.36, 0.75), Color(0.95, 0.94, 0.89, 0.85), 6))
	_restore_btn.add_theme_stylebox_override("focus", empty)

	if _tex_cmd:
		var frame := TextureRect.new()
		frame.texture = _tex_cmd
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_restore_btn.add_child(frame)

	var gear := SettingsGearIcon.new()
	gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_restore_btn.add_child(gear)

	_restore_btn.pressed.connect(func(): set_settings_open(true))
	add_child(_restore_btn)


func _build_settings_modal() -> void:
	_settings_overlay = ColorRect.new()
	_settings_overlay.name = "SettingsOverlay"
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.color = Color(0.016, 0.024, 0.055, 0.44)
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.visible = false
	_settings_overlay.gui_input.connect(_on_overlay_gui_input)
	add_child(_settings_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_overlay.add_child(center)

	_settings_card = PanelContainer.new()
	_settings_card.name = "SettingsCard"
	_settings_card.custom_minimum_size = Vector2(580, 0)
	_settings_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var card_style := _make_pill_style(Color(0.031, 0.047, 0.098, 0.95), Color(0.61, 0.69, 0.83, 0.52), 8)
	card_style.content_margin_left = 28.0
	card_style.content_margin_top = 22.0
	card_style.content_margin_right = 28.0
	card_style.content_margin_bottom = 22.0
	_settings_card.add_theme_stylebox_override("panel", card_style)
	center.add_child(_settings_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_settings_card.add_child(vbox)

	# Title & Divider
	var title := Label.new()
	title.text = "DISPLAY SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_title:
		title.add_theme_font_override("font", _font_title)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.96, 0.95, 0.91, 0.97))
	vbox.add_child(title)

	if _tex_divider:
		var div := TextureRect.new()
		div.texture = _tex_divider
		div.custom_minimum_size = Vector2(360, 14)
		div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		div.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vbox.add_child(div)

	# HUD Zoom Header Row
	var zoom_hdr := HBoxContainer.new()
	vbox.add_child(zoom_hdr)

	var zoom_lbl := Label.new()
	zoom_lbl.text = "HUD ZOOM"
	zoom_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _font_sub:
		zoom_lbl.add_theme_font_override("font", _font_sub)
	zoom_lbl.add_theme_font_size_override("font_size", 15)
	zoom_lbl.add_theme_color_override("font_color", Color(0.92, 0.91, 0.87, 0.94))
	zoom_hdr.add_child(zoom_lbl)

	_zoom_value_label = Label.new()
	_zoom_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _font_sub:
		_zoom_value_label.add_theme_font_override("font", _font_sub)
	_zoom_value_label.add_theme_font_size_override("font_size", 17)
	_zoom_value_label.add_theme_color_override("font_color", Color(0.56, 0.78, 1.0, 0.98))
	zoom_hdr.add_child(_zoom_value_label)

	# Custom Styled HSlider
	_zoom_slider = HSlider.new()
	_zoom_slider.min_value = int(round(SettingsStore.MIN_HUD_ZOOM * 100.0))
	_zoom_slider.max_value = int(round(SettingsStore.MAX_HUD_ZOOM * 100.0))
	_zoom_slider.step = 5
	_zoom_slider.focus_mode = Control.FOCUS_NONE
	_zoom_slider.custom_minimum_size = Vector2(0, 32)
	_style_slider(_zoom_slider)
	_zoom_slider.value_changed.connect(_on_slider_value_changed)
	vbox.add_child(_zoom_slider)

	# Preset Scale Row
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	vbox.add_child(preset_row)

	for pct in [100, 125, 150, 175, 200]:
		var btn := Button.new()
		btn.text = "%d%%" % pct
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if _font_sub:
			btn.add_theme_font_override("font", _font_sub)
		btn.add_theme_font_size_override("font_size", 14)
		var captured_zoom := float(pct) / 100.0
		btn.pressed.connect(func(): apply_hud_zoom(captured_zoom, true))
		preset_row.add_child(btn)
		_preset_buttons[pct] = btn

	# Show HUD Row
	var vis_row := HBoxContainer.new()
	vis_row.add_theme_constant_override("separation", 12)
	vbox.add_child(vis_row)

	var vis_lbl := Label.new()
	vis_lbl.text = "HUD OVERLAY"
	vis_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vis_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if _font_sub:
		vis_lbl.add_theme_font_override("font", _font_sub)
	vis_lbl.add_theme_font_size_override("font_size", 15)
	vis_lbl.add_theme_color_override("font_color", Color(0.92, 0.91, 0.87, 0.94))
	vis_row.add_child(vis_lbl)

	_hud_toggle_btn = Button.new()
	_hud_toggle_btn.custom_minimum_size = Vector2(148, 36)
	_hud_toggle_btn.focus_mode = Control.FOCUS_NONE
	_hud_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _font_sub:
		_hud_toggle_btn.add_theme_font_override("font", _font_sub)
	_hud_toggle_btn.add_theme_font_size_override("font_size", 13)
	_hud_toggle_btn.pressed.connect(toggle_hud_visibility)
	vis_row.add_child(_hud_toggle_btn)

	# Footer Row
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	vbox.add_child(footer)

	var reset_btn := Button.new()
	reset_btn.text = "RESET DEFAULT (130%)"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.custom_minimum_size = Vector2(0, 40)
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _font_sub:
		reset_btn.add_theme_font_override("font", _font_sub)
	reset_btn.add_theme_font_size_override("font_size", 13)
	_apply_button_theme(reset_btn, false)
	reset_btn.pressed.connect(func():
		apply_hud_zoom(SettingsStore.DEFAULT_HUD_ZOOM, true)
		set_hud_visible(true, true)
	)
	footer.add_child(reset_btn)

	var done_btn := Button.new()
	done_btn.text = "DONE"
	done_btn.custom_minimum_size = Vector2(148, 40)
	done_btn.focus_mode = Control.FOCUS_NONE
	done_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _font_sub:
		done_btn.add_theme_font_override("font", _font_sub)
	done_btn.add_theme_font_size_override("font_size", 14)
	_apply_button_theme(done_btn, true)
	done_btn.pressed.connect(func(): set_settings_open(false))
	footer.add_child(done_btn)


func _on_overlay_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _settings_card and not _settings_card.get_global_rect().has_point(event.position):
			set_settings_open(false)


func _on_slider_value_changed(val: float) -> void:
	var z := val / 100.0
	if absf(z - _hud_zoom) > 0.001:
		apply_hud_zoom(z, true)


func apply_hud_zoom(zoom: float, persist: bool = true) -> void:
	_hud_zoom = SettingsStore.clamp_hud_zoom(zoom)
	if persist:
		SettingsStore.save_hud_zoom(_hud_zoom)

	var z := _hud_zoom

	# Top-left Vessel Block
	if _left_vessel_block:
		_left_vessel_block.add_theme_constant_override("separation", int(round(12.0 * z)))
	if _vessel_crest_panel:
		var cs := roundf(70.0 * z)
		_vessel_crest_panel.custom_minimum_size = Vector2(cs, cs)
	if _hull_arc:
		_hull_arc.hud_zoom = z
		_hull_arc.queue_redraw()
	if _vessel_text_stack:
		_vessel_text_stack.add_theme_constant_override("separation", maxi(2, int(round(3.0 * z))))
	if _vessel_title:
		_vessel_title.add_theme_font_size_override("font_size", int(round(17.0 * z)))
	if _hull_status:
		_hull_status.add_theme_font_size_override("font_size", int(round(12.5 * z)))
	if _pip_container:
		_pip_container.add_theme_constant_override("separation", maxi(3, int(round(5.0 * z))))
		for child in _pip_container.get_children():
			if child is ColorRect:
				child.custom_minimum_size = Vector2(roundf(16.0 * z), maxf(3.0, roundf(3.5 * z)))

	# Top-center Sector Block
	if _center_block:
		_center_block.add_theme_constant_override("separation", maxi(1, int(round(2.0 * z))))
	if _game_title:
		_game_title.add_theme_font_size_override("font_size", int(round(21.0 * z)))
		_game_title.add_theme_constant_override("outline_size", maxi(2, int(round(2.8 * z))))
	if _divider:
		_divider.custom_minimum_size = Vector2(minf(430.0, roundf(285.0 * clampf(z, 0.85, 1.50))), roundf(12.0 * z))
	if _sector_sub:
		_sector_sub.add_theme_font_size_override("font_size", int(round(12.5 * z)))
		_sector_sub.add_theme_constant_override("outline_size", maxi(1, int(round(2.0 * z))))

	# Top-right Cluster & Settings Button
	if _right_cluster:
		_right_cluster.add_theme_constant_override("separation", maxi(6, int(round(10.0 * z))))
	if _telemetry_top:
		_telemetry_top.add_theme_font_size_override("font_size", int(round(12.5 * z)))
	if _telemetry_bot:
		_telemetry_bot.add_theme_font_size_override("font_size", int(round(11.5 * z)))
	if _right_vbox:
		_right_vbox.add_theme_constant_override("separation", maxi(2, int(round(2.5 * z))))
	if _right_telemetry_block:
		var pill := _right_telemetry_block.get_theme_stylebox("panel") as StyleBoxFlat
		if pill:
			pill.content_margin_left = roundf(12.0 * clampf(z, 0.85, 1.5))
			pill.content_margin_right = roundf(12.0 * clampf(z, 0.85, 1.5))
			pill.content_margin_top = roundf(5.0 * clampf(z, 0.85, 1.5))
			pill.content_margin_bottom = roundf(5.0 * clampf(z, 0.85, 1.5))
	if _settings_btn:
		var bs := maxf(50.0, roundf(54.0 * z))
		_settings_btn.custom_minimum_size = Vector2(bs, bs)
	if _settings_gear:
		_settings_gear.queue_redraw()

	# World-Anchored Sanctuary Caption
	if _target_caption:
		var cap_half := roundf(145.0 * z)
		_target_caption.offset_left = -cap_half
		_target_caption.offset_right = cap_half
		_target_caption.offset_top = roundf(5.0 * z)
		_target_caption.offset_bottom = roundf(28.0 * z)
		_target_caption.add_theme_font_size_override("font_size", int(round(12.5 * z)))
		_target_caption.add_theme_constant_override("outline_size", maxi(1, int(round(2.0 * z))))

	# Bottom Bar
	if _bottom_left_note:
		_bottom_left_note.add_theme_font_size_override("font_size", int(round(11.5 * z)))
	if _command_bar:
		_command_bar.add_theme_constant_override("separation", maxi(6, int(round(9.0 * z))))
		var cmd_sz := roundf(58.0 * z)
		var lbl_sz := int(round(11.5 * z))
		for cmd in _command_bar.get_children():
			if cmd is Control:
				cmd.custom_minimum_size = Vector2(cmd_sz, cmd_sz)
				var lbl := cmd.get_node_or_null("Lbl") as Label
				if lbl:
					lbl.add_theme_font_size_override("font_size", lbl_sz)

	_refresh_settings_ui()


func set_hud_visible(visible_state: bool, persist: bool = true) -> void:
	_hud_visible = visible_state
	if persist:
		SettingsStore.save_show_hud(_hud_visible)
	if _main_layout:
		_main_layout.visible = _hud_visible
	if _reticle_anchor:
		_reticle_anchor.visible = _hud_visible
	if _restore_btn:
		_restore_btn.visible = not _hud_visible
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


func get_hud_zoom() -> float:
	return _hud_zoom


func _refresh_settings_ui() -> void:
	var pct := int(round(_hud_zoom * 100.0))
	if _zoom_value_label:
		_zoom_value_label.text = "%d%%" % pct
	if _zoom_slider and int(round(_zoom_slider.value)) != pct:
		_zoom_slider.set_value_no_signal(pct)
	for preset_pct in _preset_buttons.keys():
		var btn: Button = _preset_buttons[preset_pct]
		_apply_button_theme(btn, preset_pct == pct)
	if _hud_toggle_btn:
		_hud_toggle_btn.text = "VISIBLE" if _hud_visible else "HIDDEN"
		_apply_button_theme(_hud_toggle_btn, _hud_visible)


func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.08, 0.11, 0.21, 0.95)
	track.border_color = Color(0.56, 0.64, 0.82, 0.35)
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	track.content_margin_top = 4.0
	track.content_margin_bottom = 4.0

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.56, 0.78, 1.0, 0.78)
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 4.0
	fill.content_margin_bottom = 4.0

	var grabber := _make_grabber_texture(Color(0.96, 0.95, 0.91, 1.0), Color(0.56, 0.78, 1.0, 0.95))
	var grabber_hi := _make_grabber_texture(Color(1.0, 0.99, 0.95, 1.0), Color(0.75, 0.89, 1.0, 1.0))

	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.add_theme_icon_override("grabber", grabber)
	slider.add_theme_icon_override("grabber_highlight", grabber_hi)


func _make_grabber_texture(fill_col: Color, rim_col: Color) -> ImageTexture:
	var sz := 20
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz - 1, sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x, y).distance_to(center)
			if d <= 5.5:
				img.set_pixel(x, y, fill_col)
			elif d <= 8.2:
				img.set_pixel(x, y, rim_col)
			elif d <= 9.4:
				var a := clampf(1.0 - (d - 8.2) / 1.2, 0.0, 1.0)
				img.set_pixel(x, y, Color(rim_col.r, rim_col.g, rim_col.b, a * 0.65))
	return ImageTexture.create_from_image(img)


func _apply_button_theme(btn: Button, active: bool) -> void:
	var bg := Color(0.11, 0.17, 0.31, 0.90) if active else Color(0.055, 0.078, 0.16, 0.88)
	var border := Color(0.56, 0.78, 1.0, 0.88) if active else Color(0.56, 0.64, 0.82, 0.38)
	var hover_bg := Color(0.15, 0.23, 0.40, 0.95) if active else Color(0.09, 0.13, 0.25, 0.94)
	var txt_col := Color(0.97, 0.96, 0.92, 0.98) if active else Color(0.84, 0.87, 0.94, 0.90)

	btn.add_theme_stylebox_override("normal", _make_pill_style(bg, border, 5))
	btn.add_theme_stylebox_override("hover", _make_pill_style(hover_bg, Color(0.70, 0.86, 1.0, 0.92), 5))
	btn.add_theme_stylebox_override("pressed", _make_pill_style(Color(0.18, 0.28, 0.48, 0.98), Color(0.96, 0.95, 0.91, 0.95), 5))
	btn.add_theme_stylebox_override("focus", _make_pill_style(bg, border, 5))
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", Color(0.98, 0.98, 0.95, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))


func _make_pill_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	return sb


func _process(delta: float) -> void:
	_time += delta
	if _reticle_tex:
		var s := 1.0 + sin(_time * 1.35) * 0.018
		_reticle_tex.scale = Vector2(s, s)
		_reticle_tex.modulate.a = 0.72 + sin(_time * 1.35) * 0.12

	if _pip_container:
		var idx := 0
		for child in _pip_container.get_children():
			if child is ColorRect:
				var pulse := 0.78 + 0.22 * sin(_time * 1.8 - float(idx) * 0.55)
				child.modulate.a = pulse
			idx += 1

	if _hull_arc:
		_hull_arc.queue_redraw()
