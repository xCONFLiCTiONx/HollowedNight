class_name StationModal
extends Control

## Gothic Citadel / Keepstar Hub Modal:
## 1. ROLEPLAY (NPC Conversations, Fallout 4 Speech Checks, Haggle & Secret Stash Rumors)
## 2. MARKET & REFINE (Ore Reprocessing into Minerals, Sell Ores/Minerals/Relics)
## 3. BARGES & MOONS (Manage Offline Mining Barges & Passive Moon Extractors)
## 4. CHARACTER (Fallout-Style S.P.E.C.I.A.L. Attributes + Offline Skill Training Queue)
## 5. SHIPYARD (Buy Mining Vessels with Lumens OR Manufacture with Minerals)
## 6. REFIT (Upgrade 5 Mining/Orbit/Cargo/Scanner/Barge Systems)
## 7. CONTRACTS (Pure Mining, Refining, Barge & Exploration Contracts)

signal closed
signal open_map_requested

var _station_title := "SANCTUARY KEEPSTAR IX"
var _active_tab := "roleplay"
var _dialogue_reply := ""
var _dialogue_reply_col := Color(0.94, 0.93, 0.88, 0.95)

var _font_title: Font
var _font_sub: Font

var _title_lbl: Label
var _lumens_lbl: Label
var _rank_lbl: Label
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
	dim.color = Color(0.016, 0.024, 0.055, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1140, 640)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.031, 0.047, 0.098, 0.97)
	sb.border_color = Color(0.61, 0.69, 0.83, 0.54)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 16.0
	sb.content_margin_bottom = 16.0
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 9)
	card.add_child(root_vb)

	# Header
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 14)
	root_vb.add_child(top_hb)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_override("font", _font_title)
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	top_hb.add_child(_title_lbl)

	_rank_lbl = Label.new()
	_rank_lbl.add_theme_font_override("font", _font_sub)
	_rank_lbl.add_theme_font_size_override("font_size", 14)
	_rank_lbl.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0, 0.96))
	top_hb.add_child(_rank_lbl)

	_lumens_lbl = Label.new()
	_lumens_lbl.add_theme_font_override("font", _font_sub)
	_lumens_lbl.add_theme_font_size_override("font_size", 15)
	_lumens_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62, 0.98))
	top_hb.add_child(_lumens_lbl)

	# Navigation Tabs
	var nav_hb := HBoxContainer.new()
	nav_hb.add_theme_constant_override("separation", 6)
	root_vb.add_child(nav_hb)

	for tab in [
		["roleplay", "ROLEPLAY"],
		["market", "MARKET / REFINE"],
		["barges", "BARGES & MOONS"],
		["character", "CHARACTER"],
		["shipyard", "SHIPYARD"],
		["refit", "REFIT"],
		["contracts", "CONTRACTS"],
	]:
		var tbtn := Button.new()
		tbtn.text = tab[1]
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 36)
		tbtn.focus_mode = Control.FOCUS_NONE
		tbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tbtn.add_theme_font_override("font", _font_sub)
		tbtn.add_theme_font_size_override("font_size", 12)
		var id_cap: String = tab[0]
		tbtn.pressed.connect(func():
			_active_tab = id_cap
			_rebuild_body()
		)
		nav_hb.add_child(tbtn)
		_tab_btns[id_cap] = tbtn

	# Scroll Body
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(scroll)

	_body_container = VBoxContainer.new()
	_body_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_container.add_theme_constant_override("separation", 8)
	scroll.add_child(_body_container)

	# Footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_vb.add_child(footer)

	var map_btn := Button.new()
	map_btn.text = "OPEN STAR CHART"
	map_btn.custom_minimum_size = Vector2(200, 40)
	map_btn.focus_mode = Control.FOCUS_NONE
	map_btn.add_theme_font_override("font", _font_sub)
	map_btn.add_theme_font_size_override("font_size", 13)
	_style_btn(map_btn, false)
	map_btn.pressed.connect(func(): open_map_requested.emit())
	footer.add_child(map_btn)

	var f_spacer := Control.new()
	f_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(f_spacer)

	var undock_btn := Button.new()
	undock_btn.text = "UNDOCK"
	undock_btn.custom_minimum_size = Vector2(170, 40)
	undock_btn.focus_mode = Control.FOCUS_NONE
	undock_btn.add_theme_font_override("font", _font_sub)
	undock_btn.add_theme_font_size_override("font_size", 14)
	_style_btn(undock_btn, true)
	undock_btn.pressed.connect(hide_modal)
	footer.add_child(undock_btn)


