extends Node

## Autoload singleton managing persistent campaign state for HollowedNight:
## Mining Ships, Ore/Mineral/Relic Holds & Hangars, Offline Time-Based Mining Barges,
## Offline Moon Extractors, Fallout-style Character Attributes & NPC Speech Checks,
## Rumor Stashes, Time-Based Skills, Contracts, and xServer Cross-Device Sync.

signal state_changed
signal notification_posted(text: String, color: Color)
signal contract_updated
signal barges_changed
signal rumor_stashes_changed

const SAVE_PATH := "user://savegame.json"

var lumens: int = 240
var xp: int = 0
var pilot_rank: int = 1
var attribute_points: int = 2
var lifetime_earned: int = 0
var total_ore_mined: int = 0
var total_relics_scanned: int = 0

var current_sector_id: String = "sanctuary_reach"
var discovered_sectors: Array[String] = ["sanctuary_reach", "ashen_belt", "shattered_viaduct"]

# Ships
var active_ship_id: String = "nocturne_skiff"
var owned_ships: Array[String] = ["nocturne_skiff"]

# 5 Mining/Exploration System Refits (Tier 1..4)
var upgrades := {
	"mining_laser": 1,
	"cargo_bay": 1,
	"orbit_drive": 1,
	"scanner": 1,
	"barge_rig": 1,
}

# Fallout 4-Style Character Attributes (Rank 1..10)
var attributes := {
	"charisma": 2,
	"perception": 2,
	"intelligence": 2,
	"endurance": 2,
	"luck": 2,
}

# Time-Based Offline Skills (Lv 1..5) + active training queue
var skills := {
	"mining": 1,
	"barge_ops": 1,
	"reprocessing": 1,
	"astrometrics": 1,
	"moon_harvesting": 1,
	"trade_craft": 1,
}
var active_training: Dictionary = {} # {"skill": String, "target_level": int, "ends_at_ms": int}

# Ship Cargo Hold (ore + relics) and Station Hangar (ores + refined minerals + relics)
var cargo: Dictionary = {}
var hangar_ores: Dictionary = {}
var hangar_minerals: Dictionary = {}
var hangar_relics: Dictionary = {}

# Offline Time-Based Deployed Mining Barges
# Array of {id, sector_id, ore_id, pos_x, pos_y, tier, stored_units (float), max_storage, last_tick_ms}
var deployed_barges: Array = []

# Offline Time-Based Moon Extractors & Surveyed Moons
var scanned_moons: Array[String] = []
# Array of {moon_id, sector_id, moon_name, ore_id, richness, level, stored_units (float), max_storage, last_tick_ms}
var moon_extractors: Array = []

# RPG Social State & Rumor Stashes
var npc_haggle_bonus: Dictionary = {} # sector_id -> float bonus (e.g. 0.16)
var npc_insight_claimed: Array[String] = [] # npc_ids where insight check succeeded
# Array of {id, sector_id, landmark, source_npc, pos_x, pos_y, claimed}
var rumor_stashes: Array = []

# Contracts
var active_contracts: Array = []
var completed_contracts: Array[String] = []

# Sync metadata
var save_updated_at_ms: int = 0
var sync_revision: int = 0
var last_offline_summary: String = ""
var _save_dirty: bool = false

const CloudSyncScript := preload("res://scripts/cloud_sync.gd")

var cloud_sync: Node = null


func _ready() -> void:
	cloud_sync = CloudSyncScript.new()
	cloud_sync.name = "CloudSync"
	add_child(cloud_sync)

	if has_save():
		load_game()
	else:
		reset_new_game(false)

	# Run initial offline progression catch-up on launch
	var gained := process_offline_progress(true)
	if not gained.is_empty():
		last_offline_summary = gained
		save_game(false)

	# Auto-sync on boot if configured
	if SettingsStore.load_auto_sync() and not SettingsStore.load_sync_url().is_empty():
		cloud_sync.sync_now.call_deferred(false, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_WM_GO_BACK_REQUEST \
			or what == NOTIFICATION_EXIT_TREE:
		process_offline_progress(false)
		save_game(what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		process_offline_progress(true)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


func reset_new_game(write_disk: bool = true) -> void:
	lumens = 240
	xp = 0
	pilot_rank = 1
	attribute_points = 2
	lifetime_earned = 0
	total_ore_mined = 0
	total_relics_scanned = 0
	current_sector_id = "sanctuary_reach"
	discovered_sectors = ["sanctuary_reach", "ashen_belt", "shattered_viaduct"]
	active_ship_id = "nocturne_skiff"
	owned_ships = ["nocturne_skiff"]
	upgrades = {
		"mining_laser": 1,
		"cargo_bay": 1,
		"orbit_drive": 1,
		"scanner": 1,
		"barge_rig": 1,
	}
	attributes = {
		"charisma": 2,
		"perception": 2,
		"intelligence": 2,
		"endurance": 2,
		"luck": 2,
	}
	skills = {
		"mining": 1,
		"barge_ops": 1,
		"reprocessing": 1,
		"astrometrics": 1,
		"moon_harvesting": 1,
		"trade_craft": 1,
	}
	active_training = {}
	cargo = {}
	hangar_ores = {}
	hangar_minerals = {}
	hangar_relics = {}
	deployed_barges = []
	scanned_moons = []
	moon_extractors = []
	npc_haggle_bonus = {}
	npc_insight_claimed = []
	rumor_stashes = []
	active_contracts = [
		{"id": "mine_sanctuary", "progress": 0, "completed": false},
		{"id": "deploy_first_barge", "progress": 0, "completed": false},
	]
	completed_contracts = []
	save_updated_at_ms = _now_ms()
	last_offline_summary = ""
	if write_disk:
		save_game(false)
	state_changed.emit()
	contract_updated.emit()
	barges_changed.emit()
	rumor_stashes_changed.emit()


func serialize_state() -> Dictionary:
	return {
		"version": 2,
		"lumens": lumens,
		"xp": xp,
		"pilot_rank": pilot_rank,
		"attribute_points": attribute_points,
		"lifetime_earned": lifetime_earned,
		"total_ore_mined": total_ore_mined,
		"total_relics_scanned": total_relics_scanned,
		"current_sector_id": current_sector_id,
		"discovered_sectors": discovered_sectors,
		"active_ship_id": active_ship_id,
		"owned_ships": owned_ships,
		"upgrades": upgrades,
		"attributes": attributes,
		"skills": skills,
		"active_training": active_training,
		"cargo": cargo,
		"hangar_ores": hangar_ores,
		"hangar_minerals": hangar_minerals,
		"hangar_relics": hangar_relics,
		"deployed_barges": deployed_barges,
		"scanned_moons": scanned_moons,
		"moon_extractors": moon_extractors,
		"npc_haggle_bonus": npc_haggle_bonus,
		"npc_insight_claimed": npc_insight_claimed,
		"rumor_stashes": rumor_stashes,
		"active_contracts": active_contracts,
		"completed_contracts": completed_contracts,
		"save_updated_at_ms": save_updated_at_ms,
		"sync_revision": sync_revision,
	}


func save_game(trigger_cloud: bool = false) -> void:
	_save_dirty = false
	save_updated_at_ms = _now_ms()
	var payload := serialize_state()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload))
		f.close()
	if trigger_cloud and cloud_sync and SettingsStore.load_auto_sync() and not SettingsStore.load_sync_url().is_empty():
		cloud_sync.sync_now(false, false)


