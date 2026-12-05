class_name SettingsStore
extends RefCounted

## Persistent user display, battery efficiency, gameplay, and xServer sync
## preferences stored locally at user://settings.cfg (never committed to Git).

const CONFIG_PATH := "user://settings.cfg"
const SECTION_DISPLAY := "display"
const SECTION_SYNC := "sync"

const MIN_HUD_ZOOM := 0.85
const MAX_HUD_ZOOM := 2.00
const DEFAULT_HUD_ZOOM := 1.30


static func clamp_hud_zoom(zoom: float) -> float:
	var snapped := roundf(zoom * 20.0) / 20.0
	return clampf(snapped, MIN_HUD_ZOOM, MAX_HUD_ZOOM)


static var _cached_cfg: ConfigFile = null


static func _ensure_cache() -> ConfigFile:
	if _cached_cfg == null:
		_cached_cfg = ConfigFile.new()
		_cached_cfg.load(CONFIG_PATH)
	return _cached_cfg


static func _get_val(section: String, key: String, default_val: Variant) -> Variant:
	return _ensure_cache().get_value(section, key, default_val)


static func _set_val(section: String, key: String, val: Variant) -> void:
	var cfg := _ensure_cache()
	cfg.set_value(section, key, val)
	cfg.save(CONFIG_PATH)


static func load_hud_zoom() -> float:
	return clamp_hud_zoom(float(_get_val(SECTION_DISPLAY, "hud_zoom", DEFAULT_HUD_ZOOM)))


static func save_hud_zoom(zoom: float) -> void:
	_set_val(SECTION_DISPLAY, "hud_zoom", clamp_hud_zoom(zoom))


static func load_show_hud() -> bool:
	return bool(_get_val(SECTION_DISPLAY, "show_hud", true))


static func save_show_hud(enabled: bool) -> void:
	_set_val(SECTION_DISPLAY, "show_hud", enabled)


static func load_sound_enabled() -> bool:
	return bool(_get_val(SECTION_DISPLAY, "sound_enabled", true))


static func save_sound_enabled(enabled: bool) -> void:
	_set_val(SECTION_DISPLAY, "sound_enabled", enabled)


static func load_auto_mine() -> bool:
	return bool(_get_val(SECTION_DISPLAY, "auto_mine", true))


static func save_auto_mine(enabled: bool) -> void:
	_set_val(SECTION_DISPLAY, "auto_mine", enabled)


# Backward-compat alias
static func load_auto_fire() -> bool:
	return load_auto_mine()


static func load_target_fps() -> int:
	var fps := int(_get_val(SECTION_DISPLAY, "target_fps", 45))
	if fps <= 30:
		return 30
	if fps <= 45:
		return 45
	return 60


static func save_target_fps(fps: int) -> void:
	_set_val(SECTION_DISPLAY, "target_fps", clampi(fps, 30, 60))


static func load_battery_saver() -> bool:
	return bool(_get_val(SECTION_DISPLAY, "battery_saver", true))


static func save_battery_saver(enabled: bool) -> void:
	_set_val(SECTION_DISPLAY, "battery_saver", enabled)


static func load_orbit_range() -> float:
	return clampf(float(_get_val(SECTION_DISPLAY, "orbit_range", 210.0)), 140.0, 340.0)


static func save_orbit_range(rng: float) -> void:
	_set_val(SECTION_DISPLAY, "orbit_range", clampf(rng, 140.0, 340.0))


# --- xServer Cross-Device Cloud Sync Settings (User-Configured) ---

static func load_sync_url() -> String:
	return str(_get_val(SECTION_SYNC, "server_url", "")).strip_edges()


static func save_sync_url(url: String) -> void:
	_set_val(SECTION_SYNC, "server_url", url.strip_edges())


static func load_sync_profile() -> String:
	var p := str(_get_val(SECTION_SYNC, "profile_id", "default")).strip_edges()
	return p if not p.is_empty() else "default"


static func save_sync_profile(profile: String) -> void:
	var clean := profile.strip_edges()
	if clean.is_empty():
		clean = "default"
	_set_val(SECTION_SYNC, "profile_id", clean)


static func load_sync_key() -> String:
	return str(_get_val(SECTION_SYNC, "sync_key", "")).strip_edges()


static func save_sync_key(key: String) -> void:
	_set_val(SECTION_SYNC, "sync_key", key.strip_edges())


static func load_auto_sync() -> bool:
	return bool(_get_val(SECTION_SYNC, "auto_sync", true))


static func save_auto_sync(enabled: bool) -> void:
	_set_val(SECTION_SYNC, "auto_sync", enabled)


static func load_or_create_device_id() -> String:
	var existing := str(_get_val(SECTION_SYNC, "device_id", "")).strip_edges()
	if not existing.is_empty():
		return existing
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var chars := "abcdefghijklmnopqrstuvwxyz0123456789"
	var id := "dev_"
	for i in range(10):
		id += chars[rng.randi_range(0, chars.length() - 1)]
	_set_val(SECTION_SYNC, "device_id", id)
	return id