func open_modal(station_name: String) -> void:
	_station_title = station_name
	_dialogue_reply = ""
	GameState.process_offline_progress(false)
	visible = true
	_rebuild_body()


func hide_modal() -> void:
	visible = false
	closed.emit()


func _refresh_if_visible() -> void:
	if visible:
		_rebuild_body()


func _rebuild_body() -> void:
	_title_lbl.text = "%s  ·  CITADEL DOCK" % _station_title
	var pts := (" (+%d PTS!)" % GameState.attribute_points) if GameState.attribute_points > 0 else ""
	_rank_lbl.text = "LV %d%s  ·  %s" % [GameState.pilot_rank, pts, str(GameState.get_active_ship()["name"])]
	_lumens_lbl.text = "%d LM" % GameState.lumens

	for tid in _tab_btns.keys():
		_style_btn(_tab_btns[tid], tid == _active_tab)

	for ch in _body_container.get_children():
		ch.queue_free()

	match _active_tab:
		"roleplay":
			_build_roleplay_tab()
		"market":
			_build_market_tab()
		"barges":
			_build_barges_tab()
		"character":
			_build_character_tab()
		"shipyard":
			_build_shipyard_tab()
		"refit":
			_build_refit_tab()
		"contracts":
			_build_contracts_tab()


# --- 1. RPG ROLEPLAY & FALLOUT-STYLE SPEECH CHECKS ---