func flush_dirty_save() -> void:
	if _save_dirty:
		save_game(false)


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	_apply_state_dict(parsed)
	return true


func apply_remote_state(parsed: Dictionary, remote_rev: int, remote_ts: int) -> void:
	_apply_state_dict(parsed)
	sync_revision = remote_rev
	save_updated_at_ms = remote_ts
	process_offline_progress(false)
	save_game(false)
	notification_posted.emit("SYNCED FROM XSERVER (REV %d)" % remote_rev, Color(0.56, 0.84, 1.0, 1.0))


func _apply_state_dict(parsed: Dictionary) -> void:
	lumens = maxi(0, int(parsed.get("lumens", 240)))
	xp = maxi(0, int(parsed.get("xp", 0)))
	pilot_rank = maxi(1, int(parsed.get("pilot_rank", 1)))
	attribute_points = maxi(0, int(parsed.get("attribute_points", 2)))
	lifetime_earned = maxi(0, int(parsed.get("lifetime_earned", 0)))
	total_ore_mined = maxi(0, int(parsed.get("total_ore_mined", 0)))
	total_relics_scanned = maxi(0, int(parsed.get("total_relics_scanned", 0)))

	current_sector_id = str(parsed.get("current_sector_id", "sanctuary_reach"))
	if not GameData.SECTORS.has(current_sector_id):
		current_sector_id = "sanctuary_reach"

	discovered_sectors.clear()
	for s in parsed.get("discovered_sectors", ["sanctuary_reach", "ashen_belt", "shattered_viaduct"]):
		var sid := str(s)
		if GameData.SECTORS.has(sid) and not discovered_sectors.has(sid):
			discovered_sectors.append(sid)
	if not discovered_sectors.has(current_sector_id):
		discovered_sectors.append(current_sector_id)

	active_ship_id = str(parsed.get("active_ship_id", "nocturne_skiff"))
	if not GameData.SHIPS.has(active_ship_id):
		active_ship_id = "nocturne_skiff"

	owned_ships.clear()
	for sh in parsed.get("owned_ships", ["nocturne_skiff"]):
		var shid := str(sh)
		if GameData.SHIPS.has(shid) and not owned_ships.has(shid):
			owned_ships.append(shid)
	if not owned_ships.has("nocturne_skiff"):
		owned_ships.append("nocturne_skiff")
	if not owned_ships.has(active_ship_id):
		active_ship_id = "nocturne_skiff"

	var raw_upg = parsed.get("upgrades", {})
	if typeof(raw_upg) == TYPE_DICTIONARY:
		for k in GameData.UPGRADE_ORDER:
			upgrades[k] = clampi(int(raw_upg.get(k, 1)), 1, 4)

	var raw_attr = parsed.get("attributes", {})
	if typeof(raw_attr) == TYPE_DICTIONARY:
		for k in GameData.ATTRIBUTE_ORDER:
			attributes[k] = clampi(int(raw_attr.get(k, 2)), 1, 10)

	var raw_sk = parsed.get("skills", {})
	if typeof(raw_sk) == TYPE_DICTIONARY:
		for k in GameData.SKILL_ORDER:
			skills[k] = clampi(int(raw_sk.get(k, 1)), 1, 5)

	var raw_tr = parsed.get("active_training", {})
	active_training = raw_tr if typeof(raw_tr) == TYPE_DICTIONARY else {}

	cargo = _clean_int_dict(parsed.get("cargo", {}))
	hangar_ores = _clean_int_dict(parsed.get("hangar_ores", {}))
	hangar_minerals = _clean_int_dict(parsed.get("hangar_minerals", {}))
	hangar_relics = _clean_int_dict(parsed.get("hangar_relics", {}))

	deployed_barges = []
	for b in parsed.get("deployed_barges", []):
		if b is Dictionary and GameData.SECTORS.has(str(b.get("sector_id", ""))):
			deployed_barges.append(b.duplicate(true))

	scanned_moons.clear()
	for m in parsed.get("scanned_moons", []):
		var mid := str(m)
		if not scanned_moons.has(mid):
			scanned_moons.append(mid)

	moon_extractors = []
	for ex in parsed.get("moon_extractors", []):
		if ex is Dictionary and GameData.SECTORS.has(str(ex.get("sector_id", ""))):
			moon_extractors.append(ex.duplicate(true))

	npc_haggle_bonus = {}
	var raw_hag = parsed.get("npc_haggle_bonus", {})
	if typeof(raw_hag) == TYPE_DICTIONARY:
		for k in raw_hag.keys():
			npc_haggle_bonus[str(k)] = clampf(float(raw_hag[k]), 0.0, 0.5)

	npc_insight_claimed.clear()
	for nid in parsed.get("npc_insight_claimed", []):
		npc_insight_claimed.append(str(nid))

	rumor_stashes = []
	for rs in parsed.get("rumor_stashes", []):
		if rs is Dictionary and GameData.SECTORS.has(str(rs.get("sector_id", ""))):
			rumor_stashes.append(rs.duplicate(true))

	active_contracts = []
	for c in parsed.get("active_contracts", []):
		if c is Dictionary and GameData.CONTRACTS.has(str(c.get("id", ""))):
			active_contracts.append({
				"id": str(c["id"]),
				"progress": int(c.get("progress", 0)),
				"completed": bool(c.get("completed", false)),
			})
	if active_contracts.is_empty():
		active_contracts.append({"id": "mine_sanctuary", "progress": 0, "completed": false})

	completed_contracts.clear()
	for cid in parsed.get("completed_contracts", []):
		completed_contracts.append(str(cid))

	save_updated_at_ms = int(parsed.get("save_updated_at_ms", _now_ms()))
	sync_revision = int(parsed.get("sync_revision", 0))

	state_changed.emit()
	contract_updated.emit()
	barges_changed.emit()
	rumor_stashes_changed.emit()


