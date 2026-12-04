class_name StationModal
extends Control

## Sanctuary Dock Modal: Ship Repair, 5x4 System Refits, Commodity Market,
## and Sector Contracts — sized cleanly for 832x384 through 2340x1080.

signal closed
signal open_map_requested

var _station_title := "SANCTUARY SPIRE IX"
var _active_tab := "refit" # "refit", "market", "contracts"

var _font_title: Font
var _font_sub: Font

var _title_lbl: Label
var _lumens_lbl: Label
var _cargo_lbl: Label
var _hull_lbl: Label
var _repair_btn: Button
var _tab_btns: Dictionary = {}
var _body_container: VBoxContainer


func _ready() -> void:
	_font_title = load("res://assets/fonts/Cinzel-Variable.ttf") as Font
	_font_sub = load("res://assets/fonts/Exo2-Variable.ttf") as Font
	_build_ui()
	GameState.state_changed.connect(_refresh_if_visible)
	GameState.contract_updated.connect(_refresh_if_visible)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.016, 0.024, 0.055, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1060, 620)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.031, 0.047, 0.098, 0.96)
	sb.border_color = Color(0.61, 0.69, 0.83, 0.52)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 26.0
	sb.content_margin_right = 26.0
	sb.content_margin_top = 18.0
	sb.content_margin_bottom = 18.0
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	card.add_child(root_vb)

	# Header Bar
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 16)
	root_vb.add_child(top_hb)

	_title_lbl = Label.new()
	_title_lbl.text = "SANCTUARY SPIRE IX  ·  DOCK"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_override("font", _font_title)
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	top_hb.add_child(_title_lbl)

	_lumens_lbl = Label.new()
	_lumens_lbl.add_theme_font_override("font", _font_sub)
	_lumens_lbl.add_theme_font_size_override("font_size", 16)
	_lumens_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62, 0.98))
	top_hb.add_child(_lumens_lbl)

	_cargo_lbl = Label.new()
	_cargo_lbl.add_theme_font_override("font", _font_sub)
	_cargo_lbl.add_theme_font_size_override("font_size", 15)
	_cargo_lbl.add_theme_color_override("font_color", Color(0.62, 0.82, 1.0, 0.94))
	top_hb.add_child(_cargo_lbl)

	# Tabs + Repair Row
	var nav_hb := HBoxContainer.new()
	nav_hb.add_theme_constant_override("separation", 8)
	root_vb.add_child(nav_hb)

	for tab_id in [["refit", "REFIT"], ["market", "MARKET"], ["contracts", "CONTRACTS"]]:
		var tbtn := Button.new()
		tbtn.text = tab_id[1]
		tbtn.custom_minimum_size = Vector2(148, 38)
		tbtn.focus_mode = Control.FOCUS_NONE
		tbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tbtn.add_theme_font_override("font", _font_sub)
		tbtn.add_theme_font_size_override("font_size", 14)
		var id_cap: String = tab_id[0]
		tbtn.pressed.connect(func():
			_active_tab = id_cap
			_rebuild_body()
		)
		nav_hb.add_child(tbtn)
		_tab_btns[id_cap] = tbtn

	var nav_spacer := Control.new()
	nav_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_hb.add_child(nav_spacer)

	_hull_lbl = Label.new()
	_hull_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hull_lbl.add_theme_font_override("font", _font_sub)
	_hull_lbl.add_theme_font_size_override("font_size", 14)
	_hull_lbl.add_theme_color_override("font_color", Color(0.88, 0.90, 0.95, 0.92))
	nav_hb.add_child(_hull_lbl)

	_repair_btn = Button.new()
	_repair_btn.custom_minimum_size = Vector2(180, 38)
	_repair_btn.focus_mode = Control.FOCUS_NONE
	_repair_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_repair_btn.add_theme_font_override("font", _font_sub)
	_repair_btn.add_theme_font_size_override("font_size", 13)
	_repair_btn.pressed.connect(func():
		GameState.repair_ship()
		_rebuild_body()
	)
	nav_hb.add_child(_repair_btn)

	# Scrollable / Clean Body
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(scroll)

	_body_container = VBoxContainer.new()
	_body_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_container.add_theme_constant_override("separation", 8)
	scroll.add_child(_body_container)

	# Footer Actions
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_vb.add_child(footer)

	var map_btn := Button.new()
	map_btn.text = "OPEN STAR CHART"
	map_btn.custom_minimum_size = Vector2(210, 42)
	map_btn.focus_mode = Control.FOCUS_NONE
	map_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	map_btn.add_theme_font_override("font", _font_sub)
	map_btn.add_theme_font_size_override("font_size", 14)
	_style_btn(map_btn, false)
	map_btn.pressed.connect(func(): open_map_requested.emit())
	footer.add_child(map_btn)

	var f_spacer := Control.new()
	f_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(f_spacer)

	var undock_btn := Button.new()
	undock_btn.text = "UNDOCK"
	undock_btn.custom_minimum_size = Vector2(180, 42)
	undock_btn.focus_mode = Control.FOCUS_NONE
	undock_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	undock_btn.add_theme_font_override("font", _font_sub)
	undock_btn.add_theme_font_size_override("font_size", 15)
	_style_btn(undock_btn, true)
	undock_btn.pressed.connect(hide_modal)
	footer.add_child(undock_btn)


