extends Node

## Autoload singleton managing persistent campaign state, ship stats, cargo,
## upgrades, contracts, and save/load at user://savegame.json.

signal state_changed
signal notification_posted(text: String, color: Color)
signal contract_updated

const SAVE_PATH := "user://savegame.json"

var lumens: int = 160
var xp: int = 0
var pilot_rank: int = 1
var current_sector_id: String = "sanctuary_reach"
var discovered_sectors: Array[String] = ["sanctuary_reach", "ashen_belt", "shattered_viaduct"]

var upgrades := {
	"weapon": 1,
	"aegis": 1,
	"hull": 1,
	"drive": 1,
	"scanner": 1,
}

var hull: float = 120.0
var aegis: float = 80.0

var cargo := {
	"aether_ore": 0,
	"pale_quartz": 0,
	"spire_fragment": 0,
	"void_pearl": 0,
}

# Array of { "id": String, "progress": int, "completed": bool }
var active_contracts: Array = []
var completed_contracts: Array[String] = []
var boss_defeated: bool = false
var total_kills: int = 0


func _ready() -> void:
	if has_save():
		load_game()
	else:
		reset_new_game(false)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func reset_new_game(write_disk: bool = true) -> void:
	lumens = 160
	xp = 0
	pilot_rank = 1
	current_sector_id = "sanctuary_reach"
	discovered_sectors = ["sanctuary_reach", "ashen_belt", "shattered_viaduct"]
	upgrades = {
		"weapon": 1,
		"aegis": 1,
		"hull": 1,
		"drive": 1,
		"scanner": 1,
	}
	hull = get_max_hull()
	aegis = get_max_aegis()
	cargo = {
		"aether_ore": 0,
		"pale_quartz": 0,
		"spire_fragment": 0,
		"void_pearl": 0,
	}
	active_contracts = [
		{"id": "clear_rim", "progress": 0, "completed": false},
		{"id": "harvest_belt", "progress": 0, "completed": false},
	]
	completed_contracts = []
	boss_defeated = false
	total_kills = 0
	if write_disk:
		save_game()
	state_changed.emit()
	contract_updated.emit()