func _clean_int_dict(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) == TYPE_DICTIONARY:
		for k in raw.keys():
			var v := int(raw[k])
			if v > 0:
				out[str(k)] = v
	return out


func has_meaningful_progress() -> bool:
	return lifetime_earned > 0 or total_ore_mined > 0 or xp > 0 or not cargo.is_empty() or owned_ships.size() > 1 or deployed_barges.size() > 0 or moon_extractors.size() > 0 or scanned_moons.size() > 0 or lumens > 300


# --- Derived Ship, Character & Mining Stats ---

func get_active_ship() -> Dictionary:
	return GameData.SHIPS.get(active_ship_id, GameData.SHIPS["nocturne_skiff"])


func get_tier(sys_id: String) -> int:
	return clampi(int(upgrades.get(sys_id, 1)), 1, 4)


func get_attr(attr_id: String) -> int:
	return clampi(int(attributes.get(attr_id, 1)), 1, 10)


func get_skill(skill_id: String) -> int:
	return clampi(int(skills.get(skill_id, 1)), 1, 5)


func get_max_speed() -> float:
	var base := float(get_active_ship()["speed"])
	var mults := [1.0, 1.16, 1.32, 1.50]
	return base * mults[get_tier("orbit_drive") - 1]


func get_mining_range() -> float:
	var table := [360.0, 420.0, 480.0, 550.0]
	return table[get_tier("mining_laser") - 1]


func get_mining_yield_per_cycle() -> float:
	var ship_mult := float(get_active_ship()["mining_bonus"])
	var laser_mults := [1.0, 1.35, 1.75, 2.25]
	var skill_mult := 1.0 + float(get_skill("mining") - 1) * 0.12
	return 2.0 * ship_mult * laser_mults[get_tier("mining_laser") - 1] * skill_mult


func get_mining_beams() -> int:
	return int(get_active_ship()["beams"])


func get_cargo_capacity_m3() -> float:
	var base := float(get_active_ship()["ore_hold_m3"])
	var bay_mults := [1.0, 1.35, 1.75, 2.30]
	var end_mult := 1.0 + float(get_attr("endurance") - 1) * 0.08
	return roundf(base * bay_mults[get_tier("cargo_bay") - 1] * end_mult)


func get_cargo_used_m3() -> float:
	var used := 0.0
	for k in cargo.keys():
		var qty := int(cargo[k])
		if qty <= 0:
			continue
		if GameData.ORES.has(k):
			used += float(GameData.ORES[k]["volume"]) * qty
		elif GameData.RELICS.has(k):
			used += float(GameData.RELICS[k]["volume"]) * qty
	return used


func get_scan_radius() -> float:
	var base_table := [440.0, 560.0, 700.0, 860.0]
	var ship_mult := float(get_active_ship()["scan_bonus"])
	var per_mult := 1.0 + float(get_attr("perception") - 1) * 0.10
	var sk_mult := 1.0 + float(get_skill("astrometrics") - 1) * 0.15
	return base_table[get_tier("scanner") - 1] * ship_mult * per_mult * sk_mult


func get_magnet_radius() -> float:
	return get_scan_radius() * 0.55


func get_max_barges() -> int:
	return int(get_active_ship()["barge_slots"]) + (get_skill("barge_ops") - 1)


func get_max_moon_extractors() -> int:
	return get_skill("moon_harvesting")


func get_barge_yield_mult() -> float:
	var rig_mults := [1.0, 1.30, 1.65, 2.10]
	var sk_mult := 1.0 + float(get_skill("barge_ops") - 1) * 0.15
	return rig_mults[get_tier("barge_rig") - 1] * sk_mult


func get_barge_storage_mult() -> float:
	var rig_mults := [1.0, 1.25, 1.55, 1.95]
	var end_mult := 1.0 + float(get_attr("endurance") - 1) * 0.10
	return rig_mults[get_tier("barge_rig") - 1] * end_mult


