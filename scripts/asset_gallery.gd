extends Control
class_name AssetGallery

## Non-interactive Asset Gallery scene proving every HollowedNight visual element
## is an independently authored, reusable 2D sprite or parallax layer.

var _capture_path := ""
var _frames := 0

const GALLERY_ITEMS := [
	["bg_void_sky", "res://assets/backgrounds/bg_void_sky.png"],
	["bg_nebula_far", "res://assets/backgrounds/bg_nebula_far.png"],
	["bg_nebula_mid", "res://assets/backgrounds/bg_nebula_mid.png"],
	["moon_great_pale", "res://assets/sprites/celestial/moon_great_pale.png"],
	["moon_secondary", "res://assets/sprites/celestial/moon_secondary.png"],
	["orbital_ring_arc", "res://assets/sprites/celestial/orbital_ring_arc.png"],
	["station_sanctuary", "res://assets/sprites/structures/station_sanctuary_spire.png"],
	["ship_nocturne_hero", "res://assets/sprites/ships/ship_nocturne_hero.png"],
	["ship_distant_01", "res://assets/sprites/ships/ship_distant_01.png"],
	["ship_distant_02", "res://assets/sprites/ships/ship_distant_02.png"],
	["ruin_far_01", "res://assets/sprites/structures/ruin_far_monolith_01.png"],
	["ruin_far_02", "res://assets/sprites/structures/ruin_far_monolith_02.png"],
	["debris_shard_01", "res://assets/sprites/debris/debris_shard_01.png"],
	["debris_shard_02", "res://assets/sprites/debris/debris_shard_02.png"],
	["debris_shard_03", "res://assets/sprites/debris/debris_shard_03.png"],
	["debris_shard_04", "res://assets/sprites/debris/debris_shard_04.png"],
	["debris_shard_05", "res://assets/sprites/debris/debris_shard_05.png"],
	["fg_left_viaduct", "res://assets/sprites/foreground/fg_left_viaduct_cliff.png"],
	["fg_right_outcrop", "res://assets/sprites/foreground/fg_right_outcrop.png"],
	["flora_spore_01", "res://assets/sprites/foreground/flora_spore_01.png"],
	["flora_spore_02", "res://assets/sprites/foreground/flora_spore_02.png"],
	["flora_spore_03", "res://assets/sprites/foreground/flora_spore_03.png"],
	["hud_vessel_crest", "res://assets/ui/hud_vessel_crest.png"],
	["hollowednight_icon", "res://assets/icons/hollowednight_icon.png"],
]


func _ready() -> void:
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--capture-screenshot="):
			_capture_path = arg.trim_prefix("--capture-screenshot=")

	var grid := get_node_or_null("Margin/VBox/Grid") as GridContainer
	if not grid:
		return

	var ui_font := load("res://assets/fonts/Exo2-Variable.ttf") as Font
	for entry in GALLERY_ITEMS:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(246, 154)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.043, 0.063, 0.125, 0.92)
		style.border_color = Color(0.24, 0.30, 0.48, 0.75)
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		style.set_content_margin_all(8)
		panel.add_theme_stylebox_override("panel", style)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		panel.add_child(vb)

		var tex := load(entry[1]) as Texture2D
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(tr)

		var lbl := Label.new()
		var dims := ""
		if tex:
			dims = " (%dx%d)" % [tex.get_width(), tex.get_height()]
		lbl.text = entry[0] + dims
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if ui_font:
			lbl.add_theme_font_override("font", ui_font)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.94, 0.92))
		vb.add_child(lbl)

		grid.add_child(panel)


func _process(_delta: float) -> void:
	if _capture_path.is_empty():
		return
	_frames += 1
	if _frames >= 5:
		var out := _capture_path
		_capture_path = ""
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var err := img.save_png(out)
		print("Captured gallery: ", out, " err=", err)
		get_tree().quit(0 if err == OK else 1)
