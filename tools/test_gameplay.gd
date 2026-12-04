extends SceneTree

## Headless automated gameplay & economy test suite for HollowedNight.

func _initialize() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	assert(gs != null, "GameState autoload must be registered")

	# 1. Verify all 5 sectors & warp topology
	assert(GameData.SECTOR_ORDER.size() == 5, "Expected 5 sectors")
	for sid in GameData.SECTOR_ORDER:
		assert(GameData.SECTORS.has(sid), "Missing sector: " + sid)
		var links: Array = GameData.SECTORS[sid]["links"]
		assert(links.size() >= 1, "Sector must have at least 1 warp link: " + sid)

	# 2. Fresh campaign & save/load round-trip
	gs.reset_new_game(true)
	assert(gs.lumens == 160, "Starting lumens should be 160")
	assert(gs.get_weapon_barrels() == 2, "Tier 1 weapon should have 2 barrels")
	assert(gs.get_cargo_capacity() == 12, "Tier 1 cargo capacity should be 12")

	# 3. Mining, Cargo capacity & Market trade
	var added: int = gs.add_cargo("pale_quartz", 4)
	assert(added == 4, "Should add 4 pale_quartz")
	assert(gs.get_cargo_used() == 4, "Cargo used should be 4")
	var earned: int = gs.sell_commodity("pale_quartz", -1)
	assert(earned == 4 * 36, "4 pale_quartz in Sanctuary Reach should sell for 144 LM")
	assert(gs.lumens == 304, "Lumens after sale should be 304")

	# 4. Upgrade purchase & stat scaling
	assert(gs.buy_upgrade("weapon") == true, "Should afford Tier 2 Lance Array (120 LM)")
	assert(gs.get_tier("weapon") == 2, "Weapon tier should now be 2")
	assert(gs.get_weapon_damage() == 22.0, "Tier 2 weapon damage should be 22.0")
	assert(gs.lumens == 184, "Remaining lumens should be 184")

	# 5. Contract progression & payout
	gs.record_kill("sanctuary_reach", false)
	gs.record_kill("sanctuary_reach", false)
	gs.record_kill("sanctuary_reach", false)
	gs.record_kill("sanctuary_reach", false)
	assert(gs.claim_contract("clear_rim") == true, "Purge the Outer Rim should complete and claim")
	assert(gs.lumens == 184 + 140, "Lumens should include 140 LM contract payout")

	# 6. Save/Load persistence check
	gs.warp_to_sector("umbral_basin")
	gs.save_game()
	assert(gs.load_game() == true, "Save file should reload cleanly")
	assert(gs.current_sector_id == "umbral_basin", "Reloaded sector should be umbral_basin")

	# Reset back to clean starter campaign for first launch
	gs.reset_new_game(true)
	print("ALL GAMEPLAY TESTS PASSED")
	quit(0)