func _build_roleplay_tab() -> void:
	var sec: Dictionary = GameData.SECTORS[GameState.current_sector_id]
	var npc_id := str(sec.get("npc_id", "archivist_vaelen"))
	var npc: Dictionary = GameData.NPCS.get(npc_id, GameData.NPCS["archivist_vaelen"])

	var header_panel := _make_row_panel()
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 6)
	header_panel.add_child(hvb)

	var npc_name := _lbl(str(npc["name"]) + "   ·   " + str(npc["role"]), 16, npc["accent"], true)
	hvb.add_child(npc_name)

	var quote := _lbl("\"%s\"" % (_dialogue_reply if not _dialogue_reply.is_empty() else str(npc["greeting"])), 14, _dialogue_reply_col if not _dialogue_reply.is_empty() else Color(0.92, 0.92, 0.96, 0.95))
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(quote)
	_body_container.add_child(header_panel)

	# Dialogue Options (Speech Checks)
	var haggle_done := float(GameState.npc_haggle_bonus.get(GameState.current_sector_id, 0.0)) > 0.001
	var h_chance := GameState.get_speech_chance(str(npc["haggle_stat"]), int(npc["haggle_dc"]))
	var h_txt := str(npc["haggle_prompt"]) + ("  [ACTIVE]" if haggle_done else "  (%d%% CHANCE)" % h_chance)
	_add_dialogue_option(h_txt, not haggle_done, _chance_col(h_chance), func():
		var res := GameState.attempt_npc_haggle(npc_id, GameState.current_sector_id)
		_dialogue_reply = str(res["text"])
		_dialogue_reply_col = Color(0.56, 0.94, 0.72, 1.0) if bool(res["ok"]) else Color(1.0, 0.68, 0.62, 1.0)
		_rebuild_body()
	)

	var r_chance := GameState.get_speech_chance(str(npc["rumor_stat"]), int(npc["rumor_dc"]))
	var r_txt := str(npc["rumor_prompt"]) + ("  (%d%% CHANCE)" % r_chance)
	_add_dialogue_option(r_txt, true, _chance_col(r_chance), func():
		var res := GameState.attempt_npc_rumor(npc_id)
		_dialogue_reply = str(res["text"])
		_dialogue_reply_col = Color(1.0, 0.90, 0.56, 1.0) if bool(res["ok"]) else Color(1.0, 0.68, 0.62, 1.0)
		_rebuild_body()
	)

	var i_done := GameState.npc_insight_claimed.has(npc_id)
	var i_chance := GameState.get_speech_chance(str(npc["insight_stat"]), int(npc["insight_dc"]))
	var i_txt := str(npc["insight_prompt"]) + ("  [CLAIMED]" if i_done else "  (%d%% CHANCE)" % i_chance)
	_add_dialogue_option(i_txt, not i_done, _chance_col(i_chance), func():
		var res := GameState.attempt_npc_insight(npc_id)
		_dialogue_reply = str(res["text"])
		_dialogue_reply_col = Color(0.56, 0.86, 1.0, 1.0) if bool(res["ok"]) else Color(1.0, 0.68, 0.62, 1.0)
		_rebuild_body()
	)

	# Charted Secret Stashes List
	var active_stashes: Array = []
	for rs in GameState.rumor_stashes:
		if not bool(rs.get("claimed", false)):
			active_stashes.append(rs)

	var st_hdr := _lbl("CHARTED SECRET STASHES (%d ACTIVE) — FLY TO SECTOR & PRESS SCAN" % active_stashes.size(), 13, Color(1.0, 0.90, 0.60, 0.96))
	_body_container.add_child(st_hdr)

	if active_stashes.is_empty():
		_body_container.add_child(_lbl("Persuade NPCs at Citadels & Keepstars to uncover secret Moon & Keepstar stashes.", 12, Color(0.75, 0.80, 0.90, 0.82)))
	else:
		for rs in active_stashes:
			var tsec := str(GameData.SECTORS[str(rs["sector_id"])]["name"])
			var row := _make_row_panel()
			var txt := "SECRET STASH  ·  %s  (%s) — Open Star Chart to Warp & SCAN!" % [tsec, str(rs["landmark"])]
			row.add_child(_lbl(txt, 13, Color(1.0, 0.90, 0.62, 0.98)))
			_body_container.add_child(row)


func _add_dialogue_option(text: String, enabled: bool, col: Color, cb: Callable) -> void:
	var b := Button.new()
	b.text = "▸  " + text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 42)
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _font_sub)
	b.add_theme_font_size_override("font_size", 13)
	_style_btn(b, enabled)
	b.add_theme_color_override("font_color", col)
	b.pressed.connect(cb)
	_body_container.add_child(b)


func _chance_col(chance: int) -> Color:
	if chance >= 90:
		return Color(0.56, 0.94, 0.72, 0.98)
	if chance >= 55:
		return Color(1.0, 0.88, 0.52, 0.98)
	return Color(1.0, 0.60, 0.56, 0.98)


# --- 2. MARKET & ORE REFINERY ---