func get_refine_efficiency() -> float:
	var base := 0.58
	var int_bonus := float(get_attr("intelligence") - 1) * 0.05
	var sk_bonus := float(get_skill("reprocessing") - 1) * 0.06
	return clampf(base + int_bonus + sk_bonus, 0.55, 0.96)


func get_sell_multiplier(sector_id: String = "") -> float:
	var sid := sector_id if not sector_id.is_empty() else current_sector_id
	var sec_mult := float(GameData.SECTORS[sid]["market_mult"])
	var cha_bonus := float(get_attr("charisma") - 1) * 0.04
	var tr_bonus := float(get_skill("trade_craft") - 1) * 0.05
	var haggle := float(npc_haggle_bonus.get(sid, 0.0))
	return sec_mult * (1.0 + cha_bonus + tr_bonus + haggle)


func get_item_sell_price(item_id: String, sector_id: String = "") -> int:
	var base := 10.0
	if GameData.ORES.has(item_id):
		base = float(GameData.ORES[item_id]["base_price"])
	elif GameData.MINERALS.has(item_id):
		base = float(GameData.MINERALS[item_id]["base_price"])
	elif GameData.RELICS.has(item_id):
		base = float(GameData.RELICS[item_id]["base_price"])
	return maxi(1, int(round(base * get_sell_multiplier(sector_id))))


# --- Offline Progression Engine (Wall-Clock Time-Based) ---

func process_offline_progress(emit_summary: bool = false) -> String:
	var now := _now_ms()
	var total_barge_units := 0
	var total_moon_units := 0
	var skill_completed_name := ""
	var dirty := false

	# 1. Active Offline Skill Training
	if not active_training.is_empty():
		var ends_at := int(active_training.get("ends_at_ms", 0))
		if now >= ends_at and ends_at > 0:
			var sk_id := str(active_training.get("skill", ""))
			var tgt := clampi(int(active_training.get("target_level", 2)), 1, 5)
			if GameData.SKILLS.has(sk_id):
				skills[sk_id] = maxi(int(skills.get(sk_id, 1)), tgt)
				skill_completed_name = "%s Lv %d" % [GameData.SKILLS[sk_id]["name"], tgt]
			active_training = {}
			dirty = true

	# 2. Offline Deployed Mining Barges (realistic hourly rate — small yield over a few minutes!)
	var y_mult := get_barge_yield_mult()
	var s_mult := get_barge_storage_mult()
	for b in deployed_barges:
		var last_ms := int(b.get("last_tick_ms", now))
		var elapsed_sec := clampf(float(now - last_ms) / 1000.0, 0.0, 86400.0 * 7.0)
		if elapsed_sec < 1.0:
			continue
		var tier_idx := clampi(int(b.get("tier", 1)) - 1, 0, GameData.BARGE_TIERS.size() - 1)
		var tdef: Dictionary = GameData.BARGE_TIERS[tier_idx]
		var rate_per_sec := (float(tdef["units_per_hour"]) * y_mult) / 3600.0
		var max_cap := float(int(round(float(tdef["max_storage"]) * s_mult)))
		b["max_storage"] = int(max_cap)

		var prev_stored := float(b.get("stored_units", 0.0))
		var added := rate_per_sec * elapsed_sec
		var next_stored := minf(max_cap, prev_stored + added)
		var whole_gained := int(floor(next_stored)) - int(floor(prev_stored))
		if whole_gained > 0:
			total_barge_units += whole_gained
		b["stored_units"] = next_stored
		b["last_tick_ms"] = now
		dirty = true

	# 3. Offline Moon Extractors (rewarding hourly rate: 22 units/hr * level * richness)
	var moon_sk := 1.0 + float(get_skill("moon_harvesting") - 1) * 0.15
	for ex in moon_extractors:
		var last_ms := int(ex.get("last_tick_ms", now))
		var elapsed_sec := clampf(float(now - last_ms) / 1000.0, 0.0, 86400.0 * 7.0)
		if elapsed_sec < 1.0:
			continue
		var lvl := maxi(1, int(ex.get("level", 1)))
		var rich := float(ex.get("richness", 1.0))
		var rate_per_sec := (22.0 * float(lvl) * rich * moon_sk) / 3600.0
		var max_cap := float(320 * lvl)
		ex["max_storage"] = int(max_cap)
		var prev_stored := float(ex.get("stored_units", 0.0))
		var next_stored := minf(max_cap, prev_stored + rate_per_sec * elapsed_sec)
		var whole_gained := int(floor(next_stored)) - int(floor(prev_stored))
		if whole_gained > 0:
			total_moon_units += whole_gained
		ex["stored_units"] = next_stored
		ex["last_tick_ms"] = now
		dirty = true

	var parts: Array[String] = []
	if total_barge_units > 0:
		parts.append("Barges +%d ore" % total_barge_units)
	if total_moon_units > 0:
		parts.append("Moons +%d ore" % total_moon_units)
	if not skill_completed_name.is_empty():
		parts.append("Trained %s" % skill_completed_name)

	var summary := " · ".join(parts)
	if dirty:
		if total_barge_units > 0 or total_moon_units > 0 or not skill_completed_name.is_empty():
			save_game(false)
		state_changed.emit()
		if emit_summary and not summary.is_empty():
			notification_posted.emit("OFFLINE REPORT: " + summary, Color(0.56, 0.86, 1.0, 1.0))
	return summary


# --- Mining, Cargo, Hangar & Refining ---

func add_lumens(amount: int) -> void:
	var v := maxi(0, amount)
	if v <= 0:
		return
	lumens += v
	lifetime_earned += v
	_save_dirty = true
	state_changed.emit()