func save_game() -> void:
	var payload := {
		"lumens": lumens,
		"xp": xp,
		"pilot_rank": pilot_rank,
		"current_sector_id": current_sector_id,
		"discovered_sectors": discovered_sectors,
		"upgrades": upgrades,
		"hull": hull,
		"aegis": aegis,
		"cargo": cargo,
		"active_contracts": active_contracts,
		"completed_contracts": completed_contracts,
		"boss_defeated": boss_defeated,
		"total_kills": total_kills,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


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

	lumens = int(parsed.get("lumens", 160))
	xp = int(parsed.get("xp", 0))
	pilot_rank = int(parsed.get("pilot_rank", 1))
	current_sector_id = str(parsed.get("current_sector_id", "sanctuary_reach"))
	if not GameData.SECTORS.has(current_sector_id):
		current_sector_id = "sanctuary_reach"

	discovered_sectors.clear()
	for s in parsed.get("discovered_sectors", ["sanctuary_reach"]):
		discovered_sectors.append(str(s))
	if not discovered_sectors.has(current_sector_id):
		discovered_sectors.append(current_sector_id)

	var raw_upg: Dictionary = parsed.get("upgrades", {})
	for k in GameData.UPGRADE_ORDER:
		upgrades[k] = clampi(int(raw_upg.get(k, 1)), 1, 4)

	hull = clampf(float(parsed.get("hull", get_max_hull())), 1.0, get_max_hull())
	aegis = clampf(float(parsed.get("aegis", get_max_aegis())), 0.0, get_max_aegis())

	var raw_cargo: Dictionary = parsed.get("cargo", {})
	for k in GameData.COMMODITY_ORDER:
		cargo[k] = maxi(0, int(raw_cargo.get(k, 0)))

	active_contracts = []
	for c in parsed.get("active_contracts", []):
		if c is Dictionary and GameData.CONTRACTS.has(str(c.get("id", ""))):
			active_contracts.append({
				"id": str(c["id"]),
				"progress": int(c.get("progress", 0)),
				"completed": bool(c.get("completed", false)),
			})

	completed_contracts.clear()
	for cid in parsed.get("completed_contracts", []):
		completed_contracts.append(str(cid))

	boss_defeated = bool(parsed.get("boss_defeated", false))
	total_kills = int(parsed.get("total_kills", 0))
	state_changed.emit()
	contract_updated.emit()
	return true


# --- Derived Ship Stats ---

func get_tier(system_id: String) -> int:
	return clampi(int(upgrades.get(system_id, 1)), 1, 4)


func get_max_hull() -> float:
	var table := [120.0, 165.0, 220.0, 290.0]
	return table[get_tier("hull") - 1]


func get_max_aegis() -> float:
	var table := [80.0, 115.0, 155.0, 210.0]
	return table[get_tier("aegis") - 1]


func get_aegis_regen() -> float:
	var table := [10.0, 14.0, 19.0, 26.0]
	return table[get_tier("aegis") - 1]


func get_weapon_damage() -> float:
	var table := [16.0, 22.0, 25.0, 30.0]
	return table[get_tier("weapon") - 1]


func get_weapon_cooldown() -> float:
	var table := [0.22, 0.18, 0.17, 0.15]
	return table[get_tier("weapon") - 1]


func get_weapon_barrels() -> int:
	var table := [2, 2, 3, 4]
	return table[get_tier("weapon") - 1]


func get_max_speed() -> float:
	var table := [440.0, 505.0, 570.0, 640.0]
	return table[get_tier("drive") - 1]


func get_dash_cooldown() -> float:
	var table := [2.8, 2.3, 1.85, 1.45]
	return table[get_tier("drive") - 1]


func get_cargo_capacity() -> int:
	var table := [12, 18, 26, 36]
	return table[get_tier("scanner") - 1]


func get_scan_radius() -> float:
	var table := [420.0, 520.0, 640.0, 780.0]
	return table[get_tier("scanner") - 1]


func get_magnet_radius() -> float:
	var table := [175.0, 230.0, 300.0, 390.0]
	return table[get_tier("scanner") - 1]


func get_cargo_used() -> int:
	var sum := 0
	for k in GameData.COMMODITY_ORDER:
		sum += int(cargo.get(k, 0))
	return sum


# --- Economy & Progression Actions ---

func add_lumens(amount: int) -> void:
	lumens = maxi(0, lumens + amount)
	state_changed.emit()


func add_xp(amount: int) -> void:
	xp += maxi(0, amount)
	var needed := pilot_rank * 160
	while xp >= needed:
		xp -= needed
		pilot_rank += 1
		notification_posted.emit("RANK UP · NAVIGATOR %d" % pilot_rank, Color(0.96, 0.94, 0.84, 1.0))
		needed = pilot_rank * 160
	state_changed.emit()


func add_cargo(commodity_id: String, amount: int = 1) -> int:
	var space := get_cargo_capacity() - get_cargo_used()
	var accepted := mini(space, amount)
	if accepted <= 0:
		notification_posted.emit("CARGO HOLD FULL (%d/%d)" % [get_cargo_used(), get_cargo_capacity()], Color(0.98, 0.72, 0.56, 1.0))
		return 0
	cargo[commodity_id] = int(cargo.get(commodity_id, 0)) + accepted
	record_collect(current_sector_id, accepted)
	state_changed.emit()
	return accepted


func get_sell_price(commodity_id: String, sector_id: String = "") -> int:
	var sid := sector_id if not sector_id.is_empty() else current_sector_id
	var base := float(GameData.COMMODITIES[commodity_id]["base_price"])
	var mult := float(GameData.SECTORS[sid]["market_mult"].get(commodity_id, 1.0))
	return int(round(base * mult))


func sell_commodity(commodity_id: String, qty: int = -1) -> int:
	var owned := int(cargo.get(commodity_id, 0))
	if owned <= 0:
		return 0
	var count := owned if qty < 0 else mini(owned, qty)
	var earned := count * get_sell_price(commodity_id)
	cargo[commodity_id] = owned - count
	lumens += earned
	save_game()
	state_changed.emit()
	return earned


func sell_all_cargo() -> int:
	var total := 0
	for cid in GameData.COMMODITY_ORDER:
		total += sell_commodity(cid, -1)
	if total > 0:
		notification_posted.emit("SOLD CARGO +%d LM" % total, Color(0.56, 0.78, 1.0, 1.0))
	return total


func get_upgrade_cost(system_id: String) -> int:
	var tier := get_tier(system_id)
	if tier >= 4:
		return -1
	return GameData.UPGRADE_COSTS[tier - 1]


func buy_upgrade(system_id: String) -> bool:
	var tier := get_tier(system_id)
	if tier >= 4:
		return false
	var cost := get_upgrade_cost(system_id)
	if lumens < cost:
		return false
	lumens -= cost
	upgrades[system_id] = tier + 1
	if system_id == "hull":
		hull = get_max_hull()
	elif system_id == "aegis":
		aegis = get_max_aegis()
	save_game()
	state_changed.emit()
	notification_posted.emit("%s TIER %d INSTALLED" % [GameData.UPGRADE_SYSTEMS[system_id]["name"], tier + 1], Color(0.56, 0.78, 1.0, 1.0))
	return true


func get_repair_cost() -> int:
	var missing := maxf(0.0, get_max_hull() - hull)
	if missing < 1.0:
		return 0
	return maxi(5, int(ceil(missing * 0.45)))


func repair_ship() -> bool:
	var cost := get_repair_cost()
	if cost <= 0 or lumens < cost:
		return false
	lumens -= cost
	hull = get_max_hull()
	aegis = get_max_aegis()
	save_game()
	state_changed.emit()
	notification_posted.emit("CARAPACE REPAIRED", Color(0.95, 0.94, 0.88, 1.0))
	return true


func warp_to_sector(sector_id: String) -> void:
	if not GameData.SECTORS.has(sector_id):
		return
	current_sector_id = sector_id
	if not discovered_sectors.has(sector_id):
		discovered_sectors.append(sector_id)
	for link in GameData.SECTORS[sector_id]["links"]:
		if not discovered_sectors.has(link):
			discovered_sectors.append(link)
	save_game()
	state_changed.emit()


# --- Contracts ---

func has_contract(contract_id: String) -> bool:
	for c in active_contracts:
		if c["id"] == contract_id:
			return true
	return false


func accept_contract(contract_id: String) -> bool:
	if not GameData.CONTRACTS.has(contract_id) or has_contract(contract_id):
		return false
	if active_contracts.size() >= 3:
		notification_posted.emit("MAX 3 ACTIVE CONTRACTS", Color(0.98, 0.72, 0.56, 1.0))
		return false
	active_contracts.append({"id": contract_id, "progress": 0, "completed": false})
	save_game()
	contract_updated.emit()
	return true


func claim_contract(contract_id: String) -> bool:
	for i in range(active_contracts.size()):
		var c: Dictionary = active_contracts[i]
		if c["id"] == contract_id and c["completed"]:
			var def: Dictionary = GameData.CONTRACTS[contract_id]
			lumens += int(def["reward_lumens"])
			add_xp(int(def["reward_xp"]))
			if not completed_contracts.has(contract_id):
				completed_contracts.append(contract_id)
			active_contracts.remove_at(i)
			save_game()
			state_changed.emit()
			contract_updated.emit()
			notification_posted.emit("CONTRACT PAID +%d LM" % int(def["reward_lumens"]), Color(1.0, 0.90, 0.62, 1.0))
			return true
	return false


func _advance_contracts(event_type: String, sector_id: String, amount: int) -> void:
	var dirty := false
	for c in active_contracts:
		if c["completed"]:
			continue
		var def: Dictionary = GameData.CONTRACTS[c["id"]]
		if def["type"] == event_type and (def["sector"] == "" or def["sector"] == sector_id):
			c["progress"] = mini(int(def["target"]), int(c["progress"]) + amount)
			dirty = true
			if int(c["progress"]) >= int(def["target"]):
				c["completed"] = true
				notification_posted.emit("CONTRACT COMPLETE: %s" % def["title"].to_upper(), Color(1.0, 0.90, 0.62, 1.0))
	if dirty:
		save_game()
		contract_updated.emit()


func record_kill(sector_id: String, is_boss: bool = false) -> void:
	total_kills += 1
	if is_boss:
		boss_defeated = true
		_advance_contracts("boss", sector_id, 1)
	_advance_contracts("kill", sector_id, 1)
	state_changed.emit()


func record_collect(sector_id: String, amount: int = 1) -> void:
	_advance_contracts("collect", sector_id, amount)


func record_relic_scan(sector_id: String) -> void:
	_advance_contracts("scan_relic", sector_id, 1)
