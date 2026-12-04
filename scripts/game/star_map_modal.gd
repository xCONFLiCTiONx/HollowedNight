class_name StarMapModal
extends Control

## Interactive 2D Constellation Star Chart for the 10-Sector Gothic Star Cluster.
## Displays security bands, Citadels/Keepstars, available ores, deployed Barges,
## and golden NPC Secret Stash beacons!

signal warp_selected(sector_id: String)
signal closed

var _selected_id := "sanctuary_reach"
var _font_title: Font
var _font_sub: Font
var _chart_canvas: Control
var _info_name: Label
var _info_sub: Label
var _info_meta: Label
var _warp_btn: Button
var _node_rects: Dictionary = {}


func _ready() -> void:
	_font_title = load("res://assets/fonts/Cinzel-Variable.ttf") as Font
	_font_sub = load("res://assets/fonts/Exo2-Variable.ttf") as Font
	_build_ui()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.016, 0.024, 0.055, 0.60)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			hide_modal()
	)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1060, 580)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.031, 0.047, 0.098, 0.97)
	sb.border_color = Color(0.61, 0.69, 0.83, 0.52)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 26.0
	sb.content_margin_right = 26.0
	sb.content_margin_top = 18.0
	sb.content_margin_bottom = 18.0
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "GOTHIC STAR CLUSTER  ·  WARP ASTROLABE"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", _font_title)
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	vb.add_child(hdr)

	var div := TextureRect.new()
	div.texture = load("res://assets/ui/hud_frame_divider.png") as Texture2D
	div.custom_minimum_size = Vector2(400, 12)
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(div)

	_chart_canvas = Control.new()
	_chart_canvas.custom_minimum_size = Vector2(0, 340)
	_chart_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart_canvas.draw.connect(_draw_chart)
	_chart_canvas.gui_input.connect(_on_chart_input)
	vb.add_child(_chart_canvas)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	vb.add_child(footer)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 3)
	footer.add_child(info_vb)

	_info_name = Label.new()
	_info_name.add_theme_font_override("font", _font_title)
	_info_name.add_theme_font_size_override("font_size", 19)
	_info_name.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	info_vb.add_child(_info_name)

	_info_sub = Label.new()
	_info_sub.add_theme_font_override("font", _font_sub)
	_info_sub.add_theme_font_size_override("font_size", 13)
	_info_sub.add_theme_color_override("font_color", Color(0.62, 0.82, 1.0, 0.94))
	info_vb.add_child(_info_sub)

	_info_meta = Label.new()
	_info_meta.add_theme_font_override("font", _font_sub)
	_info_meta.add_theme_font_size_override("font_size", 12)
	_info_meta.add_theme_color_override("font_color", Color(0.84, 0.87, 0.94, 0.90))
	info_vb.add_child(_info_meta)

	_warp_btn = Button.new()
	_warp_btn.text = "ENGAGE WARP"
	_warp_btn.custom_minimum_size = Vector2(190, 44)
	_warp_btn.focus_mode = Control.FOCUS_NONE
	_warp_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_warp_btn.add_theme_font_override("font", _font_sub)
	_warp_btn.add_theme_font_size_override("font_size", 14)
	_style_btn(_warp_btn, true)
	_warp_btn.pressed.connect(func():
		var target := _selected_id
		hide_modal()
		warp_selected.emit(target)
	)
	footer.add_child(_warp_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(120, 44)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.add_theme_font_override("font", _font_sub)
	close_btn.add_theme_font_size_override("font_size", 13)
	_style_btn(close_btn, false)
	close_btn.pressed.connect(hide_modal)
	footer.add_child(close_btn)


func open_modal() -> void:
	_selected_id = GameState.current_sector_id
	visible = true
	_refresh_selection()
	_chart_canvas.queue_redraw()


func hide_modal() -> void:
	visible = false
	closed.emit()


func _on_chart_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for sid in _node_rects.keys():
			var cpos: Vector2 = _node_rects[sid]
			if ev.position.distance_to(cpos) <= 44.0:
				_selected_id = sid
				_refresh_selection()
				_chart_canvas.queue_redraw()
				return


func _has_secret_stash(sector_id: String) -> bool:
	for rs in GameState.rumor_stashes:
		if str(rs.get("sector_id", "")) == sector_id and not bool(rs.get("claimed", false)):
			return true
	return false


func _barge_count(sector_id: String) -> int:
	var n := 0
	for b in GameState.deployed_barges:
		if str(b.get("sector_id", "")) == sector_id:
			n += 1
	return n


func _refresh_selection() -> void:
	var sec: Dictionary = GameData.SECTORS[_selected_id]
	var cur: Dictionary = GameData.SECTORS[GameState.current_sector_id]
	var is_here := _selected_id == GameState.current_sector_id
	var linked := (cur["links"] as Array).has(_selected_id)

	_info_name.text = "%s  (%s)" % [str(sec["name"]), str(sec["region"])]
	_info_sub.text = "%s  ·  Market %.0f%%  ·  %s" % [str(sec["subtitle"]), float(sec["market_mult"]) * 100.0, str(sec["station_name"])]
	var ore_names: Array[String] = []
	for oid in sec["ores"]:
		ore_names.append(str(GameData.ORES[oid]["name"]))
	var extra := ""
	if _has_secret_stash(_selected_id):
		extra += "  ·  ★ SECRET STASH CHARTED"
	var bc := _barge_count(_selected_id)
	if bc > 0:
		extra += "  ·  %d BARGE(S)" % bc
	_info_meta.text = "Ores: %s%s" % [", ".join(ore_names), extra]

	if is_here:
		_warp_btn.text = "CURRENT SECTOR"
		_warp_btn.disabled = true
	elif linked or GameState.discovered_sectors.has(_selected_id):
		_warp_btn.text = "ENGAGE WARP"
		_warp_btn.disabled = false
	else:
		_warp_btn.text = "WARP VIA LINKED"
		_warp_btn.disabled = true


func _draw_chart() -> void:
	var sz := _chart_canvas.size
	_chart_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.020, 0.031, 0.067, 0.94), true)
	_chart_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.56, 0.64, 0.82, 0.28), false, 1.0)

	_node_rects.clear()
	for sid in GameData.SECTOR_ORDER:
		var norm: Vector2 = GameData.SECTORS[sid]["map_pos"]
		_node_rects[sid] = Vector2(norm.x * sz.x, norm.y * sz.y)

	var drawn_pairs := {}
	for sid in GameData.SECTOR_ORDER:
		var p0: Vector2 = _node_rects[sid]
		for link in GameData.SECTORS[sid]["links"]:
			var lstr := str(link)
			var key := "%s_%s" % ([sid, lstr] if sid < lstr else [lstr, sid])
			if drawn_pairs.has(key):
				continue
			drawn_pairs[key] = true
			var p1: Vector2 = _node_rects[lstr]
			var active_lane: bool = (sid == GameState.current_sector_id or lstr == GameState.current_sector_id)
			var lane_col := Color(0.56, 0.78, 1.0, 0.72) if active_lane else Color(0.42, 0.50, 0.70, 0.32)
			_chart_canvas.draw_line(p0, p1, lane_col, 2.2 if active_lane else 1.3, true)

	for sid in GameData.SECTOR_ORDER:
		var sec: Dictionary = GameData.SECTORS[sid]
		var pos: Vector2 = _node_rects[sid]
		var is_cur: bool = (sid == GameState.current_sector_id)
		var is_sel: bool = (sid == _selected_id)
		var sec_val := float(sec["security"])
		var fill := Color(0.45, 0.90, 0.68, 0.95) if sec_val >= 0.6 else (Color(1.0, 0.78, 0.42, 0.95) if sec_val >= 0.2 else Color(0.92, 0.52, 0.82, 0.95))

		if is_sel:
			_chart_canvas.draw_arc(pos, 24.0, 0.0, TAU, 32, Color(0.97, 0.95, 0.88, 0.94), 2.0, true)
		if is_cur:
			_chart_canvas.draw_arc(pos, 18.0, 0.0, TAU, 28, Color(0.56, 0.82, 1.0, 0.98), 2.4, true)
		if _has_secret_stash(sid):
			_chart_canvas.draw_arc(pos, 29.0, 0.0, TAU, 28, Color(1.0, 0.88, 0.40, 0.95), 2.0, true)

		_chart_canvas.draw_circle(pos, 9.5 if is_cur else 7.5, fill)
		if _barge_count(sid) > 0:
			_chart_canvas.draw_circle(pos + Vector2(12, -10), 4.0, Color(0.42, 0.96, 0.72, 0.98))

		_chart_canvas.draw_string(_font_sub, pos + Vector2(-70, 32), str(sec["name"]), HORIZONTAL_ALIGNMENT_CENTER, 140, 11, Color(0.95, 0.94, 0.90, 0.94))


func _style_btn(btn: Button, primary: bool) -> void:
	var bg := Color(0.12, 0.19, 0.36, 0.94) if primary else Color(0.06, 0.09, 0.18, 0.90)
	var border := Color(0.56, 0.78, 1.0, 0.88) if primary else Color(0.56, 0.64, 0.82, 0.42)
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", s)
	var h := s.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.18, 0.27, 0.48, 0.98)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_stylebox_override("focus", s)
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.60, 0.72, 0.55))