func add_xp(amount: int) -> void:
	var v := maxi(0, amount)
	if v <= 0:
		return
	xp += v
	var needed := pilot_rank * 180
	while xp >= needed:
		xp -= needed
		pilot_rank += 1
		attribute_points += 1
		notification_posted.emit("RANK UP · LEVEL %d (+1 CHARACTER POINT)" % pilot_rank, Color(1.0, 0.90, 0.62, 1.0))
		needed = pilot_rank * 180
	_save_dirty = true
	state_changed.emit()


func add_cargo_item(item_id: String, amount: int = 1) -> int:
	if amount <= 0:
		return 0
	var unit_vol := 1.0
	if GameData.ORES.has(item_id):
		unit_vol = float(GameData.ORES[item_id]["volume"])
	elif GameData.RELICS.has(item_id):
		unit_vol = float(GameData.RELICS[item_id]["volume"])

	var free_m3 := maxf(0.0, get_cargo_capacity_m3() - get_cargo_used_m3())
	var max_fit := int(floor(free_m3 / maxf(0.1, unit_vol)))
	var accepted := mini(amount, max_fit)
	if accepted <= 0:
		notification_posted.emit("ORE HOLD FULL (%.0f/%.0f m³) · DOCK TO OFFLOAD" % [get_cargo_used_m3(), get_cargo_capacity_m3()], Color(1.0, 0.72, 0.54, 1.0))
		return 0
	cargo[item_id] = int(cargo.get(item_id, 0)) + accepted
	if GameData.ORES.has(item_id):
		total_ore_mined += accepted
		_advance_contracts("mine", current_sector_id, accepted)
	_save_dirty = true
	state_changed.emit()
	return accepted


func deposit_cargo_to_hangar() -> int:
	var moved := 0
	for k in cargo.keys():
		var qty := int(cargo[k])
		if qty <= 0:
			continue
		if GameData.ORES.has(k):
			hangar_ores[k] = int(hangar_ores.get(k, 0)) + qty
			moved += qty
		elif GameData.RELICS.has(k):
			hangar_relics[k] = int(hangar_relics.get(k, 0)) + qty
			moved += qty
	cargo.clear()
	if moved > 0:
		save_game(false)
		state_changed.emit()
	return moved


func refine_ore_in_hangar(ore_id: String) -> Dictionary:
	var qty := int(hangar_ores.get(ore_id, 0))
	if qty <= 0 or not GameData.ORES.has(ore_id):
		return {}
	var eff := get_refine_efficiency()
	var yield_map: Dictionary = GameData.ORES[ore_id]["refine"]
	var produced := {}
	for mid in yield_map.keys():
		var gain := maxi(1, int(floor(float(qty) * float(yield_map[mid]) * eff)))
		hangar_minerals[mid] = int(hangar_minerals.get(mid, 0)) + gain
		produced[mid] = gain
	hangar_ores.erase(ore_id)
	add_xp(maxi(5, qty * 2))
	_advance_contracts("refine", current_sector_id, qty)
	save_game(true)
	state_changed.emit()
	return produced


func refine_all_ores() -> int:
	var total_refined := 0
	for oid in hangar_ores.keys().duplicate():
		var qty := int(hangar_ores.get(oid, 0))
		if qty > 0:
			refine_ore_in_hangar(oid)
			total_refined += qty
	if total_refined > 0:
		notification_posted.emit("REFINED %d ORE INTO MINERALS" % total_refined, Color(0.56, 0.84, 1.0, 1.0))
	return total_refined


func sell_hangar_item(bucket: String, item_id: String) -> int:
	var dict: Dictionary = hangar_ores if bucket == "ore" else (hangar_minerals if bucket == "mineral" else hangar_relics)
	var qty := int(dict.get(item_id, 0))
	if qty <= 0:
		return 0
	var earned := qty * get_item_sell_price(item_id)
	dict.erase(item_id)
	add_lumens(earned)
	save_game(true)
	return earned


func sell_all_hangar() -> int:
	var total := 0
	for oid in hangar_ores.keys().duplicate():
		total += sell_hangar_item("ore", oid)
	for mid in hangar_minerals.keys().duplicate():
		total += sell_hangar_item("mineral", mid)
	for rid in hangar_relics.keys().duplicate():
		total += sell_hangar_item("relic", rid)
	if total > 0:
		notification_posted.emit("SOLD HANGAR +%d LM" % total, Color(1.0, 0.90, 0.62, 1.0))
	return total


# --- Deployed Offline Mining Barges ---

func deploy_mining_barge(sector_id: String, ore_id: String, world_pos: Vector2) -> bool:
	if deployed_barges.size() >= get_max_barges():
		notification_posted.emit("MAX BARGES REACHED (%d/%d) · TRAIN BARGE OPS" % [deployed_barges.size(), get_max_barges()], Color(1.0, 0.72, 0.54, 1.0))
		return false
	var cost := int(GameData.BARGE_TIERS[0]["cost"])
	if lumens < cost:
		notification_posted.emit("NEED %d LM TO DEPLOY MINING BARGE" % cost, Color(1.0, 0.72, 0.54, 1.0))
		return false
	lumens -= cost
	var barge_id := "barge_%d_%d" % [_now_ms(), deployed_barges.size()]
	var cap := int(round(float(GameData.BARGE_TIERS[0]["max_storage"]) * get_barge_storage_mult()))
	deployed_barges.append({
		"id": barge_id,
		"sector_id": sector_id,
		"ore_id": ore_id,
		"pos_x": world_pos.x,
		"pos_y": world_pos.y,
		"tier": 1,
		"stored_units": 0.0,
		"max_storage": cap,
		"last_tick_ms": _now_ms(),
	})
	add_xp(65)
	_advance_contracts("deploy_barge", sector_id, 1)
	save_game(true)
	barges_changed.emit()
	state_changed.emit()
	notification_posted.emit("MINING BARGE ANCHORED · MINES OFFLINE", Color(0.56, 0.86, 1.0, 1.0))
	return true