func _build_market_tab() -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var mult_pct := int(round(GameState.get_sell_multiplier() * 100.0))
	var eff_pct := int(round(GameState.get_refine_efficiency() * 100.0))
	var note := _lbl("CITADEL EXCHANGE (%d%% RATE)  ·  REFINERY EFFICIENCY: %d%%" % [mult_pct, eff_pct], 13, Color(0.74, 0.86, 0.98, 0.94))
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(note)

	var ref_all := _make_action_btn("REFINE ALL ORE", true, func():
		GameState.refine_all_ores()
		_rebuild_body()
	)
	ref_all.custom_minimum_size = Vector2(155, 36)
	top.add_child(ref_all)

	var sell_all := _make_action_btn("SELL ALL HANGAR", true, func():
		GameState.sell_all_hangar()
		_rebuild_body()
	)
	sell_all.custom_minimum_size = Vector2(155, 36)
	top.add_child(sell_all)
	_body_container.add_child(top)

	# Raw Ores
	_body_container.add_child(_lbl("RAW ORES IN HANGAR (REFINE INTO MINERALS TO BUILD SHIPS OR SELL)", 12, Color(0.56, 0.82, 1.0, 0.92)))
	var any_ore := false
	for oid in GameData.ORE_ORDER:
		var qty := int(GameState.hangar_ores.get(oid, 0))
		if qty <= 0:
			continue
		any_ore = true
		var odef: Dictionary = GameData.ORES[oid]
		var price := GameState.get_item_sell_price(oid)
		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var nl := _lbl("%s  x%d  (%d LM ea)" % [str(odef["name"]).to_upper(), qty, price], 14, odef["color"])
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nl)
		var cap_oid: String = oid
		var rb := _make_action_btn("REFINE", true, func():
			GameState.refine_ore_in_hangar(cap_oid)
			_rebuild_body()
		)
		rb.custom_minimum_size = Vector2(110, 34)
		hb.add_child(rb)
		var sb := _make_action_btn("SELL (%d LM)" % (qty * price), false, func():
			GameState.sell_hangar_item("ore", cap_oid)
			_rebuild_body()
		)
		sb.custom_minimum_size = Vector2(145, 34)
		hb.add_child(sb)
		_body_container.add_child(row)
	if not any_ore:
		_body_container.add_child(_lbl("No raw ores in hangar. Mine asteroids or collect from your offline Barges.", 12, Color(0.68, 0.74, 0.84, 0.78)))

	# Refined Minerals
	_body_container.add_child(_lbl("REFINED MINERALS (USED IN SHIPYARD MANUFACTURING)", 12, Color(1.0, 0.86, 0.56, 0.92)))
	var any_min := false
	for mid in GameData.MINERAL_ORDER:
		var qty := int(GameState.hangar_minerals.get(mid, 0))
		if qty <= 0:
			continue
		any_min = true
		var mdef: Dictionary = GameData.MINERALS[mid]
		var price := GameState.get_item_sell_price(mid)
		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var nl := _lbl("%s  x%d  (%d LM ea)" % [str(mdef["name"]).to_upper(), qty, price], 14, mdef["color"])
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nl)
		var cap_mid: String = mid
		var sb := _make_action_btn("SELL (%d LM)" % (qty * price), false, func():
			GameState.sell_hangar_item("mineral", cap_mid)
			_rebuild_body()
		)
		sb.custom_minimum_size = Vector2(145, 34)
		hb.add_child(sb)
		_body_container.add_child(row)
	if not any_min:
		_body_container.add_child(_lbl("No refined minerals yet. Refine ore above to manufacture ships!", 12, Color(0.68, 0.74, 0.84, 0.78)))

	# Scanned Relics
	var any_rel := false
	for rid in GameData.RELIC_ORDER:
		var qty := int(GameState.hangar_relics.get(rid, 0))
		if qty <= 0:
			continue
		if not any_rel:
			_body_container.add_child(_lbl("RECOVERED RELICS & SECRET STASH TREASURES", 12, Color(0.86, 0.76, 1.0, 0.94)))
			any_rel = true
		var rdef: Dictionary = GameData.RELICS[rid]
		var price := GameState.get_item_sell_price(rid)
		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var nl := _lbl("%s  x%d  (%d LM ea)" % [str(rdef["name"]).to_upper(), qty, price], 14, rdef["color"])
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nl)
		var cap_rid: String = rid
		var sb := _make_action_btn("SELL (%d LM)" % (qty * price), true, func():
			GameState.sell_hangar_item("relic", cap_rid)
			_rebuild_body()
		)
		sb.custom_minimum_size = Vector2(145, 34)
		hb.add_child(sb)
		_body_container.add_child(row)


# --- 3. OFFLINE MINING BARGES & PASSIVE MOONS ---