func open_modal(station_name: String) -> void:
	_station_title = station_name
	visible = true
	_rebuild_body()


func hide_modal() -> void:
	visible = false
	closed.emit()


func _refresh_if_visible() -> void:
	if visible:
		_rebuild_body()


func _rebuild_body() -> void:
	_title_lbl.text = "%s  ·  DOCK" % _station_title
	_lumens_lbl.text = "%d LM" % GameState.lumens
	_cargo_lbl.text = "CARGO %d/%d" % [GameState.get_cargo_used(), GameState.get_cargo_capacity()]
	_hull_lbl.text = "HULL %d/%d" % [int(round(GameState.hull)), int(round(GameState.get_max_hull()))]

	var rep_cost := GameState.get_repair_cost()
	if rep_cost <= 0:
		_repair_btn.text = "HULL INTACT"
		_repair_btn.disabled = true
	else:
		_repair_btn.text = "REPAIR (%d LM)" % rep_cost
		_repair_btn.disabled = GameState.lumens < rep_cost
	_style_btn(_repair_btn, rep_cost > 0 and GameState.lumens >= rep_cost)

	for tid in _tab_btns.keys():
		_style_btn(_tab_btns[tid], tid == _active_tab)

	for ch in _body_container.get_children():
		ch.queue_free()

	if _active_tab == "refit":
		_build_refit_tab()
	elif _active_tab == "market":
		_build_market_tab()
	else:
		_build_contracts_tab()


func _build_refit_tab() -> void:
	for sys_id in GameData.UPGRADE_ORDER:
		var sys: Dictionary = GameData.UPGRADE_SYSTEMS[sys_id]
		var tier := GameState.get_tier(sys_id)
		var cost := GameState.get_upgrade_cost(sys_id)
		var labels: Array = sys["stat_labels"]

		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "%s  ·  TIER %d / 4  (%s)" % [sys["name"], tier, labels[tier - 1]]
		name_lbl.add_theme_font_override("font", _font_sub)
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.95, 0.91, 0.97))
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		var next_txt := ("  →  NEXT: %s" % labels[tier]) if tier < 4 else "  ·  MASTERED"
		desc_lbl.text = str(sys["desc"]) + next_txt
		desc_lbl.add_theme_font_override("font", _font_sub)
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", Color(0.68, 0.80, 0.96, 0.88))
		info.add_child(desc_lbl)

		var upg_btn := Button.new()
		upg_btn.custom_minimum_size = Vector2(180, 42)
		upg_btn.focus_mode = Control.FOCUS_NONE
		upg_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		upg_btn.add_theme_font_override("font", _font_sub)
		upg_btn.add_theme_font_size_override("font_size", 13)
		if cost < 0:
			upg_btn.text = "MAX TIER"
			upg_btn.disabled = true
			_style_btn(upg_btn, false)
		else:
			upg_btn.text = "UPGRADE (%d LM)" % cost
			upg_btn.disabled = GameState.lumens < cost
			_style_btn(upg_btn, GameState.lumens >= cost)
			var cap_id: String = sys_id
			upg_btn.pressed.connect(func():
				GameState.buy_upgrade(cap_id)
				_rebuild_body()
			)
		hb.add_child(upg_btn)
		_body_container.add_child(row)