func upgrade_mining_barge(barge_id: String) -> bool:
	for b in deployed_barges:
		if str(b.get("id", "")) == barge_id:
			var cur_tier := int(b.get("tier", 1))
			if cur_tier >= GameData.BARGE_TIERS.size():
				return false
			var cost := int(GameData.BARGE_TIERS[cur_tier]["cost"])
			if lumens < cost:
				return false
			lumens -= cost
			b["tier"] = cur_tier + 1
			b["max_storage"] = int(round(float(GameData.BARGE_TIERS[cur_tier]["max_storage"]) * get_barge_storage_mult()))
			save_game(true)
			barges_changed.emit()
			state_changed.emit()
			notification_posted.emit("BARGE UPGRADED TO TIER %d" % (cur_tier + 1), Color(1.0, 0.90, 0.62, 1.0))
			return true
	return false


func collect_barge_ore(barge_id: String, to_hangar: bool = true) -> int:
	process_offline_progress(false)
	for b in deployed_barges:
		if str(b.get("id", "")) == barge_id:
			var whole := int(floor(float(b.get("stored_units", 0.0))))
			if whole <= 0:
				return 0
			var oid := str(b.get("ore_id", "aether_ore"))
			if to_hangar:
				hangar_ores[oid] = int(hangar_ores.get(oid, 0)) + whole
				b["stored_units"] = float(b.get("stored_units", 0.0)) - float(whole)
				total_ore_mined += whole
				add_xp(maxi(5, whole * 2))
				save_game(true)
				state_changed.emit()
				notification_posted.emit("COLLECTED +%d %s TO HANGAR" % [whole, GameData.ORES[oid]["name"].to_upper()], Color(0.56, 0.86, 1.0, 1.0))
				return whole
			else:
				var fit := add_cargo_item(oid, whole)
				if fit > 0:
					b["stored_units"] = float(b.get("stored_units", 0.0)) - float(fit)
					save_game(true)
					state_changed.emit()
				return fit
	return 0


func recall_barge(barge_id: String) -> bool:
	for i in range(deployed_barges.size()):
		if str(deployed_barges[i].get("id", "")) == barge_id:
			collect_barge_ore(barge_id, true)
			deployed_barges.remove_at(i)
			save_game(true)
			barges_changed.emit()
			state_changed.emit()
			notification_posted.emit("MINING BARGE RECALLED", Color(0.95, 0.94, 0.88, 1.0))
			return true
	return false


# --- Moons & Passive Moon Extractors ---

func survey_sector_moons(sector_id: String) -> int:
	var sec: Dictionary = GameData.SECTORS[sector_id]
	var newly := 0
	for m in sec.get("moons", []):
		var mid := str(m["id"])
		if not scanned_moons.has(mid):
			scanned_moons.append(mid)
			newly += 1
	if newly > 0:
		add_xp(45 * newly)
		save_game(false)
		state_changed.emit()
	return newly


func deploy_moon_extractor(sector_id: String, moon_def: Dictionary) -> bool:
	if moon_extractors.size() >= get_max_moon_extractors():
		notification_posted.emit("MAX MOON EXTRACTORS (%d/%d) · TRAIN MOON HARVESTING" % [moon_extractors.size(), get_max_moon_extractors()], Color(1.0, 0.72, 0.54, 1.0))
		return false
	var mid := str(moon_def["id"])
	for ex in moon_extractors:
		if str(ex["moon_id"]) == mid:
			return false
	var cost := 1200
	if lumens < cost:
		notification_posted.emit("NEED %d LM FOR MOON EXTRACTOR" % cost, Color(1.0, 0.72, 0.54, 1.0))
		return false
	lumens -= cost
	moon_extractors.append({
		"moon_id": mid,
		"sector_id": sector_id,
		"moon_name": str(moon_def["name"]),
		"ore_id": str(moon_def["ore_id"]),
		"richness": float(moon_def["richness"]),
		"level": 1,
		"stored_units": 0.0,
		"max_storage": 320,
		"last_tick_ms": _now_ms(),
	})
	add_xp(120)
	save_game(true)
	state_changed.emit()
	notification_posted.emit("MOON EXTRACTOR ONLINE: %s" % str(moon_def["name"]).to_upper(), Color(0.56, 0.86, 1.0, 1.0))
	return true


func upgrade_moon_extractor(moon_id: String) -> bool:
	for ex in moon_extractors:
		if str(ex["moon_id"]) == moon_id:
			var cur_lvl := maxi(1, int(ex.get("level", 1)))
			if cur_lvl >= 4:
				return false
			var cost := 1200 * (cur_lvl + 1)
			if lumens < cost:
				return false
			process_offline_progress(false)
			lumens -= cost
			ex["level"] = cur_lvl + 1
			ex["max_storage"] = 320 * (cur_lvl + 1)
			save_game(true)
			state_changed.emit()
			notification_posted.emit("MOON EXTRACTOR UPGRADED TO LV %d" % (cur_lvl + 1), Color(1.0, 0.90, 0.62, 1.0))
			return true
	return false


func collect_moon_extractor(moon_id: String) -> int:
	process_offline_progress(false)
	for ex in moon_extractors:
		if str(ex["moon_id"]) == moon_id:
			var whole := int(floor(float(ex.get("stored_units", 0.0))))
			if whole <= 0:
				return 0
			var oid := str(ex["ore_id"])
			hangar_ores[oid] = int(hangar_ores.get(oid, 0)) + whole
			ex["stored_units"] = float(ex.get("stored_units", 0.0)) - float(whole)
			add_xp(maxi(5, whole * 2))
			save_game(true)
			state_changed.emit()
			notification_posted.emit("MOON HAUL +%d %s TO HANGAR" % [whole, GameData.ORES[oid]["name"].to_upper()], Color(1.0, 0.90, 0.62, 1.0))
			return whole
	return 0