func _build_barges_tab() -> void:
	GameState.process_offline_progress(false)
	_body_container.add_child(_lbl("AUTONOMOUS OFFLINE MINING BARGES (%d / %d DEPLOYED) — MINES IN REAL TIME WHILE CLOSED" % [GameState.deployed_barges.size(), GameState.get_max_barges()], 13, Color(1.0, 0.88, 0.56, 0.96)))

	if GameState.deployed_barges.is_empty():
		_body_container.add_child(_lbl("No Mining Barges deployed yet. Undock, lock an asteroid vein, and tap BARGE (450 LM) to anchor one!", 12, Color(0.76, 0.82, 0.92, 0.85)))
	else:
		for b in GameState.deployed_barges:
			var bid := str(b["id"])
			var sid := str(b["sector_id"])
			var oid := str(b["ore_id"])
			var tier := int(b["tier"])
			var stored := int(floor(float(b.get("stored_units", 0.0))))
			var max_cap := int(b.get("max_storage", 120))
			var rate_hr := float(GameData.BARGE_TIERS[clampi(tier - 1, 0, 3)]["units_per_hour"]) * GameState.get_barge_yield_mult()
			var row := _make_row_panel()
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			row.add_child(hb)
			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(info)
			info.add_child(_lbl("TIER %d BARGE  ·  %s  (%s)" % [tier, str(GameData.ORES[oid]["name"]).to_upper(), str(GameData.SECTORS[sid]["name"])], 14, GameData.ORES[oid]["color"]))
			info.add_child(_lbl("Hopper: %d / %d units  ·  Rate: %.1f units/hr (realistic offline extraction)" % [stored, max_cap, rate_hr], 12, Color(0.78, 0.84, 0.94, 0.90)))

			var cb := _make_action_btn("COLLECT (%d)" % stored, stored > 0, func():
				GameState.collect_barge_ore(bid, true)
				_rebuild_body()
			)
			cb.disabled = stored <= 0
			cb.custom_minimum_size = Vector2(125, 36)
			hb.add_child(cb)

			if tier < GameData.BARGE_TIERS.size():
				var ucost := int(GameData.BARGE_TIERS[tier]["cost"])
				var ub := _make_action_btn("UPG (%d LM)" % ucost, GameState.lumens >= ucost, func():
					GameState.upgrade_mining_barge(bid)
					_rebuild_body()
				)
				ub.disabled = GameState.lumens < ucost
				ub.custom_minimum_size = Vector2(125, 36)
				hb.add_child(ub)

			var rb := _make_action_btn("RECALL", false, func():
				GameState.recall_barge(bid)
				_rebuild_body()
			)
			rb.custom_minimum_size = Vector2(85, 36)
			hb.add_child(rb)
			_body_container.add_child(row)

	# Sector Moons
	_body_container.add_child(_lbl("SECTOR MOONS & PASSIVE EXTRACTORS (%d / %d ACTIVE)" % [GameState.moon_extractors.size(), GameState.get_max_moon_extractors()], 13, Color(0.56, 0.84, 1.0, 0.96)))
	var sec: Dictionary = GameData.SECTORS[GameState.current_sector_id]
	for m in sec.get("moons", []):
		var mid := str(m["id"])
		var surveyed := GameState.scanned_moons.has(mid)
		var existing_ex: Dictionary = {}
		for ex in GameState.moon_extractors:
			if str(ex["moon_id"]) == mid:
				existing_ex = ex
				break
		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		if not surveyed:
			info.add_child(_lbl("%s  ·  UNSURVEYED MOON" % str(m["name"]).to_upper(), 14, Color(0.75, 0.80, 0.90, 0.82)))
			info.add_child(_lbl("Undock and trigger SCAN in this sector to survey mineral composition.", 12, Color(0.62, 0.72, 0.86, 0.78)))
		else:
			var odef: Dictionary = GameData.ORES[str(m["ore_id"])]
			info.add_child(_lbl("%s  ·  %s (%.0f%% RICHNESS)" % [str(m["name"]).to_upper(), str(odef["name"]).to_upper(), float(m["richness"]) * 100.0], 14, odef["color"]))
			if not existing_ex.is_empty():
				var lvl := maxi(1, int(existing_ex["level"]))
				var st := int(floor(float(existing_ex.get("stored_units", 0.0))))
				var moon_sk := 1.0 + float(GameState.get_skill("moon_harvesting") - 1) * 0.15
				var rate_hr := 22.0 * float(lvl) * float(existing_ex.get("richness", 1.0)) * moon_sk
				info.add_child(_lbl("Extractor Lv %d  ·  Stored: %d / %d units  ·  Rate: %.1f/hr (mines offline)" % [lvl, st, int(existing_ex["max_storage"]), rate_hr], 12, Color(0.78, 0.86, 0.96, 0.92)))
				var col_b := _make_action_btn("COLLECT (%d)" % st, st > 0, func():
					GameState.collect_moon_extractor(mid)
					_rebuild_body()
				)
				col_b.disabled = st <= 0
				col_b.custom_minimum_size = Vector2(130, 36)
				hb.add_child(col_b)
				if lvl < 4:
					var ucost := 1200 * (lvl + 1)
					var upg_b := _make_action_btn("UPG (%d LM)" % ucost, GameState.lumens >= ucost, func():
						GameState.upgrade_moon_extractor(mid)
						_rebuild_body()
					)
					upg_b.disabled = GameState.lumens < ucost
					upg_b.custom_minimum_size = Vector2(130, 36)
					hb.add_child(upg_b)
			else:
				info.add_child(_lbl("Surveyed and ready for a passive Moon Extractor (1200 LM).", 12, Color(0.72, 0.82, 0.94, 0.88)))
				var cap_m: Dictionary = m
				var dep_b := _make_action_btn("DEPLOY (1200 LM)", GameState.lumens >= 1200, func():
					GameState.deploy_moon_extractor(GameState.current_sector_id, cap_m)
					_rebuild_body()
				)
				dep_b.disabled = GameState.lumens < 1200
				dep_b.custom_minimum_size = Vector2(160, 36)
				hb.add_child(dep_b)
		_body_container.add_child(row)


