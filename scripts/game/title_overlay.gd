class_name TitleOverlay
extends Control

## Atmospheric HollowedNight Title Screen layered directly over the live
## animated Sanctuary Reach 2D world.

signal continue_pressed
signal new_voyage_pressed
signal settings_pressed

var _continue_btn: Button
var _new_btn: Button
var _font_title: Font
var _font_sub: Font


func _ready() -> void:
	_font_title = load("res://assets/fonts/Cinzel-Variable.ttf") as Font
	_font_sub = load("res://assets/fonts/Exo2-Variable.ttf") as Font
	_build_ui()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.016, 0.024, 0.052, 0.36)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.031, 0.047, 0.098, 0.88)
	sb.border_color = Color(0.61, 0.69, 0.83, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 34.0
	sb.content_margin_right = 34.0
	sb.content_margin_top = 26.0
	sb.content_margin_bottom = 26.0
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var fv_title := FontVariation.new()
	fv_title.base_font = _font_title
	fv_title.spacing_glyph = 7

	var fv_sub := FontVariation.new()
	fv_sub.base_font = _font_sub
	fv_sub.spacing_glyph = 3

	var title := Label.new()
	title.text = "HOLLOWEDNIGHT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", fv_title)
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	vb.add_child(title)

	var div := TextureRect.new()
	div.texture = load("res://assets/ui/hud_frame_divider.png") as Texture2D
	div.custom_minimum_size = Vector2(360, 16)
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(div)

	var sub := Label.new()
	sub.text = "2D GOTHIC SPACE RPG  ·  PVE SANDBOX"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", fv_sub)
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.62, 0.82, 1.0, 0.92))
	vb.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vb.add_child(spacer)

	_continue_btn = _make_menu_btn("CONTINUE VOYAGE", true, fv_sub)
	_continue_btn.pressed.connect(func(): continue_pressed.emit())
	vb.add_child(_continue_btn)

	_new_btn = _make_menu_btn("NEW VOYAGE", false, fv_sub)
	_new_btn.pressed.connect(func(): new_voyage_pressed.emit())
	vb.add_child(_new_btn)

	var set_btn := _make_menu_btn("DISPLAY & HUD SETTINGS", false, fv_sub)
	set_btn.pressed.connect(func(): settings_pressed.emit())
	vb.add_child(set_btn)

	var hint := Label.new()
	hint.text = "TOUCH JOYSTICK OR WASD  ·  FIRE / DRIFT / WARD / SCAN"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", fv_sub)
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.75, 0.79, 0.90, 0.72))
	vb.add_child(hint)


func show_title(has_existing_save: bool) -> void:
	visible = true
	if _continue_btn:
		_continue_btn.visible = has_existing_save


func _make_menu_btn(text: String, primary: bool, font_res: Font) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 44)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", font_res)
	btn.add_theme_font_size_override("font_size", 15)

	var bg := Color(0.11, 0.17, 0.32, 0.92) if primary else Color(0.055, 0.078, 0.16, 0.88)
	var border := Color(0.56, 0.78, 1.0, 0.88) if primary else Color(0.56, 0.64, 0.82, 0.42)
	btn.add_theme_stylebox_override("normal", _pill(bg, border))
	btn.add_theme_stylebox_override("hover", _pill(Color(0.16, 0.24, 0.42, 0.96), Color(0.75, 0.89, 1.0, 0.95)))
	btn.add_theme_stylebox_override("pressed", _pill(Color(0.20, 0.30, 0.50, 0.98), Color(0.96, 0.95, 0.91, 1.0)))
	btn.add_theme_stylebox_override("focus", _pill(bg, border))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92, 0.98))
	return btn


func _pill(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	return s