func _build_market_tab() -> void:
	var top_row := HBoxContainer.new()
	var market_note := Label.new()
	market_note.text = "Station Commodity Exchange — Prices reflect local sector demand."
	market_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	market_note.add_theme_font_override("font", _font_sub)
	market_note.add_theme_font_size_override("font_size", 13)
	market_note.add_theme_color_override("font_color", Color(0.80, 0.84, 0.92, 0.85))
	top_row.add_child(market_note)

	var sell_all_btn := Button.new()
	sell_all_btn.text = "SELL ALL CARGO"
	sell_all_btn.custom_minimum_size = Vector2(180, 38)
	sell_all_btn.focus_mode = Control.FOCUS_NONE
	sell_all_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sell_all_btn.disabled = GameState.get_cargo_used() <= 0
	sell_all_btn.add_theme_font_override("font", _font_sub)
	sell_all_btn.add_theme_font_size_override("font_size", 13)
	_style_btn(sell_all_btn, GameState.get_cargo_used() > 0)
	sell_all_btn.pressed.connect(func():
		GameState.sell_all_cargo()
		_rebuild_body()
	)
	top_row.add_child(sell_all_btn)
	_body_container.add_child(top_row)

	for cid in GameData.COMMODITY_ORDER:
		var item: Dictionary = GameData.COMMODITIES[cid]
		var owned := int(GameState.cargo.get(cid, 0))
		var price := GameState.get_sell_price(cid)

		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)

		var name_lbl := Label.new()
		name_lbl.text = "%s   (%d IN HOLD)" % [str(item["name"]).to_upper(), owned]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_override("font", _font_sub)
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", item["color"])
		hb.add_child(name_lbl)

		var price_lbl := Label.new()
		price_lbl.text = "%d LM / UNIT" % price
		price_lbl.custom_minimum_size = Vector2(140, 0)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price_lbl.add_theme_font_override("font", _font_sub)
		price_lbl.add_theme_font_size_override("font_size", 14)
		price_lbl.add_theme_color_override("font_color", Color(0.95, 0.94, 0.89, 0.92))
		hb.add_child(price_lbl)

		var sell_btn := Button.new()
		sell_btn.text = "SELL (%d LM)" % (owned * price) if owned > 0 else "EMPTY"
		sell_btn.custom_minimum_size = Vector2(170, 38)
		sell_btn.focus_mode = Control.FOCUS_NONE
		sell_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sell_btn.disabled = owned <= 0
		sell_btn.add_theme_font_override("font", _font_sub)
		sell_btn.add_theme_font_size_override("font_size", 13)
		_style_btn(sell_btn, owned > 0)
		var cap_cid: String = cid
		sell_btn.pressed.connect(func():
			GameState.sell_commodity(cap_cid, -1)
			_rebuild_body()
		)
		hb.add_child(sell_btn)
		_body_container.add_child(row)


func _build_contracts_tab() -> void:
	for cid in GameData.CONTRACT_ORDER:
		var def: Dictionary = GameData.CONTRACTS[cid]
		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		var t_lbl := Label.new()
		t_lbl.text = "%s   (+%d LM · +%d XP)" % [str(def["title"]).to_upper(), int(def["reward_lumens"]), int(def["reward_xp"])]
		t_lbl.add_theme_font_override("font", _font_sub)
		t_lbl.add_theme_font_size_override("font_size", 15)
		t_lbl.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.97))
		info.add_child(t_lbl)

		var active_entry: Dictionary = {}
		for ac in GameState.active_contracts:
			if ac["id"] == cid:
				active_entry = ac
				break

		var d_lbl := Label.new()
		if not active_entry.is_empty():
			d_lbl.text = "%s  ·  PROGRESS %d / %d" % [str(def["desc"]), int(active_entry["progress"]), int(def["target"])]
		else:
			d_lbl.text = str(def["desc"])
		d_lbl.add_theme_font_override("font", _font_sub)
		d_lbl.add_theme_font_size_override("font_size", 13)
		d_lbl.add_theme_color_override("font_color", Color(0.62, 0.82, 1.0, 0.90))
		info.add_child(d_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(170, 40)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_override("font", _font_sub)
		btn.add_theme_font_size_override("font_size", 13)
		var cap_cid: String = cid
		if not active_entry.is_empty():
			if bool(active_entry["completed"]):
				btn.text = "CLAIM REWARD"
				_style_btn(btn, true)
				btn.pressed.connect(func():
					GameState.claim_contract(cap_cid)
					_rebuild_body()
				)
			else:
				btn.text = "ACTIVE"
				btn.disabled = true
				_style_btn(btn, false)
		else:
			btn.text = "ACCEPT"
			_style_btn(btn, true)
			btn.pressed.connect(func():
				GameState.accept_contract(cap_cid)
				_rebuild_body()
			)
		hb.add_child(btn)
		_body_container.add_child(row)


func _make_row_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.045, 0.068, 0.135, 0.86)
	s.border_color = Color(0.56, 0.64, 0.82, 0.28)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 10.0
	s.content_margin_bottom = 10.0
	p.add_theme_stylebox_override("panel", s)
	return p


func _style_btn(btn: Button, active: bool) -> void:
	var bg := Color(0.12, 0.19, 0.36, 0.94) if active else Color(0.055, 0.082, 0.17, 0.88)
	var border := Color(0.56, 0.78, 1.0, 0.88) if active else Color(0.56, 0.64, 0.82, 0.38)
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	btn.add_theme_stylebox_override("normal", s)
	var h := s.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.18, 0.27, 0.48, 0.98)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_stylebox_override("focus", s)
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.60, 0.72, 0.55))