# --- 4. FALLOUT 4-STYLE CHARACTER TRAINING & OFFLINE SKILLS ---

func _build_character_tab() -> void:
	_body_container.add_child(_lbl("CHARACTER ATTRIBUTES (FALLOUT STYLE)  ·  AVAILABLE POINTS: %d   (LEVEL %d · XP %d/%d)" % [GameState.attribute_points, GameState.pilot_rank, GameState.xp, GameState.pilot_rank * 180], 13, Color(1.0, 0.88, 0.56, 0.98)))

	for aid in GameData.ATTRIBUTE_ORDER:
		var adef: Dictionary = GameData.ATTRIBUTES[aid]
		var val := GameState.get_attr(aid)
		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		info.add_child(_lbl("%s  [%d / 10]  ·  %s" % [str(adef["name"]), val, str(adef["subtitle"])], 14, adef["color"]))
		info.add_child(_lbl(str(adef["desc"]), 12, Color(0.80, 0.85, 0.94, 0.88)))
		var cap_aid: String = aid
		var btn := _make_action_btn("+1 TRAIN" if val < 10 else "MAXED", GameState.attribute_points > 0 and val < 10, func():
			GameState.spend_attribute_point(cap_aid)
			_rebuild_body()
		)
		btn.disabled = GameState.attribute_points <= 0 or val >= 10
		btn.custom_minimum_size = Vector2(120, 36)
		hb.add_child(btn)
		_body_container.add_child(row)

	# Time-Based Offline Skills (xConflict style)
	_body_container.add_child(_lbl("OFFLINE SKILL TRAINING QUEUE (TRAINS IN REAL TIME EVEN WHILE CLOSED)", 13, Color(0.56, 0.84, 1.0, 0.96)))
	for skid in GameData.SKILL_ORDER:
		var sdef: Dictionary = GameData.SKILLS[skid]
		var lvl := GameState.get_skill(skid)
		var is_training: bool = str(GameState.active_training.get("skill", "")) == str(skid)
		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		info.add_child(_lbl("%s  ·  LV %d / 5" % [str(sdef["name"]).to_upper(), lvl], 14, Color(0.96, 0.95, 0.90, 0.97)))
		info.add_child(_lbl(str(sdef["desc"]), 12, Color(0.72, 0.82, 0.95, 0.88)))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(165, 36)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", _font_sub)
		btn.add_theme_font_size_override("font_size", 12)
		if is_training:
			var rem_s := maxi(0, int((int(GameState.active_training.get("ends_at_ms", 0)) - int(Time.get_unix_time_from_system() * 1000.0)) / 1000))
			btn.text = "TRAINING (%dm %02ds)" % [rem_s / 60, rem_s % 60]
			btn.disabled = true
			_style_btn(btn, true)
		elif lvl >= 5:
			btn.text = "MASTERED"
			btn.disabled = true
			_style_btn(btn, false)
		else:
			var dur := GameState.get_skill_train_seconds(skid)
			btn.text = "TRAIN (%dm %02ds)" % [dur / 60, dur % 60]
			_style_btn(btn, true)
			var cap_sk: String = skid
			btn.pressed.connect(func():
				GameState.start_skill_training(cap_sk)
				_rebuild_body()
			)
		hb.add_child(btn)
		_body_container.add_child(row)