# --- Ships, Refits, Character Attributes & Offline Skills ---

func get_upgrade_cost(sys_id: String) -> int:
	var tier := get_tier(sys_id)
	if tier >= 4:
		return -1
	return GameData.UPGRADE_COSTS[tier - 1]


func buy_upgrade(sys_id: String) -> bool:
	var cost := get_upgrade_cost(sys_id)
	if cost < 0 or lumens < cost:
		return false
	lumens -= cost
	upgrades[sys_id] = get_tier(sys_id) + 1
	save_game(true)
	state_changed.emit()
	notification_posted.emit("%s TIER %d INSTALLED" % [GameData.UPGRADE_SYSTEMS[sys_id]["name"], upgrades[sys_id]], Color(0.56, 0.84, 1.0, 1.0))
	return true


func get_ship_mineral_cost(ship_id: String) -> Dictionary:
	var raw: Dictionary = GameData.SHIPS[ship_id].get("build_minerals", {})
	var discount := 1.0 - clampf(float(get_attr("intelligence") - 1) * 0.03, 0.0, 0.27)
	var out := {}
	for mid in raw.keys():
		out[mid] = maxi(1, int(ceil(float(raw[mid]) * discount)))
	return out


func can_build_ship_minerals(ship_id: String) -> bool:
	var req := get_ship_mineral_cost(ship_id)
	if req.is_empty():
		return false
	for mid in req.keys():
		if int(hangar_minerals.get(mid, 0)) < int(req[mid]):
			return false
	return true


func buy_or_equip_ship(ship_id: String, use_minerals: bool = false) -> bool:
	if not GameData.SHIPS.has(ship_id):
		return false
	if owned_ships.has(ship_id):
		active_ship_id = ship_id
		save_game(true)
		state_changed.emit()
		notification_posted.emit("BOARDED %s" % GameData.SHIPS[ship_id]["name"], Color(0.56, 0.84, 1.0, 1.0))
		return true

	if use_minerals:
		if not can_build_ship_minerals(ship_id):
			return false
		var req := get_ship_mineral_cost(ship_id)
		for mid in req.keys():
			hangar_minerals[mid] = int(hangar_minerals.get(mid, 0)) - int(req[mid])
			if hangar_minerals[mid] <= 0:
				hangar_minerals.erase(mid)
	else:
		var price := int(GameData.SHIPS[ship_id]["price"])
		if lumens < price:
			return false
		lumens -= price

	owned_ships.append(ship_id)
	active_ship_id = ship_id
	add_xp(180)
	save_game(true)
	state_changed.emit()
	notification_posted.emit("COMMISSIONED %s" % GameData.SHIPS[ship_id]["name"], Color(1.0, 0.90, 0.62, 1.0))
	return true


func spend_attribute_point(attr_id: String) -> bool:
	if attribute_points <= 0 or not GameData.ATTRIBUTES.has(attr_id):
		return false
	var cur := get_attr(attr_id)
	if cur >= 10:
		return false
	attribute_points -= 1
	attributes[attr_id] = cur + 1
	save_game(true)
	state_changed.emit()
	notification_posted.emit("%s RAISED TO %d" % [GameData.ATTRIBUTES[attr_id]["name"], cur + 1], GameData.ATTRIBUTES[attr_id]["color"])
	return true


func get_skill_train_seconds(skill_id: String) -> int:
	var cur := get_skill(skill_id)
	var base := int(GameData.SKILLS[skill_id]["base_sec"])
	return int(round(float(base) * pow(2.1, float(cur - 1))))


func start_skill_training(skill_id: String) -> bool:
	if not GameData.SKILLS.has(skill_id):
		return false
	var cur := get_skill(skill_id)
	if cur >= 5:
		return false
	var dur_sec := get_skill_train_seconds(skill_id)
	active_training = {
		"skill": skill_id,
		"target_level": cur + 1,
		"ends_at_ms": _now_ms() + dur_sec * 1000,
	}
	save_game(true)
	state_changed.emit()
	notification_posted.emit("TRAINING %s LV %d" % [GameData.SKILLS[skill_id]["name"].to_upper(), cur + 1], Color(0.56, 0.84, 1.0, 1.0))
	return true


# --- RPG Speech Checks & Rumor Stashes ---

func get_speech_chance(stat_id: String, dc: int) -> int:
	var val := get_attr(stat_id)
	var luck_bonus := (get_attr("luck") - 1) * 5
	if val >= dc:
		return 100
	var deficit := dc - val
	return clampi(62 - deficit * 22 + luck_bonus, 12, 95)


func attempt_npc_haggle(npc_id: String, sector_id: String) -> Dictionary:
	var npc: Dictionary = GameData.NPCS[npc_id]
	var chance := get_speech_chance(str(npc["haggle_stat"]), int(npc["haggle_dc"]))
	var roll := randi_range(1, 100)
	if roll <= chance:
		npc_haggle_bonus[sector_id] = float(npc["haggle_bonus"])
		add_xp(60)
		save_game(true)
		state_changed.emit()
		return {"ok": true, "text": str(npc["haggle_success"]), "chance": chance}
	return {"ok": false, "text": str(npc["haggle_fail"]), "chance": chance}


