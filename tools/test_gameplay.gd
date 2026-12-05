extends SceneTree

## Headless automated gameplay, offline barge, refining, RPG speech & save/load tests.

func _initialize() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	assert(gs != null, "GameState autoload must be registered")

	# 1. Verify all 10 sectors & warp topology
	assert(GameData.SECTOR_ORDER.size() == 10, "Expected 10 sectors")
	for sid in GameData.SECTOR_ORDER:
		assert(GameData.SECTORS.has(sid), "Missing sector: " + sid)
		var links: Array = GameData.SECTORS[sid]["links"]
		assert(links.size() >= 1, "Sector must have at least 1 warp link: " + sid)
		assert(GameData.NPCS.has(str(GameData.SECTORS[sid]["npc_id"])), "Missing NPC for " + sid)

	# 1b. Verify all 6 playable ships have unique, existing sprite & glow assets
	assert(GameData.SHIP_ORDER.size() == 6, "Expected 6 playable ships")
	var seen_sprites := {}
	for shid in GameData.SHIP_ORDER:
		assert(GameData.SHIPS.has(shid), "Missing ship data: " + shid)
		var sh: Dictionary = GameData.SHIPS[shid]
		var sp := str(sh.get("sprite", ""))
		var gp := str(sh.get("glow", ""))
		assert(not sp.is_empty() and ResourceLoader.exists(sp), "Missing ship sprite: " + sp)
		assert(not gp.is_empty() and ResourceLoader.exists(gp), "Missing ship glow: " + gp)
		assert(not seen_sprites.has(sp), "Duplicate ship sprite detected: " + sp)
		seen_sprites[sp] = true

	# 2. Fresh campaign & starter mining ship
	gs.reset_new_game(true)
	assert(gs.lumens == 240, "Starting lumens should be 240")
	assert(gs.active_ship_id == "nocturne_skiff", "Starter ship should be nocturne_skiff")
	assert(gs.attribute_points == 2, "Should start with 2 Fallout-style attribute points")

	# 3. Mining, Cargo hold, Hangar deposit & Refining
	var added: int = gs.add_cargo_item("aether_ore", 10)
	assert(added == 10, "Should mine 10 aether_ore")
	assert(gs.deposit_cargo_to_hangar() == 10, "Should deposit 10 ore into hangar")
	var refined: Dictionary = gs.refine_ore_in_hangar("aether_ore")
	assert(int(refined.get("ferrite", 0)) > 0, "Refining aether_ore should yield Ferrite")

	# 4. Offline Mining Barge realistic pacing check (5 minutes should NOT yield much!)
	gs.add_lumens(500)
	assert(gs.deploy_mining_barge("sanctuary_reach", "aether_ore", Vector2(200, 100)) == true, "Should deploy Tier 1 barge")
	assert(gs.deployed_barges.size() == 1, "Should have 1 deployed barge")
	var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
	# Simulate 5 minutes offline (300 seconds)
	gs.deployed_barges[0]["last_tick_ms"] = now_ms - 300 * 1000
	gs.process_offline_progress(false)
	var after_5_min: float = float(gs.deployed_barges[0]["stored_units"])
	assert(after_5_min >= 0.5 and after_5_min <= 4.0, "5 min offline should yield realistic small amount (~1.16 units), got: " + str(after_5_min))

	# Simulate 4 hours offline (14400 seconds)
	gs.deployed_barges[0]["last_tick_ms"] = now_ms - 14400 * 1000
	gs.process_offline_progress(false)
	var after_4_hr: int = int(floor(float(gs.deployed_barges[0]["stored_units"])))
	assert(after_4_hr >= 40 and after_4_hr <= 80, "4 hours offline should yield ~56 units, got: " + str(after_4_hr))

	# 4b. Offline Moon Extractor test (deploy, simulate 3 hours offline across save/reload)
	gs.add_lumens(1500)
	var moons: Array = GameData.SECTORS["sanctuary_reach"]["moons"]
	assert(gs.deploy_moon_extractor("sanctuary_reach", moons[0]) == true, "Should deploy Moon Extractor")
	assert(gs.moon_extractors.size() == 1, "Should have 1 moon extractor")
	gs.moon_extractors[0]["last_tick_ms"] = now_ms - 10800 * 1000
	gs.save_game(false)
	assert(gs.load_game() == true, "Should reload save with moon extractor")
	gs.process_offline_progress(false)
	var moon_stored: int = int(floor(float(gs.moon_extractors[0]["stored_units"])))
	assert(moon_stored >= 55 and moon_stored <= 80, "3 hours offline moon extractor should yield ~66 units, got: " + str(moon_stored))

	# 5. Fallout-style Attribute Training & 100% Speech Check
	assert(gs.spend_attribute_point("charisma") == true, "Should raise Charisma to 3")
	assert(gs.get_attr("charisma") == 3, "Charisma should be 3")
	assert(gs.get_speech_chance("charisma", 3) == 100, "Charisma 3 vs DC 3 should be 100%")
	var rumor_res: Dictionary = gs.attempt_npc_rumor("archivist_vaelen")
	assert(bool(rumor_res["ok"]) == true, "Archivist Vaelen rumor check should succeed at Charisma 3")
	assert(gs.rumor_stashes.size() == 1, "Rumor success should chart 1 secret stash")

	# 6. Offline Moon Extractor + Barge Save/Reload persistence check (close app -> reopen 4h later)
	gs.add_lumens(4000)
	assert(gs.survey_sector_moons("sanctuary_reach") >= 1, "Should survey sector moons")
	assert(gs.upgrade_moon_extractor(str(moons[0]["id"])) == true, "Should upgrade Moon Extractor to Lv 2")
	gs.deployed_barges[0]["stored_units"] = 0.0
	gs.deployed_barges[0]["last_tick_ms"] = now_ms - 14400 * 1000
	gs.moon_extractors[0]["stored_units"] = 0.0
	gs.moon_extractors[0]["last_tick_ms"] = now_ms - 14400 * 1000
	gs.warp_to_sector("umbral_basin")
	gs.save_game(false)
	assert(gs.load_game() == true, "Save file should reload cleanly")
	assert(gs.current_sector_id == "umbral_basin", "Reloaded sector should be umbral_basin")
	assert(gs.deployed_barges.size() == 1, "Reloaded barges should persist")
	assert(gs.moon_extractors.size() == 1, "Reloaded moon extractors should persist")
	var offline_msg: String = gs.process_offline_progress(false)
	assert(not offline_msg.is_empty(), "Offline report should summarize barge & moon gains")
	assert(int(floor(float(gs.deployed_barges[0]["stored_units"]))) >= 40, "Barge should accumulate ore across close/reopen")
	assert(int(floor(float(gs.moon_extractors[0]["stored_units"]))) >= 140, "Lv 2 Moon Extractor should accumulate ore across close/reopen")
	assert(int(gs.moon_extractors[0]["level"]) == 2, "Moon Extractor should be Lv 2")

	# Reset back to clean starter campaign for first launch
	gs.reset_new_game(true)
	print("ALL HOLLOWEDNIGHT MINING & RPG TESTS PASSED")
	quit(0)