# --- 5. SHIPYARD (BUY OR MINERAL-MANUFACTURE) ---

func _build_shipyard_tab() -> void:
	for shid in GameData.SHIP_ORDER:
		var sh: Dictionary = GameData.SHIPS[shid]
		var owned := GameState.owned_ships.has(shid)
		var equipped: bool = GameState.active_ship_id == str(shid)
		var row := _make_row_panel()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)

		# Ship hull preview thumbnail so players immediately see each vessel's unique silhouette
		var preview_frame := PanelContainer.new()
		preview_frame.custom_minimum_size = Vector2(114, 68)
		var pstyle := StyleBoxFlat.new()
		pstyle.bg_color = Color(0.05, 0.07, 0.14, 0.94)
		pstyle.border_color = Color(1.0, 0.86, 0.50, 0.85) if equipped else (Color(0.56, 0.82, 1.0, 0.65) if owned else Color(0.32, 0.38, 0.56, 0.55))
		pstyle.set_border_width_all(1)
		pstyle.set_corner_radius_all(8)
		pstyle.content_margin_left = 6
		pstyle.content_margin_right = 6
		pstyle.content_margin_top = 4
		pstyle.content_margin_bottom = 4
		preview_frame.add_theme_stylebox_override("panel", pstyle)
		var tex_rect := TextureRect.new()
		tex_rect.texture = load(str(sh.get("sprite", "res://assets/sprites/ships/ship_nocturne_hero.png"))) as Texture2D
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.custom_minimum_size = Vector2(100, 58)
		preview_frame.add_child(tex_rect)
		hb.add_child(preview_frame)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		info.add_child(_lbl("%s  ·  %s  (%d BEAMS · %.0f m³ HOLD · %d BARGES)" % [str(sh["name"]), str(sh["class"]), int(sh["beams"]), float(sh["ore_hold_m3"]), int(sh["barge_slots"])], 14, Color(1.0, 0.90, 0.62, 0.98) if equipped else Color(0.96, 0.95, 0.92, 0.96)))
		var recipe_parts: Array[String] = []
		var req := GameState.get_ship_mineral_cost(shid)
		for mid in req.keys():
			recipe_parts.append("%s %d" % [GameData.MINERALS[mid]["name"], int(req[mid])])
		var build_str := ("  ·  Build: " + ", ".join(recipe_parts)) if not recipe_parts.is_empty() else ""
		info.add_child(_lbl(str(sh["desc"]) + build_str, 12, Color(0.72, 0.82, 0.95, 0.88)))

		var cap_id: String = shid
		if equipped:
			var eb := _make_action_btn("ACTIVE SHIP", false, func(): pass)
			eb.disabled = true
			eb.custom_minimum_size = Vector2(145, 36)
			hb.add_child(eb)
		elif owned:
			var eb := _make_action_btn("BOARD SHIP", true, func():
				GameState.buy_or_equip_ship(cap_id, false)
				_rebuild_body()
			)
			eb.custom_minimum_size = Vector2(145, 36)
			hb.add_child(eb)
		else:
			var can_min := GameState.can_build_ship_minerals(shid)
			if not req.is_empty():
				var mb := _make_action_btn("BUILD (MIN)", can_min, func():
					GameState.buy_or_equip_ship(cap_id, true)
					_rebuild_body()
				)
				mb.disabled = not can_min
				mb.custom_minimum_size = Vector2(120, 36)
				hb.add_child(mb)
			var price := int(sh["price"])
			var bb := _make_action_btn("BUY (%d LM)" % price, GameState.lumens >= price, func():
				GameState.buy_or_equip_ship(cap_id, false)
				_rebuild_body()
			)
			bb.disabled = GameState.lumens < price
			bb.custom_minimum_size = Vector2(135, 36)
			hb.add_child(bb)
		_body_container.add_child(row)