func attempt_npc_rumor(npc_id: String) -> Dictionary:
	var npc: Dictionary = GameData.NPCS[npc_id]
	var target_sec := str(npc["rumor_target_sector"])
	for rs in rumor_stashes:
		if str(rs.get("source_npc", "")) == npc_id and not bool(rs.get("claimed", false)):
			return {"ok": true, "text": "You already have an active beacon from me in %s (%s). Fly there and SCAN it!" % [GameData.SECTORS[target_sec]["name"], str(rs["landmark"])], "chance": 100}

	var chance := get_speech_chance(str(npc["rumor_stat"]), int(npc["rumor_dc"]))
	var roll := randi_range(1, 100)
	if roll <= chance:
		if not discovered_sectors.has(target_sec):
			discovered_sectors.append(target_sec)
		var sid := "stash_%s_%d" % [npc_id, _now_ms()]
		rumor_stashes.append({
			"id": sid,
			"sector_id": target_sec,
			"landmark": str(npc["rumor_landmark"]),
			"source_npc": npc_id,
			"pos_x": randf_range(-1100.0, 1100.0),
			"pos_y": randf_range(-620.0, 620.0),
			"claimed": false,
		})
		add_xp(85)
		save_game(true)
		rumor_stashes_changed.emit()
		state_changed.emit()
		notification_posted.emit("SECRET STASH CHARTED IN %s" % GameData.SECTORS[target_sec]["name"], Color(1.0, 0.90, 0.62, 1.0))
		return {"ok": true, "text": str(npc["rumor_success"]), "chance": chance}
	return {"ok": false, "text": str(npc["rumor_fail"]), "chance": chance}


func attempt_npc_insight(npc_id: String) -> Dictionary:
	if npc_insight_claimed.has(npc_id):
		return {"ok": true, "text": "We have already settled that matter, Navigator. Safe voyages.", "chance": 100}
	var npc: Dictionary = GameData.NPCS[npc_id]
	var chance := get_speech_chance(str(npc["insight_stat"]), int(npc["insight_dc"]))
	var roll := randi_range(1, 100)
	if roll <= chance:
		npc_insight_claimed.append(npc_id)
		add_lumens(int(npc["insight_reward_lm"]))
		add_xp(int(npc["insight_reward_xp"]))
		save_game(true)
		return {"ok": true, "text": str(npc["insight_success"]), "chance": chance}
	return {"ok": false, "text": str(npc["insight_fail"]), "chance": chance}


func claim_rumor_stash(stash_id: String) -> Dictionary:
	for rs in rumor_stashes:
		if str(rs.get("id", "")) == stash_id and not bool(rs.get("claimed", false)):
			rs["claimed"] = true
			var sec_mult := float(GameData.SECTORS[str(rs["sector_id"])]["market_mult"])
			var sk_mult := 1.0 + float(get_skill("astrometrics") - 1) * 0.15 + float(get_attr("perception") - 1) * 0.08
			var lm := int(round(420.0 * sec_mult * sk_mult))
			add_lumens(lm)
			add_xp(160)
			var relic_id: String = GameData.RELIC_ORDER[mini(GameData.RELIC_ORDER.size() - 1, randi_range(1, 3))]
			hangar_relics[relic_id] = int(hangar_relics.get(relic_id, 0)) + 1
			record_relic_scan(current_sector_id)
			save_game(true)
			rumor_stashes_changed.emit()
			state_changed.emit()
			return {"lumens": lm, "relic": relic_id}
	return {}


# --- Warp & Contracts ---

func warp_to_sector(sector_id: String) -> void:
	if not GameData.SECTORS.has(sector_id):
		return
	current_sector_id = sector_id
	if not discovered_sectors.has(sector_id):
		discovered_sectors.append(sector_id)
	for link in GameData.SECTORS[sector_id]["links"]:
		var lstr := str(link)
		if not discovered_sectors.has(lstr):
			discovered_sectors.append(lstr)
	save_game(true)
	state_changed.emit()


func has_contract(contract_id: String) -> bool:
	for c in active_contracts:
		if c["id"] == contract_id:
			return true
	return false


func accept_contract(contract_id: String) -> bool:
	if not GameData.CONTRACTS.has(contract_id) or has_contract(contract_id):
		return false
	if active_contracts.size() >= 3:
		notification_posted.emit("MAX 3 ACTIVE CONTRACTS", Color(1.0, 0.72, 0.56, 1.0))
		return false
	active_contracts.append({"id": contract_id, "progress": 0, "completed": false})
	save_game(false)
	contract_updated.emit()
	return true


func claim_contract(contract_id: String) -> bool:
	for i in range(active_contracts.size()):
		var c: Dictionary = active_contracts[i]
		if c["id"] == contract_id and bool(c["completed"]):
			var def: Dictionary = GameData.CONTRACTS[contract_id]
			add_lumens(int(def["reward_lumens"]))
			add_xp(int(def["reward_xp"]))
			if not completed_contracts.has(contract_id):
				completed_contracts.append(contract_id)
			active_contracts.remove_at(i)
			save_game(true)
			state_changed.emit()
			contract_updated.emit()
			notification_posted.emit("CONTRACT PAID +%d LM" % int(def["reward_lumens"]), Color(1.0, 0.90, 0.62, 1.0))
			return true
	return false


func _advance_contracts(event_type: String, sector_id: String, amount: int) -> void:
	var dirty := false
	for c in active_contracts:
		if bool(c["completed"]):
			continue
		var def: Dictionary = GameData.CONTRACTS[c["id"]]
		if def["type"] == event_type and (str(def["sector"]).is_empty() or str(def["sector"]) == sector_id):
			c["progress"] = mini(int(def["target"]), int(c["progress"]) + amount)
			dirty = true
			if int(c["progress"]) >= int(def["target"]):
				c["completed"] = true
				notification_posted.emit("CONTRACT COMPLETE: %s" % str(def["title"]).to_upper(), Color(1.0, 0.90, 0.62, 1.0))
	if dirty:
		save_game(false)
		contract_updated.emit()


func record_relic_scan(sector_id: String) -> void:
	total_relics_scanned += 1
	_advance_contracts("scan_relic", sector_id, 1)
	state_changed.emit()
