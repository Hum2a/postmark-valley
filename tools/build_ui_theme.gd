# Regenerates assets/ui/theme.tres — the one UI theme for Postmark Valley.
# Run: godot --headless --path . --script res://tools/build_ui_theme.gd
# Cream paper panels, postbox-red buttons, warm brown ink. If the OFL font
# from #56 is present it becomes the theme font automatically.
extends SceneTree

const CREAM := Color(0.98, 0.95, 0.88, 0.97)
const INK := Color(0.32, 0.27, 0.22)
const HEADING := Color(0.45, 0.16, 0.14)
const RED := Color(0.72, 0.22, 0.2, 0.95)
const RED_HOVER := Color(0.85, 0.3, 0.26, 0.98)
const RED_PRESSED := Color(0.55, 0.16, 0.15, 0.98)
const DARK_PANEL := Color(0.12, 0.16, 0.24, 0.72)
const PAPER_TEXT := Color(1, 0.98, 0.94)


func _box(bg: Color, radius: int = 12, border: Color = Color(0, 0, 0, 0),
		border_width: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	if border_width > 0:
		s.border_color = border
		s.border_width_left = border_width
		s.border_width_right = border_width
		s.border_width_top = border_width
		s.border_width_bottom = border_width
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	return s


func _init() -> void:
	var theme := Theme.new()
	theme.default_font_size = 18
	var font_path := "res://assets/fonts/NotoSans-Regular.ttf"
	if ResourceLoader.exists(font_path):
		theme.default_font = load(font_path)
	# Labels
	theme.set_color("font_color", "Label", PAPER_TEXT)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 2)
	theme.set_font_size("font_size", "Label", 18)
	# Buttons: postbox red
	theme.set_stylebox("normal", "Button", _box(RED))
	theme.set_stylebox("hover", "Button", _box(RED_HOVER))
	theme.set_stylebox("pressed", "Button", _box(RED_PRESSED))
	theme.set_stylebox("disabled", "Button", _box(Color(0.55, 0.5, 0.47, 0.8)))
	theme.set_stylebox("focus", "Button",
		_box(Color(0, 0, 0, 0), 12, Color(1.0, 0.82, 0.35), 3))
	theme.set_color("font_color", "Button", PAPER_TEXT)
	theme.set_color("font_hover_color", "Button", PAPER_TEXT)
	theme.set_color("font_pressed_color", "Button", PAPER_TEXT)
	theme.set_color("font_disabled_color", "Button", Color(0.9, 0.88, 0.84, 0.8))
	theme.set_font_size("font_size", "Button", 21)
	# Panels: cream card by default; HUD uses a dark variant via _style().
	theme.set_stylebox("panel", "PanelContainer", _box(CREAM, 18))
	# Checkboxes / sliders / option buttons on cream cards
	for control in ["CheckBox", "OptionButton"]:
		theme.set_color("font_color", control, INK)
		theme.set_color("font_hover_color", control, HEADING)
		theme.set_font_size("font_size", control, 18)
	theme.set_stylebox("normal", "OptionButton", _box(Color(1, 1, 1, 0.65), 8))
	theme.set_stylebox("hover", "OptionButton", _box(Color(1, 1, 1, 0.9), 8))
	theme.set_stylebox("pressed", "OptionButton", _box(Color(0.94, 0.9, 0.8, 0.95), 8))
	var slider_track := _box(Color(0.78, 0.72, 0.62, 0.9), 6)
	slider_track.content_margin_top = 4
	slider_track.content_margin_bottom = 4
	theme.set_stylebox("slider", "HSlider", slider_track)
	var slider_fill := _box(RED, 6)
	slider_fill.content_margin_top = 4
	slider_fill.content_margin_bottom = 4
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	DirAccess.make_dir_recursive_absolute("res://assets/ui")
	var err := ResourceSaver.save(theme, "res://assets/ui/theme.tres")
	print("theme saved: ", err)
	quit(0 if err == OK else 1)