# --- 6. SYSTEM REFITS ---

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
		info.add_child(_lbl("%s  ·  TIER %d / 4  (%s)" % [sys["name"], tier, labels[tier - 1]], 14, Color(0.96, 0.95, 0.91, 0.97)))
		var next_txt := ("  →  NEXT: %s" % labels[tier]) if tier < 4 else "  ·  MASTERED"
		info.add_child(_lbl(str(sys["desc"]) + next_txt, 12, Color(0.68, 0.80, 0.96, 0.88)))
		var cap_id: String = sys_id
		var upg_btn := _make_action_btn("MAX TIER" if cost < 0 else "UPGRADE (%d LM)" % cost, cost >= 0 and GameState.lumens >= cost, func():
			GameState.buy_upgrade(cap_id)
			_rebuild_body()
		)
		upg_btn.disabled = cost < 0 or GameState.lumens < cost
		upg_btn.custom_minimum_size = Vector2(170, 38)
		hb.add_child(upg_btn)
		_body_container.add_child(row)


# --- 7. CONTRACTS ---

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
		info.add_child(_lbl("%s   (+%d LM · +%d XP)" % [str(def["title"]).to_upper(), int(def["reward_lumens"]), int(def["reward_xp"])], 14, Color(0.97, 0.95, 0.90, 0.97)))

		var active_entry: Dictionary = {}
		for ac in GameState.active_contracts:
			if ac["id"] == cid:
				active_entry = ac
				break
		var desc_txt := ("%s  ·  PROGRESS %d / %d" % [str(def["desc"]), int(active_entry["progress"]), int(def["target"])]) if not active_entry.is_empty() else str(def["desc"])
		info.add_child(_lbl(desc_txt, 12, Color(0.62, 0.82, 1.0, 0.90)))

		var cap_cid: String = cid
		var btn: Button
		if not active_entry.is_empty():
			if bool(active_entry["completed"]):
				btn = _make_action_btn("CLAIM REWARD", true, func():
					GameState.claim_contract(cap_cid)
					_rebuild_body()
				)
			else:
				btn = _make_action_btn("ACTIVE", false, func(): pass)
				btn.disabled = true
		else:
			btn = _make_action_btn("ACCEPT", true, func():
				GameState.accept_contract(cap_cid)
				_rebuild_body()
			)
		btn.custom_minimum_size = Vector2(155, 38)
		hb.add_child(btn)
		_body_container.add_child(row)


# --- Helpers ---

func _lbl(txt: String, fsize: int, col: Color, use_title: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", _font_title if use_title else _font_sub)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	return l


func _make_action_btn(txt: String, primary: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _font_sub)
	b.add_theme_font_size_override("font_size", 12)
	_style_btn(b, primary)
	b.pressed.connect(cb)
	return b


func _make_row_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.045, 0.068, 0.135, 0.88)
	s.border_color = Color(0.56, 0.64, 0.82, 0.28)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 9.0
	s.content_margin_bottom = 9.0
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
