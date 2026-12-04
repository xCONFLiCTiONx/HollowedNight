class_name SettingsStore
extends RefCounted

## Persistent user display preferences stored via ConfigFile at user://settings.cfg.

const CONFIG_PATH := "user://settings.cfg"
const SECTION_DISPLAY := "display"

const MIN_HUD_ZOOM := 0.85
const MAX_HUD_ZOOM := 2.00
const DEFAULT_HUD_ZOOM := 1.30


static func clamp_hud_zoom(zoom: float) -> float:
	var snapped := roundf(zoom * 20.0) / 20.0
	return clampf(snapped, MIN_HUD_ZOOM, MAX_HUD_ZOOM)


static func load_hud_zoom() -> float:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return DEFAULT_HUD_ZOOM
	var raw := float(cfg.get_value(SECTION_DISPLAY, "hud_zoom", DEFAULT_HUD_ZOOM))
	return clamp_hud_zoom(raw)


static func save_hud_zoom(zoom: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value(SECTION_DISPLAY, "hud_zoom", clamp_hud_zoom(zoom))
	cfg.save(CONFIG_PATH)


static func load_show_hud() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return true
	return bool(cfg.get_value(SECTION_DISPLAY, "show_hud", true))


static func save_show_hud(enabled: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value(SECTION_DISPLAY, "show_hud", enabled)
	cfg.save(CONFIG_PATH)


static func load_sound_enabled() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return true
	return bool(cfg.get_value(SECTION_DISPLAY, "sound_enabled", true))


static func save_sound_enabled(enabled: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value(SECTION_DISPLAY, "sound_enabled", enabled)
	cfg.save(CONFIG_PATH)


static func load_auto_fire() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return true
	return bool(cfg.get_value(SECTION_DISPLAY, "auto_fire", true))


static func save_auto_fire(enabled: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value(SECTION_DISPLAY, "auto_fire", enabled)
	cfg.save(CONFIG_PATH)
